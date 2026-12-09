/** Browser preference sent with subsequent dashboard requests */
export const ViewerTimeZoneCookie = 'viewer-time-zone';

/**
 * Validate and normalize a time-zone identifier supported by this runtime
 * @param value - Candidate from a cookie, request header, or browser
 * @returns A named time zone, or undefined for an unsupported identifier
 */
export function parseViewerTimeZone(value: string | null | undefined): string | undefined {
	// Intl also accepts numeric offsets, which do not carry calendar or DST rules
	if (!value || !/^[a-z][a-z0-9_+/-]*$/i.test(value)) return undefined;

	try {
		return new Intl.DateTimeFormat('en', { timeZone: value }).resolvedOptions().timeZone;
	} catch {
		return undefined;
	}
}
