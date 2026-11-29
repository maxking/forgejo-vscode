/** Canonical HTTP(S) API base identity. Paths are case-sensitive and stay encoded. */
export function normalizeHttpInstanceUrl(value: string): string | undefined {
	const input = value.trim();
	if (!input || input.includes('?') || input.includes('#')) {
		return undefined;
	}

	try {
		const url = new URL(input.includes('://') ? input : `https://${input}`);
		if ((url.protocol !== 'http:' && url.protocol !== 'https:') || url.username || url.password) {
			return undefined;
		}
		// URL canonicalizes host case and default ports. ForgejoClient strips
		// trailing slashes from the base before adding /api/v1.
		return `${url.origin}${url.pathname.replace(/\/+$/, '')}`;
	} catch {
		return undefined;
	}
}
