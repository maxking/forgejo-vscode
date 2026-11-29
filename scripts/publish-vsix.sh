#!/usr/bin/env bash
# Invoked only by the GitHub tag workflow, after saving/restoring its VSIX artifact.
set -euo pipefail

: "${VSIX:?}" "${REGISTRY_VERSION:?}" "${VERSION:?}" "${IS_PRERELEASE:?}"
: "${GITHUB_REF_NAME:?}" "${GITHUB_API_URL:?}" "${GITHUB_REPOSITORY:?}" "${GH_TOKEN:?}"
[[ -s "$VSIX" ]] || { echo "Missing or empty saved VSIX: $VSIX" >&2; exit 1; }

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

get() {
  local output=$1
  shift
  # Decode HTTP content-encoding (Marketplace serves gzip). Do not treat
  # failures other than a confirmed HTTP 404 as an absent version.
  curl --silent --show-error --location --compressed --proto '=https' \
    --proto-redir '=https' --max-time 60 --retry 2 --output "$output" \
    --write-out '%{http_code}' "$@"
}

registry_state() {
  local name=$1 url=$2 status
  status=$(get "$work/registry.vsix" "$url") || return 1
  case "$status" in
    200)
      if ! cmp -s -- "$VSIX" "$work/registry.vsix"; then
        echo "$name already has $REGISTRY_VERSION, but its VSIX does not match the saved artifact" >&2
        return 1
      fi
      echo present
      ;;
    404) echo absent ;;
    *) echo "Could not check $name (HTTP $status)" >&2; return 1 ;;
  esac
}

readarray -t identity < <(node -e 'const p = require("./package.json"); console.log(p.publisher); console.log(p.name)')
publisher=${identity[0]}
name=${identity[1]}
version=$REGISTRY_VERSION
marketplace="https://marketplace.visualstudio.com/_apis/public/gallery/publishers/$publisher/vsextensions/$name/$version/vspackage"
openvsx="https://open-vsx.org/api/$publisher/$name/$version/file/$publisher.$name-$version.vsix"

# Check every destination before the first write. A duplicate from a publish
# command itself (e.g. a race) is still an error, not evidence of equality.
market_state=$(registry_state 'VS Code Marketplace' "$marketplace")
openvsx_state=$(registry_state 'Open VSX' "$openvsx")
release_status=$(get "$work/release.json" --header "Authorization: Bearer $GH_TOKEN" \
  --header 'Accept: application/vnd.github+json' \
  "$GITHUB_API_URL/repos/$GITHUB_REPOSITORY/releases/tags/$GITHUB_REF_NAME")
release_asset=absent
case "$release_status" in
  200)
    jq -e --arg tag "$GITHUB_REF_NAME" --argjson pre "$IS_PRERELEASE" \
      '.tag_name == $tag and .draft == false and .prerelease == $pre and (.assets | type == "array")' \
      "$work/release.json" >/dev/null || { echo 'Existing GitHub release has unexpected metadata' >&2; exit 1; }
    asset_name=$(basename -- "$VSIX")
    asset_state=$(jq -r --arg name "$asset_name" '
      [.assets[] | select(.name | ascii_downcase | endswith(".vsix"))] |
      if length == 0 then "absent"
      elif length == 1 and .[0].name == $name and .[0].state == "uploaded" then "present"
      else "conflict" end
    ' "$work/release.json")
    case "$asset_state" in
      present)
        gh release download "$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --pattern "$asset_name" --output "$work/github.vsix"
        cmp -s -- "$VSIX" "$work/github.vsix" || { echo 'GitHub release VSIX does not match the saved artifact' >&2; exit 1; }
        release_asset=present
        ;;
      absent) ;;
      *) echo 'Existing GitHub release has an unexpected or incomplete VSIX asset' >&2; exit 1 ;;
    esac
    ;;
  404) ;;
  *) echo "Could not check GitHub release (HTTP $release_status)" >&2; exit 1 ;;
esac

if [[ "$market_state" == absent ]]; then : "${VSCE_PAT:?missing Marketplace publishing secret}"; fi
if [[ "$openvsx_state" == absent ]]; then : "${OVSX_PAT:?missing Open VSX publishing secret}"; fi

if [[ "$market_state" == absent ]]; then
  npx --no-install vsce publish --packagePath "$VSIX" -p "$VSCE_PAT"
else
  echo 'VS Code Marketplace already has the saved VSIX'
fi
if [[ "$openvsx_state" == absent ]]; then
  ovsx publish "$VSIX" -p "$OVSX_PAT"
else
  echo 'Open VSX already has the saved VSIX'
fi

if [[ "$release_status" == 404 ]]; then
  notes="$work/release-notes.md"
  git tag -l --format='%(contents)' "$GITHUB_REF_NAME" > "$notes"
  if [[ ! -s "$notes" ]]; then echo "Release $VERSION" > "$notes"; fi
  release_args=("$GITHUB_REF_NAME" --repo "$GITHUB_REPOSITORY" --verify-tag --title "v$VERSION" --notes-file "$notes")
  if [[ "$IS_PRERELEASE" == true ]]; then release_args+=(--prerelease); fi
  gh release create "${release_args[@]}"
fi
if [[ "$release_asset" == absent ]]; then
  # Separate creation and upload so a rerun can fill a release with no asset.
  # Never use --clobber: a racing or mismatched asset must not be replaced.
  gh release upload "$GITHUB_REF_NAME" "$VSIX" --repo "$GITHUB_REPOSITORY"
else
  echo 'GitHub release already has the saved VSIX'
fi
