# Agent Instructions

## Keep These Instructions Current

ALWAYS edit `AGENTS.md` in the same change/PR when a code review, bug, or pattern reveals a recurring repo-specific coding issue or best practice. Keep additions focused on durable, codebase-specific patterns rather than general or evolving AI capability guidance.

## Remote Repository Workflow

This project has a public GitHub repository and a self-hosted Forgejo repository:

- Public/open-source repository: GitHub (`github.com`)
- Self-hosted repository: `git.araj.me`

Before running repo, issue, or pull request commands, identify the target remote/host from the current branch and task context. Use `fj` with an explicit remote or host for the self-hosted Forgejo repository, and GitHub tooling for the public GitHub repository, so actions land on the intended repository:

- Inspect repository metadata with `fj repo view -R <remote>` or `fj -H <host> repo view <owner/repo>`.
- Search, view, and browse issues with `fj issue search -R <remote>`, `fj issue view -R <remote> <number>`, and `fj issue browse -R <remote> <number>`.
- Create and inspect pull requests with `fj pr create`, `fj pr view`, `fj pr status`, and `fj pr browse`; pass `-R <remote>` when operating from a local checkout and `--repo <owner/repo>` when creating a PR for a specific repository.
- Use `git.araj.me` for pull request creation, inspection, and follow-up by default. Do not open pull requests on GitHub unless the user explicitly asks for a public GitHub PR.
- Use GitHub only for public repository or issue references when a task explicitly mentions the open-source/public project.

Always open regular pull requests by default. Do not create draft PRs unless the user explicitly asks for a draft; with `fj pr create`, avoid a `WIP: ` title prefix unless a draft PR is requested.

## Repo-Specific Coding Guidance

