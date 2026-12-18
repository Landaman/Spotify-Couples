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

/**
 * Prefer the browser time zone and fall back to the request estimate only if detection fails
 * @param browserTimeZone - Undefined until detection finishes, null if unavailable
 * @param requestTimeZone - Validated estimate from the request
 * @returns The detected zone or the estimate once the browser has been checked
 */
export function defaultListeningTimeZone(
	browserTimeZone: string | null | undefined,
	requestTimeZone: string | undefined
): string | undefined {
	return browserTimeZone === null ? requestTimeZone : browserTimeZone;
}

/** Returns the location portion of an IANA identifier as a display label */
export function formatTimeZoneLabel(identifier: string): string {
	return identifier.slice(identifier.lastIndexOf('/') + 1).replaceAll('_', ' ');
}
