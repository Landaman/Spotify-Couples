<script lang="ts">
	import SpotifyItemPicture from '#lib/components/spotify-item-picture.svelte';
	import * as Table from '#lib/components/ui/table/index.js';
	import { artworkCellClass, artworkWidth } from './columns.svelte';

	/** Artwork and accessible label for a ranking entry */
	interface Props {
		/** Cover or artist image URL, if available */
		src?: string | null;
		/** Name of the depicted artist or album */
		name: string;
	}

	const { src, name }: Props = $props();
</script>

<Table.Cell class={artworkCellClass}>
	<SpotifyItemPicture class={artworkWidth} {src} alt={name} />
</Table.Cell>