- Prefer `ForgejoClient`/`forgejo-ts` methods, especially `rawRequest()`, over ad-hoc `fetch` calls so timeout, logging, auth headers, and proxy behavior stay consistent.
- If new Forgejo/Gitea API functionality is generally useful beyond this extension, implement it in the `forgejo-ts` client library first and consume it here instead of adding extension-only wrapper methods.
- Do not perform speculative network requests during extension activation or provider construction; defer network work until the user invokes the feature.
- When passing remote URLs to the Git extension, filter out missing or empty URL strings using explicit TypeScript type guards (e.g., `(url): url is string => typeof url === 'string' && url.length > 0`) to satisfy strict typing.
- VS Code authentication providers must have both manifest contribution and runtime registration, and provider disposables should be pushed to `context.subscriptions`.
- Authentication sessions should respect requested scopes when VS Code calls `getSessions(scopes)` or `createSession(scopes)`.
- Configuration-change listeners can race with explicit create/remove flows; avoid double-firing auth/session events after awaited config updates by checking the in-memory cache (e.g. `_knownSessions`) before emitting.
- Add focused unit tests for provider/session lifecycle behavior and race fixes.
- Git remote source providers should set `icon` to the contributed Forgejo icon id (`forgejo-logo`) so VS Code/Cursor clone pickers show the branded provider icon.
- Prefer VS Code Git extension repository detection (`git.repositories`/`getRepository(uri)`) before shelling out from `workspaceFolders[0]`, so nested repositories detected by VS Code are respected.
- Guard optional VS Code API namespaces (for example `vscode.extensions`) in runtime code because Jest's lightweight VS Code mock may omit them.
- Never read `Extension.exports` before confirming `isActive`: VS Code's getter throws while the extension is still activating, and that throw inside `activate()` silently unregisters every command registered after it (Codeberg issue #33). Use `getGitApi()`/`getGitApiAsync()` from `src/utils/gitUtils.ts` instead of touching `vscode.extensions` directly, and wrap optional feature setup (for example the status bar controller) in try/catch inside `activate()` so a single feature failure cannot abort command registration.
- When grouping detected Git repositories for Forgejo views, deduplicate by normalized Forgejo remote identity (`instanceUrl/owner/repo`) so multiple local worktrees of the same repository do not appear as duplicate repo groups.
- Multi-repository Forgejo views should activate the VS Code Git extension before reading `git.repositories`; otherwise they may show no configuration before the Git extension has activated.
- Tree items and webview commands that originate from a repository group must carry enough repository identity (especially `instanceUrl`) into follow-up API calls; do not re-resolve with the active editor/default config for nested or multi-instance workflows.
- Tree items with commands or async-loaded children should set stable `TreeItem.id` values that include repository identity, and providers should not fire tree refresh events from inside `getChildren()`.
- If the same Forgejo item can appear under multiple tree groups, include the group/query identity in that item and child `TreeItem.id`; VS Code requires IDs to be unique across the whole tree, not only among siblings.
- When extending custom URI schemes, make optional path segments self-identifying or versioned; do not infer new URI formats from segment count when legacy file paths can contain arbitrary nested segments.
- Skip VS Code Git extension repository discovery when there are no workspace folders so no-config command/provider paths do not wait on repository discovery timeouts.
- When auto-detecting from a Git remote, never fall back to a configured default instance if the detected remote host does not match; use an HTTP(S) remote host unauthenticated or return no config for unmatched SSH remotes.
- When adding fields to `ForgejoInstance` or `forgejo.instances`, update the package schema, onboarding/manage-instance UX, README configuration docs, and focused tests together.
- Every change should add a README News entry under the current version and link to the public GitHub issue or PR when one exists; user-facing releases should also bump `package.json`/`package-lock.json` together.
- Keep pull request live-test coverage in the main `.github/workflows/test.yml` workflow so merge gates include the Forgejo live matrix. GitHub-hosted jobs reach Forgejo service containers through published loopback ports; do not rely on Docker images persisting across jobs.
- `.github/workflows/publish.yml` is the only automated extension publisher. Reuse the main test workflow to gate tagged releases; save one VSIX before publishing and restore it on reruns. Skip an existing registry version or release asset only after matching its bytes to that VSIX. Never suppress duplicate-version or other CLI failures. Do not add a publisher on the Forgejo mirror.
- Keep CI's Extension Host and live Playwright tests on the same explicit `VSCODE_TEST_VERSION`; verify both test tracks before advancing the pin.
- Avoid unbounded pull request, issue, and workflow-run fetches in tree providers; page Open/Draft/Merged/Closed PR groups, issue groups, and Actions history behind initial render, expansion, or explicit load-more actions.
- Deduplicate paged tree-provider API results before rendering stable `TreeItem.id` values; overlapping pages from large repositories must not register duplicate visible items.
- Remote repository branch pickers must not assume the first branch API page is complete; expose later pages through bounded load-more or server-backed search and deduplicate overlapping branch names before rendering picker items.
- Forgejo's repository contents endpoint returns a raw array with no total-count metadata, so remote directory tree providers cannot know the true page count up front; treat a full-size page as a signal there may be more, expose later pages through an explicit load-more tree row, and deduplicate entries by path since results can overlap across pages.
- For authenticated review-requested PR queries, use `/repos/issues/search` with `review_requested=true` and filter results back to the selected repository before hydrating PR details; repository issue listing supports `created_by`/`assigned_by`/`mentioned_by` but not `review_requested_by`.
- For tree-view pagination changes, add VS Code Playwright coverage that opens the contributed view, interacts with visible tree rows, and uses mocked API pages so the UI behavior is deterministic.
- Forgejo timeline API rows use `type` for the action name, while detail webviews use `type` as a local activity discriminator; normalize the API action into `event` before assigning local activity types, and filter timeline comments when comments are fetched separately.
- Detail webviews should receive normalized activity view models rather than raw API rows; flatten nested Forgejo commit fields such as `commit.message`, `commit.author.date`, and `author.login` before rendering.
- Forgejo label timeline rows use a single `label` action; `body: "1"` means the label was added, while an empty body means it was removed. Time-tracking timeline rows expose exact durations through `tracked_time.time`.
- Issue detail comment composers should be gated by the resolved repository config token and shown directly in the detail view when commenting is available; do not hide authenticated issue commenting behind a separate reveal button.
- Workflow file diagnostics must stay local and bounded; do not add network validation for `.forgejo/workflows`, `.gitea/workflows`, or `.github/workflows` during activation or document validation.
- Keep the TypeScript workflow schema traversal aligned with the pinned Forgejo runner validator: schema `string` definitions accept any YAML scalar through its textual value, typed booleans/numbers follow `yaml.v3` decoding, `one-of` branches are probed in order, and upstream-ignored `required`/`require-non-empty` metadata must not become extension-only false positives. See `src/diagnostics/AGENTS.md` for upstream sources and the parity update procedure.
- Keep the vendored workflow schema publish-safe for Open VSX: password properties should use object mappings like `{ "type": "non-empty-string" }` instead of `"password": "non-empty-string"`, and schema refresh tooling should preserve that sanitization.
- Issue context commands that need local Git state should preserve repository identity from `IssueTreeItem` and use the VS Code Git extension API for repository selection and branch operations instead of shelling out from a workspace root.
- Start-work-on-issue branch creation should call the VS Code Git extension's `createBranch(name, checkout, ref)` API, using `forgejo.startWorkOnIssueBaseRef` as the parent ref.
- Start-work-on-issue must not silently choose among multiple matching local worktrees; show a repository picker with full paths so the user intentionally selects the target worktree before checkout.
- Remote repository browsing must keep instance URL, owner, repo, branch, and path identity in tree items and virtual document URIs, and public no-token access must not fall back to unrelated configured instances or tokens.
- PR detail commands that open local files must preserve the PR's instance, owner, and repo identity when resolving local Git repositories; do not fall back to workspace-wide file searches when that explicit identity has no matching local checkout.
- Credential migrations and final-instance removal must inspect and clear global, workspace, and resource-scoped workspace-folder settings; pair each legacy token with the `instanceUrl` value from that exact configuration scope, migrate only to a normalized URL match, and preserve unmatched legacy credentials.
- Bounded issue and pull request detail histories must retain the newest 50 entries across API page boundaries, deduplicate overlapping pages, and avoid claiming the sample is newest if bounded page discovery cannot prove that.
- Local PR Git operations must select the remote matching the PR's instance/owner/repository identity; checkout fetches the advertised PR head, while merge-commit revert fetches the validated advertised base branch that contains the merge commit.
- Forgejo Actions task rows use job/task `id` values that differ from repository-local `run_number`; rerun commands must carry the run number, resolve it to the API run id, and only then call the rerun endpoint.
- Fork pull request diff documents must use the base repository identity for merge-base content and `head.repo.full_name` for head-SHA content, while inline review API context remains scoped to the base pull request repository.
- Treat SecretStorage token writes and deletes as observable configuration changes: authentication sessions, remote-source providers, and authenticated views must refresh without requiring an unrelated settings edit.
- Connection tests with a supplied token must call an authenticated endpoint such as `/user`; a successful public `/version` response does not validate credentials.
- PR checkout and revert actions must resolve the local repository through the VS Code Git API using instance/owner/repo identity. Use Git API operations when available; for operations it does not expose, invoke `git` with an argument array and the matched repository cwd, never by interpolating API values into a terminal shell command.
- Webviews that begin loading before their `ready` message must retain both pending data and pending errors so fast failures do not leave an indefinite loading screen.
- Publishing must validate the local commit/content state and chosen remote name before creating the server-side repository, so predictable local failures do not leave orphan repositories.
- Share the Git extension's initial repository-discovery readiness promise across view/config consumers; repeated view refreshes should parse current repositories without paying a new quiet-period delay.
- Detail webviews should fetch independent bounded activity pages concurrently and use request generations so an older refresh cannot overwrite a newer result.
- Workflow task rows expose `run_number`, but Actions detail/job/rerun API routes require the ActionRun `id`; resolve that id explicitly before calling `/actions/runs/{id}` endpoints.
- Keep `ForgejoClient.getWorkflowRunByNumber()` as a narrowly documented compatibility wrapper only while forgejo-ts 0.4.1 lacks Forgejo's `run_number` list filter; do not generalize this exception into new extension-only API wrappers.

