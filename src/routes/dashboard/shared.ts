export const ShowPartnerSearchParameter = 'showPartner';

/** Classes that identify each listener in the rankings */
export const ListenerColors = {
	you: { dot: 'bg-teal-600', count: 'text-teal-700 dark:text-teal-400' },
	partner: { dot: 'bg-indigo-500', count: 'text-indigo-600 dark:text-indigo-400' }
} as const;

/** Side of the comparison: the viewer or their partner */
export type Listener = keyof typeof ListenerColors;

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
