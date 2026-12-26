<script lang="ts">
	import SpotifyItemPicture from '#lib/components/spotify-item-picture.svelte';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import {
		TopListensCategories,
		type TopListensCategory,
		type TopListensListener
	} from '../shared';
	import type { RankingQuery } from './rankings.remote';

	/** Both rankings for one category and date range */
	interface Props {
		/** Individual queries in viewer, partner order */
		queries: {
			/** Owner of this ranking */
			listener: TopListensListener;
			/** Live results for this listener */
			query: RankingQuery;
		}[];
		/** Category used for labels and artwork */
		category: TopListensCategory;
		/** Other listener's display name */
		partnerName: string;
	}

	const { queries, category, partnerName }: Props = $props();
	const gradient = $props.id();
	let selectedId = $state<string>();

	/**
	 * Use Spotify IDs to distinguish namesakes and the genre itself for genre rows
	 * @param entry - An individual ranking result
	 * @returns Common display fields and play counts for both listeners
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
			plays: entry.plays,
			you: entry.user_plays,
			partner: entry.partner_plays
		};
	}

	const listeners = $derived(
		queries.map(({ listener, query }) => {
			const pending = query.loading || (!query.ready && !query.error);
			const entries = pending || query.error ? [] : (query.current ?? []).map(describe);
			let message = '';
			if (pending) message = 'Loading…';
			else if (query.error)
				message = `Couldn’t load top ${TopListensCategories[category].toLowerCase()}.`;
			else if (!entries.length)
				message = category === 'genre' ? 'No genre data in this range.' : 'No plays in this range.';
			return {
				listener,
				label: listener === 'you' ? 'You' : partnerName,
				pending,
				entries,
				message,
				error: query.error
			};
		})
	);
	/** Only claim an exclusive favorite when both rankings are available */
	const ready = $derived(listeners.every(({ pending, error }) => !pending && !error));
	const selected = $derived(
		listeners.flatMap(({ entries }) => entries).find((entry) => entry.id === selectedId)
	);
	const matches = $derived(
		listeners[0].entries.flatMap(({ id }, from) => {
			const to = listeners[1].entries.findIndex((entry) => entry.id === id);
			return to < 0 ? [] : [{ id, from, to }];
		})
	);
	const selectedMatch = $derived(matches.find(({ id }) => id === selectedId));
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
			<span
				class={[
					'size-2 shrink-0 rounded-full',
					listener === 'you' ? 'bg-teal-600' : 'bg-indigo-500'
				]}
			></span>
			<span class="truncate" title={label}>{label}</span>
		</span>
	{/each}
</div>
<div
	class="grid grid-cols-[minmax(0,1fr)_16%_minmax(0,1fr)] sm:grid-cols-[minmax(0,1fr)_24%_minmax(0,1fr)]"
