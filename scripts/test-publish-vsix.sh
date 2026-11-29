#!/usr/bin/env bash
# Exercise the release helper with fake CLIs only. No requests or publishing.
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")/.."

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT
mkdir "$work/bin"
export PATH="$work/bin:$PATH"
export VSIX="$work/forgejo-vscode-0.3.25.vsix" MOCK_CALLS="$work/calls"
export REGISTRY_VERSION=0.3.25 VERSION=0.3.25 IS_PRERELEASE=false
export GITHUB_REF_NAME=v0.3.25 GITHUB_REPOSITORY=maxking/forgejo-vscode
export GITHUB_API_URL=https://api.github.com GH_TOKEN=unused VSCE_PAT=unused OVSX_PAT=unused
printf '%s\n' 'saved package bytes' > "$VSIX"

# Fail closed even if an unrecognized command or destination is added.
cat > "$work/bin/mock" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
case ${0##*/} in
  curl)
    url=${!#}
    while [[ $# -gt 0 ]]; do
      if [[ "$1" == --output ]]; then output=$2; shift; fi
      shift
    done
    case "$url" in
      https://marketplace.visualstudio.com/*/0.3.25/vspackage) state=$MOCK_MARKET ;;
      https://open-vsx.org/*/0.3.25/file/*.vsix) state=$MOCK_OPENVSX ;;
      "https://api.github.com/repos/$GITHUB_REPOSITORY/releases/tags/$GITHUB_REF_NAME")
        if [[ "$MOCK_RELEASE" == absent ]]; then printf 404; exit; fi
        if [[ "$MOCK_RELEASE" == denied ]]; then printf 403; exit; fi
        assets='[]'
        if [[ "$MOCK_RELEASE" != empty ]]; then
          state=uploaded
          if [[ "$MOCK_RELEASE" == incomplete ]]; then state=starter; fi
          assets=$(printf '[{"name":"%s","state":"%s"}]' "${VSIX##*/}" "$state")
        fi
        prerelease=$IS_PRERELEASE
        if [[ "$MOCK_RELEASE" == wrong-type ]]; then prerelease=true; fi
        printf '{"tag_name":"%s","draft":false,"prerelease":%s,"assets":%s}' "$GITHUB_REF_NAME" "$prerelease" "$assets" > "$output"
        printf 200
        exit
        ;;
      *) exit 97 ;;
    esac
    case "$state" in
      absent) printf 404 ;;
      match) cp "$VSIX" "$output"; printf 200 ;;
      mismatch) echo 'other artifact' > "$output"; printf 200 ;;
      denied) printf 403 ;;
      unavailable) printf 503 ;;
      network) exit 7 ;;
      *) exit 97 ;;
    esac
    ;;
  npx)
    [[ "${1-} ${2-} ${3-}" == '--no-install vsce publish' ]]
    echo marketplace >> "$MOCK_CALLS"
    if [[ "$MOCK_FAILURE" == marketplace ]]; then exit 9; fi
    ;;
  ovsx)
    [[ "${1-}" == publish ]]
    echo openvsx >> "$MOCK_CALLS"
    if [[ "$MOCK_FAILURE" == openvsx ]]; then exit 9; fi
    ;;
  gh)
    [[ "${1-}" == release ]]
    case "${2-}" in
      create|upload)
        echo "$2" >> "$MOCK_CALLS"
        if [[ "$MOCK_FAILURE" == "$2" ]]; then exit 9; fi
        if [[ "$2" == create ]]; then
          prerelease=false
          for arg in "$@"; do if [[ "$arg" == --prerelease ]]; then prerelease=true; fi; done
          [[ "$prerelease" == "$IS_PRERELEASE" ]]
        fi
        ;;
      download)
        if [[ "$MOCK_RELEASE" == mismatch ]]; then echo 'other artifact' > "${!#}"
        else cp "$VSIX" "${!#}"; fi
        ;;
      *) exit 97 ;;
    esac
    ;;
  *) exit 97 ;;
esac
MOCK
chmod +x "$work/bin/mock"
for cli in curl gh npx ovsx; do ln -s mock "$work/bin/$cli"; done

check() {
  local label=$1 expected=$2 writes=$3 status=0
  export MOCK_MARKET=$4 MOCK_OPENVSX=$5 MOCK_RELEASE=$6 MOCK_FAILURE=${7:-none}
  : > "$MOCK_CALLS"
  bash scripts/publish-vsix.sh > "$work/log" 2>&1 || status=$?
  if [[ "$expected" == success && "$status" != 0 || "$expected" == failure && "$status" == 0 ]] ||
    [[ "$(paste -sd, "$MOCK_CALLS")" != "$writes" ]]; then
    echo "FAIL: $label (exit $status, writes $(paste -sd, "$MOCK_CALLS"))" >&2
    tail -30 "$work/log" >&2
    exit 1
  fi
  printf 'PASS: %s\n' "$label"
}

check fresh success marketplace,openvsx,create,upload absent absent absent
check 'Open VSX error stops release' failure marketplace,openvsx absent absent absent openvsx
check 'resume after Marketplace' success openvsx,create,upload match absent absent
check 'resume after both registries' success create,upload match match absent
check 'GitHub upload error fails' failure create,upload match match absent upload
check 'resume after GitHub creation' success upload match match empty
check 'already complete' success '' match match match
check 'Marketplace conflict' failure '' mismatch absent absent
check 'Open VSX conflict' failure '' absent mismatch absent
check 'GitHub VSIX conflict' failure '' match match mismatch
check 'GitHub metadata conflict' failure '' match match wrong-type
check 'GitHub incomplete asset conflict' failure '' match match incomplete
check 'GitHub auth error' failure '' absent absent denied
check 'registry auth error' failure '' denied absent absent
check 'registry server error' failure '' absent unavailable absent
check 'registry transport error' failure '' network absent absent
check 'publish failure is not a duplicate success' failure marketplace absent absent absent marketplace
export VERSION=0.3.25-beta.1 GITHUB_REF_NAME=v0.3.25-beta.1 IS_PRERELEASE=true
export VSIX="$work/forgejo-vscode-0.3.25-beta.1.vsix"
check 'missing saved file aborts' failure '' absent absent absent
printf '%s\n' 'saved prerelease package bytes' > "$VSIX"
check 'prerelease retry preserves release type' success openvsx,create,upload match absent absent
