# Maintainer's Guide

This document contains workflows and commands for maintainers of the Forgejo VS Code Extension.

## Release Workflow

GitHub Actions is the only automated publisher. When you push a version tag to the public GitHub remote (`public` in the examples below), the workflow automatically:
1. Runs the main CI workflow: lint, audits, unit and Extension Host tests, the live Forgejo matrix, and the VSIX smoke test.
2. Checks the tag against `package.json`.
3. Packages one VSIX, publishes it to the VS Code Marketplace and Open VSX, and attaches it to a GitHub release.

Do not trigger a second release from the self-hosted Forgejo mirror.

### Publishing a Stable Release

```bash
# 1. Update version in package.json (creates a commit and tag)
npm version patch  # or minor, or major

# 2. Push the commit and its annotated version tag to GitHub
git push public master --follow-tags

# The CI workflow will automatically:
# - Run tests
# - Publish to VS Code Marketplace as stable release
# - Create a GitHub release
```

### Publishing a Pre-release Version

A hyphenated version tag marks a pre-release. Both registries receive a numeric
version (for example, `v0.3.0-alpha.1` publishes `0.3.0` with the pre-release
flag). Use a new numeric version for each upload, including the eventual stable
release. `package.json` can use the numeric version or match the full tag version.

#### Alpha Release

```bash
# 1. Update the package and lockfile
npm version 0.3.0 --no-git-tag-version

# 2. Commit and tag
git add package.json package-lock.json
git commit -m "chore: Prepare alpha release 0.3.0-alpha.1"
git tag -a v0.3.0-alpha.1 -m "Alpha release 0.3.0-alpha.1"

# 3. Push this tag to GitHub
git push public master v0.3.0-alpha.1

# Result: Published as pre-release, users must opt-in
```

#### Beta Release

```bash
# 1. Update version with beta identifier
npm version 0.3.1 --no-git-tag-version

# 2. Commit and tag
git add package.json package-lock.json
git commit -m "chore: Prepare beta release 0.3.1-beta.1"
git tag -a v0.3.1-beta.1 -m "Beta release 0.3.1-beta.1"

# 3. Push this tag to GitHub
git push public master v0.3.1-beta.1

# Result: Published as pre-release, users must opt-in
```

#### Release Candidate

```bash
# 1. Update version with rc identifier
npm version 0.3.2 --no-git-tag-version

# 2. Commit and tag
git add package.json package-lock.json
git commit -m "chore: Prepare release candidate 0.3.2-rc.1"
git tag -a v0.3.2-rc.1 -m "Release candidate 0.3.2-rc.1"

# 3. Push this tag to GitHub
git push public master v0.3.2-rc.1

# Result: Published as pre-release, users must opt-in
```

### Supported Version Formats

The workflow treats any semantic version containing a hyphenated pre-release
identifier as a pre-release (for example, `-alpha.1`, `-beta1`, or `-rc.2`).

| Version Format | Type | Published As |
|----------------|------|--------------|
| `v0.3.0` or `0.3.0` | Stable | Stable release |
| `v0.3.0-alpha.1` | Pre-release | Pre-release (--pre-release flag) |
| `v0.3.0-alpha1` | Pre-release | Pre-release |
| `v0.3.0-beta.1` | Pre-release | Pre-release |
| `v0.3.0-beta1` | Pre-release | Pre-release |
| `v0.3.0-rc.1` | Pre-release | Pre-release |

### Example Development Cycle

```bash
# Start development
v0.3.0-alpha.1  → Early testing phase
v0.3.1-alpha.2  → Bug fixes from alpha testing

# Feature complete, enter beta
v0.3.2-beta.1   → Feature complete, broader testing
v0.3.3-beta.2   → Beta bug fixes

# Release candidate
v0.3.4-rc.1     → Final testing before stable

# Stable release
v0.3.5          → Production release
```

## Manual Release (Without CI)

If you need to publish manually (e.g., CI is down):

```bash
# 1. Ensure tests pass
npm run lint
npm test

# 2. Package the extension (also compiles it)
npm run package -- --out release.vsix
# For a pre-release, use a numeric package version and add --pre-release.

# 3. Publish the same VSIX to both registries
npx vsce publish --packagePath release.vsix -p YOUR_VSCE_PAT
npx ovsx@1.4.0 publish release.vsix -p YOUR_OPEN_VSX_PAT

# 4. Create a GitHub release manually and attach the same VSIX.
```

## Checking Release Status

### View Workflow Runs

```bash
# Via GitHub web UI:
# https://github.com/maxking/forgejo-vscode/actions
```

### View Published Versions

- **VS Code Marketplace**: https://marketplace.visualstudio.com/items?itemName=maxking.forgejo-vscode
- **GitHub Releases**: https://github.com/maxking/forgejo-vscode/releases

### Check if Pre-release is Available

Users can opt-in to pre-release versions in VS Code:
1. Extensions panel → Find "Forgejo Integration"
2. Click gear icon → "Switch to Pre-Release Version"

## Troubleshooting

### Publish Workflow Failed

```bash
# 1. Check the workflow logs
# Visit: https://github.com/maxking/forgejo-vscode/actions

# 2. Common failures:

# Tests failed:
# - Rerun the failed jobs for transient failures.
# - If code needs to change, fix it on master and use a new numeric version.

# Version mismatch:
# - Ensure package.json version matches the tag
# - Delete the tag locally and from both remotes before recreating it
# - Fix package.json version
# - Recreate the tag

# VSCE_PAT expired:
# - Generate new token at: https://marketplace.visualstudio.com/manage
# - Update the GitHub Actions secret: Settings → Secrets and variables → Actions
```

