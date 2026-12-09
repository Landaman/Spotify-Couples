import type { Enums } from '#supabase/schema.js';
import type { TopListensListener } from '../shared';

/** Calendar bucket size returned by the listening time RPC */
export type ListeningTimeBucket = Enums<'listening_time_bucket'>;

/** Date label options for every listening time bucket size */
export const ListeningTimeBucketFormats = {
	day: { month: 'short', day: 'numeric' },
	month: { month: 'short', year: 'numeric' },
	year: { year: 'numeric' }
} as const satisfies Record<ListeningTimeBucket, Intl.DateTimeFormatOptions>;

/**
 * Select the visible chart series in dashboard listener order
 * @param listener - Dashboard listener selection
 * @param partnerName - Name of the other listener
 * @returns The selected series with labels and colors
 */
export function getListeningTimeSeries(listener: TopListensListener, partnerName: string) {
	return (
		[
			{ key: 'you', label: 'You', color: 'var(--color-teal-600)' },
			{ key: 'partner', label: partnerName, color: 'var(--color-indigo-500)' }
		] as const
	).filter(({ key }) => listener === 'combined' || key === listener);
}
