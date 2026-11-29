import { matchingRemote, repositoryMatchesConfig } from '../../utils/gitRepositoryMatch';

describe('matchingRemote', () => {
  it('returns the repository remote whose Forgejo identity matches instead of preferring origin', () => {
    const upstream = { name: 'upstream', fetchUrl: 'git@git.example.com:owner/repo.git' };
    const repository = {
      state: { remotes: [{ name: 'origin', fetchUrl: 'git@other.example.com:fork/repo.git' }, upstream] }
    } as any;

    expect(matchingRemote(repository, 'owner', 'repo', 'https://git.example.com')).toBe(upstream);
  });

  it('matches only the normalized HTTP(S) base among same-host remotes', () => {
    const wrongRemotes = [
      { name: 'root', fetchUrl: 'https://git.example.com/owner/repo.git' },
      { name: 'other', fetchUrl: 'https://git.example.com/other/owner/repo.git' },
      { name: 'port', fetchUrl: 'https://git.example.com:8443/team/owner/repo.git' },
      { name: 'scheme', fetchUrl: 'http://git.example.com/team/owner/repo.git' },
    ];
    const matching = { name: 'team', fetchUrl: 'https://git.example.com/team/owner/repo.git' };
    const expectedBase = 'HTTPS://GIT.EXAMPLE.COM:443/team/';
    const otherRepository = { state: { remotes: wrongRemotes } } as any;
    const matchingRepository = { state: { remotes: [...wrongRemotes, matching] } } as any;

    expect(repositoryMatchesConfig(otherRepository, 'owner', 'repo', expectedBase)).toBe(false);
    expect(repositoryMatchesConfig(matchingRepository, 'owner', 'repo', expectedBase)).toBe(true);
    expect(matchingRemote(matchingRepository, 'owner', 'repo', expectedBase)).toBe(matching);
  });
});
