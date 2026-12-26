import type { Enums } from '#supabase/schema.js';

export const ShowPartnerSearchParameter = 'showPartner';

/** Individual listeners compared in rank order */
export const TopListensListeners = [
	'you',
	'partner'
] as const satisfies readonly Enums<'top_listens_listener'>[];

/** Listener whose plays determine an individual ranking */
export type TopListensListener = (typeof TopListensListeners)[number];

/** Date ranges for ranking recorded plays, with All Time as the default */
export const TopListensDateRanges = [
	{ label: 'All Time', days: undefined },
	{ label: 'Last 7 Days', days: 7 },
	{ label: 'Last 30 Days', days: 30 },
	{ label: 'Last 90 Days', days: 90 }
] as const;

/**
 * Look up a dashboard date range from its URL parameter
 * @param value - Raw value from the URL, or null for all time
 * @returns The matching range, or undefined for an unsupported value
 */
export function findTopListensDateRange(value: string | null) {
	return TopListensDateRanges.find(({ days }) => (days?.toString() ?? null) === value);
}

/** Display labels for the category selector and empty states */
export const TopListensCategories = {
	song: 'Songs',
	artist: 'Artists',
	album: 'Albums',
	genre: 'Genres'
} as const;

/** Categories available in the Top Listens card */
export type TopListensCategory = keyof typeof TopListensCategories;

/**
 * Check whether a URL or selector value names a supported category
 * @param value - Raw value from the URL or selector
 * @returns Whether the value is a Top Listens category
 */
export function isTopListensCategory(value: string | null): value is TopListensCategory {
	return value !== null && Object.hasOwn(TopListensCategories, value);
}

/**
 * Read a dashboard category from its URL parameter
 * @param value - Raw category from the URL
 * @returns The requested category or Songs by default
 */
export function parseTopListensCategory(value: string | null): TopListensCategory {
	return isTopListensCategory(value) ? value : 'song';
}

/** Date and listener sent to a ranking query */
export interface RankingFilters {
	/** Listener whose plays determine the ranking */
	listener: TopListensListener;
	/** Number of days to include, or null for all time */
	rangeDays: number | null;
}
