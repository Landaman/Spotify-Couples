<script lang="ts">
	import { ChevronDown } from '@lucide/svelte';
	import * as Card from '#lib/components/ui/card/index.js';
	import * as Select from '#lib/components/ui/select/index.js';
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
	import RankingComparison from './ranking-comparison.svelte';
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

	const queries = $derived(
		TopListensListeners.map((listener) => ({
			listener,
			query: rankings[category]({ listener, rangeDays })
		}))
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

<Card.Root class="w-full bg-background">
	<Card.Header class="max-sm:px-4">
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
	<Card.Content class="max-sm:px-4">
		{#key `${category}-${rangeDays}`}
			<RankingComparison {queries} {category} {partnerName} />
		{/key}
	</Card.Content>
</Card.Root>
