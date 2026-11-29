import type { Remote, Repository } from '../types/git';
import { parseRemoteUrl } from './gitUtils';
import { normalizeHttpInstanceUrl } from './instanceUrl';

export type { Repository, Remote } from '../types/git';

/**
 * Returns the first non-empty remote URL (fetch, then push) for a Git remote.
 * Filters out missing/empty URL strings so they satisfy strict typing.
 */
export function remoteUrl(remote: Remote): string | undefined {
	return [remote.fetchUrl, remote.pushUrl].find(
		(url): url is string => typeof url === 'string' && url.length > 0
	);
}

function remoteMatchesConfig(remote: Remote, owner: string, repo: string, instanceUrl?: string): boolean {
	const url = remoteUrl(remote);
	const parsed = url ? parseRemoteUrl(url) : null;
	if (parsed?.owner !== owner || parsed.repo !== repo) {
		return false;
	}
	if (!instanceUrl) {
		return true;
	}

	const expectedBase = normalizeHttpInstanceUrl(instanceUrl);
	if (!expectedBase) {
		return false;
	}
	if (parsed.instanceUrl) {
		return normalizeHttpInstanceUrl(parsed.instanceUrl) === expectedBase;
	}

	// SSH does not advertise a web/API base; preserve its host comparison.
	const { host, hostname } = new URL(expectedBase);
	return parsed.remoteHost === host || parsed.remoteHost === hostname;
}

/**
 * Whether a VS Code Git repository's remotes point at the given Forgejo
 * owner/repo (and instance URL when one is known).
 *
 * Used to keep branch/PR operations bound to the same local checkout that the
 * resolved Forgejo config came from, instead of shelling out in an unrelated
 * workspace folder.
 */
export function repositoryMatchesConfig(
	repository: Repository,
	owner: string,
	repo: string,
	instanceUrl?: string
): boolean {
	return repository.state.remotes.some(remote => remoteMatchesConfig(remote, owner, repo, instanceUrl));
}

export function matchingRemote(
	repository: Repository,
	owner: string,
	repo: string,
	instanceUrl?: string
): Remote | undefined {
	return repository.state.remotes.find(remote => remoteMatchesConfig(remote, owner, repo, instanceUrl));
}
