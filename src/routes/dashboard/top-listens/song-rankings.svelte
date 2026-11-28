<script lang="ts">
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import * as Table from '#lib/components/ui/table/index.js';
	import type { getTopSongs } from './rankings.remote';
	import type { TopListensListener } from '../shared';
	import ListenArtworkCell from './listen-artwork-cell.svelte';
	import PlayCountCell from './play-count-cell.svelte';
	import {
		artworkHeading,
		artworkPlaceholder,
		placeholderRows,
		playsHeading,
		rankCell,
		rankHeading,
		statusRow
	} from './columns.svelte';

	/** Song ranking data and listener context */
	interface Props {
		/** Query returning ranked tracks with album and artist metadata */
		query: ReturnType<typeof getTopSongs>;
		/** Listener whose counts are ranked */
		listener: TopListensListener;
		/** Name of the other listener for Combined breakdowns */
		partnerName: string;
	}
	const { query, listener, partnerName }: Props = $props();
</script>

<Table.Root class="table-fixed">
	<Table.Header>
		<Table.Row>
			{@render rankHeading()}
			{@render artworkHeading()}
			<Table.Head scope="col" class="px-1.5 md:px-2">Song</Table.Head>
			<Table.Head scope="col" class="w-[20%] px-1.5 md:w-[30%] md:px-2">Album</Table.Head>
			{@render playsHeading()}
		</Table.Row>
	</Table.Header>
	<Table.Body class="text-xs text-muted-foreground md:text-sm">
		{#if query.loading || (!query.ready && !query.error)}
			{#snippet entryCells()}
				{@render artworkPlaceholder()}
				<Table.Cell class="px-1.5 md:px-2">
					<Skeleton class="h-5 w-32 max-w-full" />
					<Skeleton class="mt-2 h-3 w-20 max-w-full" />
				</Table.Cell>
				<Table.Cell class="truncate px-1.5 md:px-2">
					<Skeleton class="h-4 w-24 max-w-full" />
				</Table.Cell>
			{/snippet}
			{@render placeholderRows(entryCells)}
		{:else if query.error}
			{@render statusRow(
				5,
				'An unexpected error occurred loading your top songs. Please try again later.'
			)}
		{:else}
			{#each query.current ?? [] as listen, index (listen.track.id)}
				{@const { track } = listen}
				{@const name = track.name}
				<Table.Row>
					{@render rankCell(index + 1)}
					<ListenArtworkCell src={track.album.picture_url} name={track.album.name} />
					<Table.Cell class="px-1.5 md:px-2">
						<h4 class="truncate text-base text-primary md:text-lg">{name}</h4>
						<h5 class="truncate">{track.artists.map((artist) => artist.name).join(', ')}</h5>
					</Table.Cell>
					<Table.Cell class="truncate px-1.5 md:px-2">{track.album.name}</Table.Cell>
					<PlayCountCell {listen} {name} {listener} {partnerName} />
				</Table.Row>
			{:else}
				{@render statusRow(5, 'No plays for this listener in the selected date range.')}
			{/each}
		{/if}
	</Table.Body>
</Table.Root>