>
	{#each listeners as { listener, label, pending, entries, message }, index (listener)}
		{@const partner = listener === 'partner'}
		{@const countColor = partner
			? 'text-indigo-600 dark:text-indigo-400'
			: 'text-teal-700 dark:text-teal-400'}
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
								stroke-width={selected?.id === id ? 5 : 3}
								opacity={selected && selected.id !== id ? 0.15 : 1}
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
				ready && !entries.length && listeners.some((side) => side.entries.length) && 'self-center'
			]}
		>
			<div role="status" class={[pending && 'sr-only', 'text-xs text-muted-foreground sm:text-sm']}>
				{#if message}<span class="sr-only">{label}: </span>{message}{/if}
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
					{#each entries as entry, rank (entry.id)}
						{@const active = selected?.id === entry.id}
						{@const nameOnly = category === 'artist' || category === 'genre'}
						{@const count = `${entry.plays} ${entry.plays === 1 ? 'play' : 'plays'}`}
						<li>
							<button
								type="button"
								aria-pressed={active}
								aria-label={`${label}, rank ${rank + 1}, ${entry.name}${entry.artists ? ', ' + entry.artists : ''}, ${count}`}
								onclick={() => (selectedId = selectedId === entry.id ? undefined : entry.id)}
								class={[
									'flex h-16 w-full cursor-pointer items-center gap-1.5 rounded-md text-left hover:bg-muted/50 focus-visible:ring-2 focus-visible:ring-ring motion-safe:transition-[opacity,padding] motion-safe:duration-250 motion-safe:ease-out sm:gap-2.5',
									partner && 'flex-row-reverse text-right',
									!active && (partner ? 'sm:pl-6 lg:pl-10' : 'sm:pr-6 lg:pr-10'),
									selected &&
										selected.id !== entry.id &&
										'opacity-40 hover:opacity-100 focus-visible:opacity-100'
								]}
							>
								<span class="hidden text-xs text-muted-foreground tabular-nums sm:block">
									{rank + 1}
								</span>
								{#if category !== 'genre'}
									<SpotifyItemPicture
										class="w-7 shrink-0 sm:w-11"
										src={entry.picture}
										alt={entry.name}
									/>
								{/if}
								<span class="min-w-0 flex-1">
									<span
										class={[
											'block text-xs font-semibold sm:text-sm',
											nameOnly && 'max-sm:hidden',
											active ? 'max-sm:line-clamp-2 max-sm:wrap-anywhere sm:truncate' : 'truncate',
											category === 'genre' && 'capitalize'
										]}
									>
										{entry.name}
									</span>
									{#if entry.artists}
										<span class="hidden truncate text-xs text-muted-foreground sm:block">
											{entry.artists}
										</span>
									{/if}
									<!-- Slide across the available width in either direction, accounting for the count's own width -->
									<span
										class={[
											'@container flex items-center gap-1 overflow-hidden text-[11px] sm:hidden',
											partner && 'flex-row-reverse',
											nameOnly && 'relative h-8'
										]}
									>
										{#if nameOnly}
											<span
												class={[
													'text-xs font-semibold motion-safe:transition-transform motion-safe:duration-250 motion-safe:ease-out',
													category === 'genre' && 'capitalize',
													active
														? 'line-clamp-2 flex-1 wrap-anywhere'
														: 'absolute inset-x-0 -translate-y-2 truncate'
												]}
											>
												{entry.name}
											</span>
										{:else}
											<span
												class={[
													'flex-1 truncate text-muted-foreground motion-safe:transition-opacity motion-safe:duration-100',
													active ? 'motion-safe:delay-100' : 'opacity-0'
												]}
											>
												{entry.artists}
											</span>
										{/if}
										<span
											class={[
												'flex shrink-0 tabular-nums motion-safe:transition-transform motion-safe:duration-250 motion-safe:ease-out',
												countColor,
												nameOnly &&
													!active &&
													(partner ? 'mr-auto translate-y-2' : 'ml-auto translate-y-2'),
												!active &&
													(partner
														? 'translate-x-[calc(100cqi-100%)]'
														: 'translate-x-[calc(100%-100cqi)]')
											]}
										>
											{entry.plays}<span
												class={[
													'overflow-hidden whitespace-pre motion-safe:transition-[max-width,opacity] motion-safe:duration-150',
													active ? 'max-w-0 opacity-0' : 'max-w-[3em]'
												]}
											>
												{entry.plays === 1 ? ' play' : ' plays'}
											</span>
										</span>
									</span>
								</span>
								<!-- Balance the extra space after the left column’s ellipsis against the right column’s first letter -->
								<span
									class={[
										'hidden font-semibold tabular-nums sm:block',
										partner && 'mr-1.5',
										countColor
									]}
								>
									{entry.plays}
								</span>
							</button>
						</li>
					{/each}
				</ol>
			{/if}
		</div>
	{/each}
</div>

<div role="status" class="sr-only">
	{#if selected}
		{selected.name}. You {selected.you}
		{selected.you === 1 ? 'play' : 'plays'}.
		{partnerName}
		{selected.partner}
		{selected.partner === 1 ? 'play' : 'plays'}.
		{#if selectedMatch}
			Rank {selectedMatch.from + 1} for you, rank {selectedMatch.to + 1} for {partnerName}.
		{:else if ready}
			Only in {listeners[0].entries.includes(selected) ? 'your' : `${partnerName}’s`} top five.
		{/if}
	{/if}
</div>
