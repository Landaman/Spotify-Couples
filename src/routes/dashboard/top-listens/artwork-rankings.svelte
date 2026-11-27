<script lang="ts">
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import * as Table from '#lib/components/ui/table/index.js';
	import type { getTopAlbums, getTopArtists } from './rankings.remote';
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

	/** The artist and album rankings share the artwork/name layout */
	interface Props {
		/** Category-specific artist or album query */
		query: ReturnType<typeof getTopAlbums> | ReturnType<typeof getTopArtists>;
		/** Label for the name column */
		name: 'Artist' | 'Album';
		/** Listener whose counts are ranked */
		listener: TopListensListener;
		/** Name of the other listener for Combined breakdowns */
		partnerName: string;
	}
	const { query, name, listener, partnerName }: Props = $props();
</script>

<Table.Root class="table-fixed">
	<Table.Header>
		<Table.Row>
			{@render rankHeading()}
			{@render artworkHeading()}
			<Table.Head scope="col" class="px-1.5 md:px-2">{name}</Table.Head>
			{@render playsHeading()}
		</Table.Row>
	</Table.Header>
	<Table.Body class="text-xs text-muted-foreground md:text-sm">
		{#if query.loading || (!query.ready && !query.error)}
			{#snippet entryCells()}
				{@render artworkPlaceholder()}
				<Table.Cell class="px-1.5 md:px-2">
					<Skeleton class="h-5 w-32 max-w-full" />
				</Table.Cell>
			{/snippet}
			{@render placeholderRows(entryCells)}
		{:else if query.error}
			{@render statusRow(
				4,
				`An unexpected error occurred loading your top ${name.toLowerCase()}s. Please try again later.`
			)}
		{:else}
			{#each query.current ?? [] as listen, index (listen.id)}
				<Table.Row>
					{@render rankCell(index + 1)}
					<ListenArtworkCell src={listen.picture_url} name={listen.name} />
					<Table.Cell class="px-1.5 md:px-2">
						<h4 class="truncate text-base text-primary md:text-lg">{listen.name}</h4>
					</Table.Cell>
					<PlayCountCell {listen} name={listen.name} {listener} {partnerName} />
				</Table.Row>
			{:else}
				{@render statusRow(4, 'No plays for this listener in the selected date range.')}
			{/each}
		{/if}
	</Table.Body>
</Table.Root>
