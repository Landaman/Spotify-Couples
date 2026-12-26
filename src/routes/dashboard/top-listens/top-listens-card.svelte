<script lang="ts">
	import { ChevronDown } from '@lucide/svelte';
	import SpotifyItemPicture from '#lib/components/spotify-item-picture.svelte';
	import * as Card from '#lib/components/ui/card/index.js';
	import * as Select from '#lib/components/ui/select/index.js';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import { goto } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { page, type ReadonlyURL } from '$app/state';
	import { Select as SelectPrimitive } from 'bits-ui';
	import { untrack } from 'svelte';
	import { SvelteURLSearchParams } from 'svelte/reactivity';
	import {
		isTopListensCategory,
		parseTopListensCategory,
		TopListensCategories,
		TopListensListeners,
		type TopListensCategory
	} from '../shared';
	import { getTopAlbums, getTopArtists, getTopGenres, getTopSongs } from './rankings.remote';

	/** Selection and dashboard-wide filters for the card */
	interface Props {
		/** Current dashboard URL, including shallow category changes */
		dashboardUrl: ReadonlyURL;
		/** Number of days to include, or null for all time */
		rangeDays: number | null;
		/** Whether a dashboard-wide filter change is in flight */
		disabled: boolean;
		/** Name of the other listener */
		partnerName: string;
	}

	const { dashboardUrl, rangeDays, disabled, partnerName }: Props = $props();
	const category = $derived(parseTopListensCategory(dashboardUrl.searchParams.get('category')));
	const title = $derived(`Top ${TopListensCategories[category]}`);
	const rankings = {
		song: getTopSongs,
		artist: getTopArtists,
		album: getTopAlbums,
		genre: getTopGenres
	};

	/** A ranked item from any of the four category queries */
	type Entry = NonNullable<ReturnType<(typeof rankings)[TopListensCategory]>['current']>[number];

	const queries = $derived(
		TopListensListeners.map((listener) => ({
			listener,
			query: rankings[category]({ listener, rangeDays })
		}))
	);
	const listeners = $derived(
		queries.map(({ listener, query }) => ({
			listener,
			label: listener === 'you' ? 'You' : partnerName,
			pending: query.loading || (!query.ready && !query.error),
			error: query.error,
			entries: query.error ? [] : (query.current ?? [])
		}))
	);

	/** Reserve five rows while loading, then align each pair by rank */
	const rowCount = $derived(
		Math.max(...listeners.map(({ pending, entries }) => (pending ? 5 : entries.length)))
	);

	/**
	 * Change this card's category while preserving the dashboard filters
	 * @param selection - Category selected from the heading dropdown
	 * @returns Completion of the shallow navigation
	 */
	async function selectCategory(selection: string): Promise<void> {
		if (disabled || !isTopListensCategory(selection)) return;
		const search = new SvelteURLSearchParams(dashboardUrl.search);
		if (selection === 'song') search.delete('category');
		else search.set('category', selection);
		await goto(resolve(`/dashboard?${search}`), { shallow: true, state: page.state });
	}

	let previousCategory: TopListensCategory | undefined;
	$effect(() => {
		const changed = previousCategory !== undefined && previousCategory !== category;
		previousCategory = category;
		if (!changed) return;

		// Refresh a previously viewed category without repeating a request already in flight
		untrack(() => {
			for (const { query: result } of queries) {
				if (!result.loading && (result.ready || result.error)) {
					// The comparison displays failures through the query’s error state
					void result.refresh().catch(() => undefined);
				}
			}
		});
	});
</script>

