import type { Enums } from '#supabase/schema.js';

/** Calendar bucket size returned by the listening time RPC */
export type ListeningTimeBucket = Enums<'listening_time_bucket'>;

/** Date label options for every listening time bucket size */
export const ListeningTimeBucketFormats = {
	day: { month: 'short', day: 'numeric' },
	month: { month: 'short', year: 'numeric' },
	year: { year: 'numeric' }
} as const satisfies Record<ListeningTimeBucket, Intl.DateTimeFormatOptions>;

/**
 * Build the chart series for both listeners
 * @param partnerName - Name of the other listener
 * @returns Both series with labels and colors
 */
export function getListeningTimeSeries(partnerName: string) {
	return [
		{ key: 'you', label: 'You', color: 'var(--color-teal-600)' },
		{ key: 'partner', label: partnerName, color: 'var(--color-indigo-500)' }
	] satisfies { key: 'you' | 'partner'; label: string; color: string }[];
}
