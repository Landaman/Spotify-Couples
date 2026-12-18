/**
 * Validate and normalize a time-zone identifier supported by this runtime
 * @param value - Candidate from a cookie, request header, or browser
 * @returns A named time zone, or undefined for an unsupported identifier
 */
export function parseTimeZone(value: string | null | undefined): string | undefined {
	// Intl also accepts numeric offsets, which do not carry calendar or DST rules
	if (!value || !/^[a-z][a-z0-9_+/-]*$/i.test(value)) return undefined;

	try {
		return new Intl.DateTimeFormat('en', { timeZone: value }).resolvedOptions().timeZone;
	} catch {
		return undefined;
	}
}

/** Returns the location portion of an IANA identifier as a display label */
export function formatTimeZoneLabel(identifier: string): string {
	return identifier.slice(identifier.lastIndexOf('/') + 1).replaceAll('_', ' ');
}
