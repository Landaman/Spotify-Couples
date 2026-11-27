<script module lang="ts">
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import * as Table from '#lib/components/ui/table/index.js';
	import type { Snippet } from 'svelte';

	/** Width shared by covers, fallback icons, and artwork placeholders */
	export const artworkWidth = 'w-14 md:w-20';
	/** Padding for artwork cells in both loaded and pending rows */
	export const artworkCellClass = 'w-px pr-0 pl-1.5 md:pl-2';
	/** Padding for the play count and its placeholder */
	export const playCountCellClass = 'px-1.5 md:px-2';

	export {
		rankHeading,
		artworkHeading,
		playsHeading,
		rankCell,
		artworkPlaceholder,
		placeholderRows,
		statusRow
	};
</script>

{#snippet rankHeading()}
	<Table.Head scope="col" class="w-8 px-1.5 md:px-2">#</Table.Head>
{/snippet}

{#snippet artworkHeading()}
	<Table.Head scope="col" class="w-17 px-1.5 md:w-24 md:px-2">
		<span class="sr-only">Artwork</span>
	</Table.Head>
{/snippet}

{#snippet playsHeading()}
	<Table.Head scope="col" class="w-14 px-1.5 md:px-2">Plays</Table.Head>
{/snippet}

{#snippet rankCell(rank: number)}
	<Table.Cell class="w-px px-1.5 md:px-2">{rank}</Table.Cell>
{/snippet}

{#snippet artworkPlaceholder()}
	<Table.Cell class={artworkCellClass}>
		<Skeleton class={['aspect-square', artworkWidth]} />
	</Table.Cell>
{/snippet}

{#snippet placeholderRows(entryCells: Snippet)}
	{#each Array(5) as _, index (index)}
		<Table.Row>
			{@render rankCell(index + 1)}
			{@render entryCells()}
			<Table.Cell class={playCountCellClass}>
				<Skeleton class="h-4 w-8" />
			</Table.Cell>
		</Table.Row>
	{/each}
{/snippet}

{#snippet statusRow(columns: number, message: string)}
	<Table.Row>
		<Table.Cell colspan={columns} role="status" class="whitespace-normal">
			{message}
		</Table.Cell>
	</Table.Row>
{/snippet}
