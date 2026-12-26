<script lang="ts">
	import SpotifyItemPicture from '#lib/components/spotify-item-picture.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import * as Card from '#lib/components/ui/card/index.js';
	import { Separator } from '#lib/components/ui/separator/index.js';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import { onMount } from 'svelte';
	import { ListenerColors } from '../shared';
	import { getTimeline } from './timeline.remote';

	/** Dashboard selection and labels for the timeline */
	interface Props {
		/** Number of days to include, or null for all time */
		rangeDays: number | null;
		/** Display name of the paired listener */
		partnerName: string;
		/** Label of the current dashboard range */
		rangeLabel: string;
	}
	const { rangeDays, partnerName, rangeLabel }: Props = $props();
	type TimelinePage = Awaited<ReturnType<typeof getTimeline>>;
	let events = $state.raw<TimelinePage['events']>([]);
	let before = $state<TimelinePage['next']>(null);
	let loading = $state(true);
	let failed = $state(false);

	// Events load on the client, so calendar boundaries follow the viewer's browser
	const dates = new Intl.DateTimeFormat('en-US', {
		weekday: 'long',
		month: 'short',
		day: 'numeric',
		year: 'numeric'
	});
	const times = new Intl.DateTimeFormat('en-US', { hour: 'numeric', minute: '2-digit' });
	const rows = $derived(
		events.map((event) => {
			const date = new Date(event.occurred_at);
			return { ...event, day: dates.format(date), time: times.format(date) };
		})
	);

	/**
	 * Append the next page, retaining the previous cursor if the request fails
	 * @returns Completion of the request
	 */
	async function loadMore(): Promise<void> {
		loading = true;
		failed = false;
		try {
			const request = getTimeline({ rangeDays, before });
			// SvelteKit can retain a failed query for this cursor until explicitly refreshed
			if (request.error) await request.refresh();
			const page = await request;
			events = [...events, ...page.events];
			before = page.next;
		} catch {
			failed = true;
		} finally {
			loading = false;
		}
	}
	onMount(() => {
		void loadMore();
	});
</script>

<Card.Root class="min-w-0 bg-background">
	<Card.Header class="flex items-center justify-between">
		<Card.Title><h2 class="text-xl font-semibold tracking-tight">Timeline</h2></Card.Title>
		<span class="text-xs text-muted-foreground">{rangeLabel}</span>
	</Card.Header>
	<Card.Content aria-busy={loading}>
		{#if !rows.length && loading}
			<Skeleton class="h-48 w-full" />
		{:else if !rows.length && !failed}
			<p class="text-center text-sm text-muted-foreground">
				No shared plays or first listens in this range.
			</p>
		{:else}
			{#each rows as row, i (row.play_id)}
				{#if row.day !== rows[i - 1]?.day}
					<div class={['flex items-center gap-3', i > 0 && 'mt-4']}>
						<h3 class="shrink-0 text-xs font-semibold">{row.day}</h3>
						<Separator class="flex-1" />
					</div>
				{/if}
				<div class="flex items-center gap-2 py-2 sm:gap-3">
					<div aria-hidden="true" class="relative flex w-4 shrink-0 justify-center self-stretch">
						{#if row.day === rows[i + 1]?.day}
							<span class="absolute top-1/2 h-[calc(100%+1rem)] border-l"></span>
						{/if}
						<span
							class={[
								'relative self-center rounded-full ring-4 ring-background',
								row.participants === 'both'
									? 'size-3 bg-linear-to-r from-teal-600 from-50% to-indigo-500 to-50%'
									: ['size-2.5', ListenerColors[row.participants].dot]
							]}
						></span>
					</div>
					<SpotifyItemPicture src={row.picture_url} alt={row.song_name} class="size-10 shrink-0" />
					<div class="min-w-0 flex-1">
						<p
							class="truncate text-sm font-semibold"
							title={[row.song_name, ...row.artist_names].join(' · ')}
						>
							{row.song_name}{#if row.artist_names.length}
								<span class="ms-1 text-xs font-normal">· {row.artist_names.join(', ')}</span>{/if}
						</p>
						<p class="text-xs wrap-anywhere text-muted-foreground">
							{row.participants === 'both'
								? `You and ${partnerName} listened together`
								: `${row.participants === 'you' ? 'You' : partnerName} heard it for the first time`}
						</p>
					</div>
					<time
						datetime={row.occurred_at}
						class="shrink-0 text-xs text-muted-foreground tabular-nums"
					>
						{row.time}
					</time>
				</div>
			{/each}
		{/if}
	</Card.Content>
	{#if before || failed}
		<Card.Footer class="flex-col gap-2">
			{#if failed}<p role="alert" class="text-sm text-muted-foreground">
					Couldn’t load timeline events.
				</p>{/if}
			<Button variant="outline" disabled={loading} onclick={loadMore}>
				{loading ? 'Loading…' : failed ? 'Try Again' : 'Load More'}
			</Button>
		</Card.Footer>
	{/if}
</Card.Root>