## Architecture & Code Patterns

### Activation

- The extension's `activationEvents` is `onStartupFinished`. Do not change it to a view-based activation event; doing so has caused circular-dependency regressions in the past.

### API client

- `src/api/forgejoClient.ts` is a thin backward-compatible wrapper around the [`forgejo-ts`](https://codeberg.org/maxking/forgejo-ts) client library. Prefer extending or composing that wrapper rather than introducing new raw `fetch` paths.
- All authenticated requests use the header `Authorization: token <TOKEN>`. Tokens are stored via `src/utils/secretStorage.ts` (VS Code `SecretStorage`), not in plain settings.
- Required token scopes: `read:repository` (PRs, files, refs) and `read:issues` (issues, comments).

### Forgejo API quirks

- `GET /api/v1/repos/{owner}/{repo}/issues` returns **both** issues and pull requests. Always filter out items that have a non-null `pull_request` field before rendering in the Issues tree.
- Normalize bare `null` activity pages to an empty list before rendering; treat null items as terminal even when pagination metadata says another page exists.
- Base URL format: `{instanceUrl}/api/v1/repos/{owner}/{repo}/...`. `forgejoClient` always normalizes remotes to HTTPS before issuing requests.
- For review-requested PR queries, the repository-scoped issue listing endpoint does **not** support `review_requested_by`. Use `/repos/issues/search` with `review_requested=true` and filter the results back to the selected repository before hydrating PR details.

### Git remote detection (`src/utils/gitUtils.ts`)

Supported URL formats:

- HTTPS: `https://git.example.com/owner/repo.git`
- SSH scp-style: `git@git.example.com:owner/repo.git`
- SSH protocol: `ssh://git@git.example.com/owner/repo.git`

Parsing extracts the instance URL, owner, and repo name and converts to HTTPS for API calls.

### Console logging

Always prefix logs with `[Forgejo]` so they can be filtered in the Developer Tools console:

```typescript
console.log('[Forgejo] Fetching pull requests...');
console.error('[Forgejo] Error:', error);
```

Use the shared logger adapter (`src/utils/forgejoLoggerAdapter.ts`) when the call site already has a `ForgejoClient` available.

### Tree providers

- Implement `vscode.TreeDataProvider<T>`. Use an internal `EventEmitter` for `onDidChangeTreeData` and expose a `refresh()` method that fires it.
- Return a `MessageItem` (error or info) from `getChildren()` when the provider has an error or no data, instead of returning an empty array. This keeps the tree view informative.
- Group items by state (Open/Closed/Draft/Merged) at the top level.
- Never fire tree refresh events from inside `getChildren()`. Trigger refreshes only from explicit user actions or configuration-change listeners.

### VS Code extension conventions

- Command IDs must match the IDs declared in `package.json` `contributes.commands`. Register them in `activate()` and push the resulting `vscode.Disposable` to `context.subscriptions`.
- View IDs must match `package.json` `contributes.views`. Register providers with `vscode.window.createTreeView()` and add the returned view to `context.subscriptions`.
- Settings belong in `package.json` under `contributes.configuration`. Read them via `vscode.workspace.getConfiguration('forgejo')` and write with `config.update(key, value, ConfigurationTarget.Global)`.
- Keep `package.json` manifest object keys unique. When adding menu contributions such as `contributes.menus.commandPalette`, extend the existing array instead of adding a second key because JSON parsing silently keeps only the later entry.

### Testing strategy

The project uses a multi-track testing strategy. Pick the right track for the change:

- **Jest unit tests** (`npm run test:unit`, `npm run test:unit:watch`, `npm run test:unit:coverage`): fast tests of pure logic with no VS Code API. Lives in `src/__tests__/`.
- **Mocha + `@vscode/test-cli` integration tests** (`npm run test:integration`): tests that need a real Extension Host (tree providers, command registration, activation). Lives in `src/test/suite/`.
- **Playwright E2E tests** (`npm run test:e2e`, `npm run test:e2e:vscode`): UI-level tests against a launched VS Code instance. Use `npm run test:e2e:live` against a real Forgejo when needed.
- **Live API tests** (`npm run test:live`): require a running Forgejo instance (see `docker-compose.e2e.yml`).

Pre-commit gate: `npm run lint && npm run test:unit && npm run compile`.
Pre-push gate: `npm run test:ci` (lint + unit coverage + integration).

GitHub Actions runs unit and Extension Host tests on Node 18 and 20, live API tests on Forgejo 11–13, and the live Playwright smoke suite on Forgejo 13.

## Landing the Plane (Session Completion)

Before pushing, ask the user for confirmation unless they have explicitly requested a push/merge in the current task.

Before merging any PR, ask the user for confirmation even if the PR appears ready.

**When ending a work session**, you MUST complete ALL steps below. Work is NOT complete until `git push` succeeds.

**MANDATORY WORKFLOW:**

1. **File follow-up notes** - Document anything that needs follow-up
2. **Run quality gates** (if code changed) - Tests, linters, builds
3. **PUSH TO REMOTE** - This is MANDATORY:
   ```bash
   git pull --rebase
   git push
   git status  # MUST show "up to date with origin"
   ```
4. **Clean up** - Clear stashes, prune remote branches
5. **Verify** - All changes committed AND pushed
6. **Hand off** - Provide context for next session

**CRITICAL RULES:**
- Work is NOT complete until `git push` succeeds
- NEVER stop before pushing - that leaves work stranded locally
- NEVER say "ready to push when you are" - YOU must push
- If push fails, resolve and retry until it succeeds
- Do not amend commits or force-push ongoing PR branches; add follow-up commits and push normally so reviewers can track incremental changes.

## Building and Installing Extension

**ALWAYS build the extension after making changes** to verify it compiles correctly.

**Build command:**
```bash
npm run compile
```

**Package for distribution:**
```bash
vsce package --allow-missing-repository
```

**After building, ALWAYS ask the user:**
> "Would you like me to install the extension in VS Code?"

**Install command (run only if user says yes):**
```bash
code --install-extension forgejo-vscode-0.1.0.vsix --force
```

**Why?**
- Building catches TypeScript errors before committing
- Installing allows immediate testing of changes
- The `--force` flag ensures the extension is updated even if same version


## Starting Work (Always Create Worktree)

**Before writing any code**, ask the user:
> "Would you like me to create a new worktree for this work?"

If the user says yes but does not provide a branch name, choose a concise, relevant branch name yourself instead of asking a follow-up question.

**Worktree Location:** `.worktrees/<branch-name>/`

**Command sequence:**
```bash
# Use a concise branch name based on the work if the user does not provide one.
# Example branch: feature-auth-fix
mkdir -p .worktrees
git worktree add .worktrees/feature-auth-fix -b feature-auth-fix
cd .worktrees/feature-auth-fix
```
