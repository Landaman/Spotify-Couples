<script lang="ts">
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import * as Table from '#lib/components/ui/table/index.js';
	import type { TopListensListener } from '../shared';
	import {
		placeholderRows,
		playsHeading,
		rankCell,
		rankHeading,
		statusRow
	} from './columns.svelte';
	import PlayCountCell from './play-count-cell.svelte';
	import type { getTopGenres } from './rankings.remote';

	/** Genre ranking data and listener context */
	interface Props {
		/** Query returning genre names and counts */
		query: ReturnType<typeof getTopGenres>;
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
			<Table.Head scope="col" class="px-1.5 md:px-2">Genre</Table.Head>
			{@render playsHeading()}
		</Table.Row>
	</Table.Header>
	<Table.Body class="text-xs text-muted-foreground md:text-sm">
		{#if query.loading || (!query.ready && !query.error)}
			{#snippet entryCells()}
				<Table.Cell class="px-1.5 md:px-2">
					<Skeleton class="h-5 w-32 max-w-full" />
				</Table.Cell>
			{/snippet}
			{@render placeholderRows(entryCells)}
		{:else if query.error}
			{@render statusRow(
				3,
				'An unexpected error occurred loading your top genres. Please try again later.'
			)}
		{:else}
			{#each query.current ?? [] as listen, index (listen.name)}
				<Table.Row>
					{@render rankCell(index + 1)}
					<Table.Cell class="px-1.5 md:px-2">
						<h4 class="truncate text-base text-primary capitalize md:text-lg">{listen.name}</h4>
					</Table.Cell>
					<PlayCountCell {listen} name={listen.name} {listener} {partnerName} />
				</Table.Row>
			{:else}
				{@render statusRow(3, 'No genre data for this listener in the selected date range.')}
			{/each}
		{/if}
	</Table.Body>
</Table.Root>