If publishing only partly succeeded, rerun the failed jobs **on the same GitHub Actions run** before its saved VSIX expires (90 days). The workflow reuses the original file and uploads only to destinations where it is missing. If a destination just accepted the package but has not made it downloadable yet, wait for it to become available before rerunning.

A mismatched VSIX, incomplete GitHub asset, or expired/missing artifact after a partial release needs maintainer review. The workflow does not overwrite existing assets or ignore duplicate-version errors. Recover the exact original VSIX when possible; otherwise use a new numeric version.

### VS Code Marketplace Authentication

The workflow uses the `VSCE_PAT` secret configured in GitHub Actions.

**To regenerate the token:**

1. Visit https://marketplace.visualstudio.com/manage/publishers/maxking
2. Go to "Personal Access Tokens"
3. Create a new token with "Marketplace (Manage)" scope
4. Update in GitHub:
   - Go to repository Settings → Secrets and variables → Actions
   - Update `VSCE_PAT` with the new token

### Rollback a Release

If you need to unpublish a broken release:

```bash
# 1. Unpublish from VS Code Marketplace
npx vsce unpublish maxking.forgejo-vscode@0.3.0

# 2. Delete the tag
git tag -d v0.3.0
git push --delete public v0.3.0

# 3. Delete the GitHub release via web UI
# https://github.com/maxking/forgejo-vscode/releases

# 4. Fix the issue and publish a new version
```

### Testing Before Release

```bash
# Run full test suite
npm run lint
npm run test:unit:coverage
npm run test:integration

# Test the packaged extension locally
npm run package
code --install-extension forgejo-vscode-0.3.0.vsix

# Test in Extension Development Host
# Press F5 in VS Code
```

## Version Numbering Guidelines

Follow [Semantic Versioning](https://semver.org/):

- **Major (1.0.0)**: Breaking changes, incompatible API changes
- **Minor (0.1.0)**: New features, backward-compatible
- **Patch (0.0.1)**: Bug fixes, backward-compatible

### When to Use Pre-releases

- **Alpha (`-alpha.x`)**: Early development, unstable, breaking changes expected
- **Beta (`-beta.x`)**: Feature complete, testing phase, minor changes possible
- **RC (`-rc.x`)**: Release candidate, final testing, only critical fixes

## CI/CD Configuration

The publish workflow is defined in `.github/workflows/publish.yml` and reuses `.github/workflows/test.yml` as its release gate.

### Required Secrets

| Secret | Description | Where to Get |
|--------|-------------|--------------|
| `VSCE_PAT` | VS Code Marketplace Personal Access Token | https://marketplace.visualstudio.com/manage |
| `OPEN_VSX_PAT` | Open VSX publishing token | https://open-vsx.org/user-settings/tokens |
| `GITHUB_TOKEN` | GitHub release token (auto-provided) | N/A (automatic) |

### Workflow Triggers

The workflow runs on any tag matching:
- `v*.*.*` (e.g., `v0.3.0`, `v1.0.0-beta.1`)
- `*.*.*` (e.g., `0.3.0`, `1.0.0-rc.1`)

### Workflow Steps

1. Run the reusable test workflow, including the live matrix and VSIX smoke test.
2. Verify the tag and package version, and detect pre-release tags.
3. Package the stable or pre-release VSIX once and save it as a workflow artifact before publishing.
4. Publish that VSIX to both registries and attach it to a GitHub release. On reruns, compare existing downloads against the saved file before skipping any destination.

## Maintenance Checklist

### Before Each Release

- [ ] All tests passing locally
- [ ] CHANGELOG.md updated (if exists)
- [ ] Version bumped in `package.json` and `package-lock.json`
- [ ] No uncommitted changes
- [ ] Branch is up to date with remote

### After Each Release

- [ ] Verify extension published to marketplace
- [ ] Check GitHub release created
- [ ] Test installation from marketplace
- [ ] Monitor for user reports/issues

### Regular Maintenance

- [ ] Update dependencies monthly: `npm outdated && npm update`
- [ ] Check for VS Code API updates
- [ ] Review and close stale issues
- [ ] Update documentation as needed
- [ ] Rotate VSCE_PAT token yearly (security best practice)

## Dependency Notes

### Playwright Version Pinning

Playwright is pinned to `~1.52.0` for compatibility with `@mshanemc/vscode-test-playwright@0.0.1-beta14`,
which depends on Playwright 1.52.x APIs. Do not upgrade Playwright without testing the e2e VS Code
tests (`npm run test:e2e:vscode`). This constraint can be relaxed once the upstream package publishes
a stable release with broader Playwright version support.

### @mshanemc/vscode-test-playwright Patch

The `@mshanemc/vscode-test-playwright` package has a bug in its `exports` map — it is missing the
`./dist/injected/index.js` subpath entry. We use `patch-package` (via the `postinstall` script)
to add this entry automatically. The patch file is at `patches/@mshanemc+vscode-test-playwright+0.0.1-beta14.patch`.

## Support

For questions or issues with the release process:
- Create an issue: https://github.com/maxking/forgejo-vscode/issues
- Check workflow logs: https://github.com/maxking/forgejo-vscode/actions
- Review this guide: `MAINTAINERS.md`
