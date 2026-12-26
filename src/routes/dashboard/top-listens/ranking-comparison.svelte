<script lang="ts">
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import { ListenerColors, TopListensCategories, type TopListensCategory } from '../shared';
	import RankingRow from './ranking-row.svelte';
	import type { RankingQuery } from './rankings.remote';

	/** Both rankings for one category and date range */
	interface Props {
		/** Live results covering both listeners' top five */
		query: RankingQuery;
		/** Category used for labels and artwork */
		category: TopListensCategory;
		/** Other listener's display name */
		partnerName: string;
	}

	const { query, category, partnerName }: Props = $props();
	const gradient = $props.id();
	let selectedId = $state<string>();

	/**
	 * Use Spotify IDs to distinguish namesakes and the genre itself for genre rows
	 * @param entry - A ranking result for either listener
	 * @returns Common display fields, play counts and ranks for both listeners
	 */
	function describe(entry: NonNullable<RankingQuery['current']>[number]) {
		const item = 'track' in entry ? entry.track : entry;
		return {
			id: 'id' in item ? item.id : item.name,
			name: item.name,
			picture:
				'track' in entry
					? entry.track.album.picture_url
					: 'picture_url' in entry
						? entry.picture_url
						: null,
			artists: 'artists' in item ? item.artists.map((artist) => artist.name).join(', ') : '',
			plays: { you: entry.user_plays, partner: entry.partner_plays },
			rank: { you: entry.user_rank, partner: entry.partner_rank }
		};
	}

	const pending = $derived(query.loading || (!query.ready && !query.error));
	const items = $derived(pending || query.error ? [] : (query.current ?? []).map(describe));
	const message = $derived.by(() => {
		if (pending) return 'Loading…';
		if (query.error) return `Couldn’t load top ${TopListensCategories[category].toLowerCase()}.`;
		return category === 'genre' ? 'No genre data in this range.' : 'No plays in this range.';
	});

	/** Each listener's top five in rank order, viewer first */
	const listeners = $derived(
		(['you', 'partner'] as const).map((listener) => ({
			listener,
			label: listener === 'you' ? 'You' : partnerName,
			entries: items
				.flatMap((item) => {
					const position = item.rank[listener];
					return position === null ? [] : [{ ...item, position, plays: item.plays[listener] }];
				})
				.sort((first, second) => first.position - second.position)
		}))
	);
	/** Selection to highlight, ignored if a refresh drops it from both lists */
	const activeId = $derived(items.some(({ id }) => id === selectedId) ? selectedId : undefined);
	const matches = $derived(
		items.flatMap(({ id, rank }) =>
			rank.you === null || rank.partner === null
				? []
				: [{ id, from: rank.you - 1, to: rank.partner - 1 }]
		)
	);
	const summary = $derived(
		listeners.every(({ entries }) => entries.length)
			? `${matches.length} shared ${matches.length === 1 ? 'favorite' : 'favorites'}`
			: ''
	);
</script>

<div class="grid grid-cols-[1fr_auto_1fr] items-center gap-2 text-xs font-semibold sm:text-sm">
	{#each listeners as { listener, label }, index (listener)}
		{#if index === 1}
			<span role="status">{summary}</span>
		{/if}
		<span class={['flex min-w-0 items-center gap-1.5', listener === 'partner' && 'justify-end']}>
			<span class={['size-2 shrink-0 rounded-full', ListenerColors[listener].dot]}></span>
			<span class="truncate" title={label}>{label}</span>
		</span>
	{/each}
</div>
<div
	class="grid grid-cols-[minmax(0,1fr)_16%_minmax(0,1fr)] sm:grid-cols-[minmax(0,1fr)_24%_minmax(0,1fr)]"
>
	{#each listeners as { listener, label, entries }, index (listener)}
		{@const partner = listener === 'partner'}
		{#if index === 1}
			<!-- One viewBox unit per fixed-height row keeps curves centered even for unequal lists -->
			<div class="relative mx-1.5 sm:mx-3">
				{#if matches.length}
					<svg
						aria-hidden="true"
						class="absolute inset-0 size-full"
						viewBox={`0 0 1 ${Math.max(listeners[0].entries.length, listeners[1].entries.length)}`}
						preserveAspectRatio="none"
					>
						<defs>
							<linearGradient id={gradient} gradientUnits="userSpaceOnUse" x1="0" x2="1">
								<stop class="text-teal-600 dark:text-teal-400" stop-color="currentColor" />
								<stop
									offset="1"
									class="text-indigo-500 dark:text-indigo-400"
									stop-color="currentColor"
								/>
							</linearGradient>
						</defs>
						{#each matches as { id, from, to } (id)}
							<path
								d={`M0 ${from + 0.5} C.4 ${from + 0.5} .6 ${to + 0.5} 1 ${to + 0.5}`}
								fill="none"
								stroke={`url(#${gradient})`}
								vector-effect="non-scaling-stroke"
								stroke-width={activeId === id ? 5 : 3}
								opacity={activeId && activeId !== id ? 0.15 : 1}
							/>
						{/each}
					</svg>
				{/if}
			</div>
		{/if}
		<div
			class={[
				'min-w-0',
				partner && 'text-right',
				!entries.length && listeners.some((side) => side.entries.length) && 'self-center'
			]}
		>
			<div role="status" class={[pending && 'sr-only', 'text-xs text-muted-foreground sm:text-sm']}>
				{#if !entries.length}<span class="sr-only">{label}: </span>{message}{/if}
			</div>
			{#if pending}
				{#each Array(5) as _, row (row)}
					<div class={['flex h-16 items-center gap-2', partner && 'flex-row-reverse']}>
						{#if category !== 'genre'}<Skeleton class="size-7 shrink-0 sm:size-11" />{/if}
						<Skeleton class="h-4 w-2/3" />
					</div>
				{/each}
			{:else if entries.length}
				<ol aria-label={`${label} · Top ${TopListensCategories[category]}`}>
					{#each entries as entry (entry.id)}
						<li>
							<RankingRow
								{entry}
								{category}
								{listener}
								{label}
								active={activeId === entry.id}
								dimmed={!!activeId && activeId !== entry.id}
								onclick={() => (selectedId = selectedId === entry.id ? undefined : entry.id)}
							/>
						</li>
					{/each}
				</ol>
			{/if}
		</div>
	{/each}
</div>
