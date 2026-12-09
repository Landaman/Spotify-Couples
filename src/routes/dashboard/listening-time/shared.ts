import type { Enums } from '#supabase/schema.js';

/** Calendar bucket size returned by the listening time RPC */
export type ListeningTimeBucket = Enums<'listening_time_bucket'>;

/** Date label options for every listening time bucket size */
export const ListeningTimeBucketFormats = {
	day: { month: 'short', day: 'numeric' },
	month: { month: 'short', year: 'numeric' },
	year: { year: 'numeric' }
} as const satisfies Record<ListeningTimeBucket, Intl.DateTimeFormatOptions>;