{#snippet rankedEntry(entry: Entry)}
	<div class="flex items-center gap-3">
		{#if 'track' in entry}
			<SpotifyItemPicture
				class="w-12 shrink-0 md:w-16"
				src={entry.track.album.picture_url}
				alt={entry.track.album.name}
			/>
		{:else if 'picture_url' in entry}
			<SpotifyItemPicture class="w-12 shrink-0 md:w-16" src={entry.picture_url} alt={entry.name} />
		{/if}
		<div class="min-w-0 flex-1">
			<p class={['font-medium wrap-anywhere', category === 'genre' && 'capitalize']}>
				{'track' in entry ? entry.track.name : entry.name}
			</p>
			{#if 'track' in entry}
				<p class="truncate text-xs text-muted-foreground md:text-sm">
					{entry.track.artists.map((artist) => artist.name).join(', ')}
				</p>
				<p class="truncate text-xs text-muted-foreground">{entry.track.album.name}</p>
			{/if}

			<div class="mt-1 flex items-center gap-2 text-xs text-muted-foreground tabular-nums">
				<span class="shrink-0">
					You <strong class="text-foreground">{entry.user_plays}</strong>
				</span>
				<span aria-hidden="true">·</span>
				<span class="flex min-w-0 gap-1">
					<span class="truncate">{partnerName}</span><strong class="text-foreground">
						{entry.partner_plays}
					</strong>
				</span>
			</div>
		</div>
	</div>
{/snippet}

<Card.Root class="w-full bg-background">
	<Card.Header>
		<h2 class="text-xl font-semibold tracking-tight">
			<Select.Root type="single" value={category} onValueChange={selectCategory} {disabled}>
				<SelectPrimitive.Trigger
					aria-label={title}
					class="inline-flex cursor-pointer items-center gap-1.5 rounded-sm focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 focus-visible:outline-none"
				>
					{title}
					<ChevronDown class="size-4 text-muted-foreground" aria-hidden="true" />
				</SelectPrimitive.Trigger>
				<Select.Content align="start">
					{#each Object.entries(TopListensCategories) as [value, label] (value)}
						<Select.Item {value} {label} />
					{/each}
				</Select.Content>
			</Select.Root>
		</h2>
	</Card.Header>
	<Card.Content>
		<p class="text-sm text-muted-foreground">Each list is ranked by that person’s play count.</p>
		<ol aria-label={title} class="divide-y">
			{#each Array(rowCount || 1) as _, index (index)}
				<li
					class="grid grid-cols-[1.5rem_minmax(0,1fr)] items-start gap-x-2 gap-y-4 py-4 first:pt-0 last:pb-0 md:grid-cols-[2rem_repeat(2,minmax(0,1fr))] md:gap-x-6"
				>
					<span class="self-start text-sm font-medium text-muted-foreground tabular-nums md:mt-1">
						{#if rowCount}#{index + 1}{/if}
					</span>
					{#each listeners as { listener, label, error, pending, entries } (listener)}
						{@const entry = entries[index]}
						<div
							class={[
								'flex min-w-0 flex-col gap-1.5 max-md:col-start-2',
								!pending && !entry && index > 0 && 'invisible max-md:hidden'
							]}
						>
							<span
								class={[
									'flex min-w-0 items-center gap-2 text-xs font-medium text-muted-foreground',
									index > 0 && 'md:sr-only'
								]}
							>
								<span
									class={[
										'size-2 shrink-0 rounded-full',
										listener === 'you' ? 'bg-teal-600' : 'bg-indigo-500'
									]}
								></span>
								<span class="truncate" title={label}>{label}</span>
							</span>
							{#if pending}
								<div class="flex items-center gap-3">
									{#if category !== 'genre'}<Skeleton class="size-12 shrink-0 md:size-16" />{/if}
									<div class="flex flex-1 flex-col gap-2">
										<Skeleton class="h-5 w-2/3" />
										{#if category === 'song'}<Skeleton class="h-8 w-1/2" />{/if}
										<Skeleton class="h-3 w-24 max-w-full" />
									</div>
								</div>
							{:else if entry}
								{@render rankedEntry(entry)}
							{:else if index === 0}
								<span role="status" class="text-sm text-muted-foreground">
									<span class="sr-only">{label}: </span>
									{#if error}Couldn’t load {title.toLowerCase()}.
									{:else if category === 'genre'}No genre data in this range.
									{:else}No plays in this range.{/if}
								</span>
							{/if}
						</div>
					{/each}
				</li>
			{/each}
		</ol>
	</Card.Content>
</Card.Root>
