<script lang="ts" module>
	/** One listener's view of a ranked song, artist, album or genre */
	export interface RankingEntry {
		/** Display name */
		name: string;
		/** Artwork URL, or null without artwork */
		picture: string | null;
		/** Comma-separated credited artists, or an empty string */
		artists: string;
		/** Place in this listener's top five, starting at 1 */
		position: number;
		/** This listener's plays */
		plays: number;
	}
</script>

<script lang="ts">
	import SpotifyItemPicture from '#lib/components/spotify-item-picture.svelte';
	import { ListenerColors, type Listener, type TopListensCategory } from '../shared';

	/** One selectable entry in a listener's ranking */
	interface Props {
		/** Ranked item to show */
		entry: RankingEntry;
		/** Category used for layout and artwork */
		category: TopListensCategory;
		/** Owner of the ranking; the partner's row is mirrored */
		listener: Listener;
		/** Listener's display name */
		label: string;
		/** Whether this item is selected */
		active: boolean;
		/** Whether another item is selected */
		dimmed: boolean;
		/** Toggles the selection */
		onclick: () => void;
	}

	const { entry, category, listener, label, active, dimmed, onclick }: Props = $props();
	const partner = $derived(listener === 'partner');
	/** Artists and genres have no second line, so their name moves beside the count */
	const nameOnly = $derived(category === 'artist' || category === 'genre');
	const count = $derived(`${entry.plays} ${entry.plays === 1 ? 'play' : 'plays'}`);
	/** Shared timing for the count's slide between its idle and selected positions */
	const slide = 'motion-safe:transition-transform motion-safe:duration-250 motion-safe:ease-out';
</script>

<button
	type="button"
	aria-pressed={active}
	aria-label={`${label}, rank ${entry.position}, ${entry.name}${entry.artists ? ', ' + entry.artists : ''}, ${count}`}
	{onclick}
	class={[
		'flex h-16 w-full cursor-pointer items-center gap-1.5 rounded-md text-left hover:bg-muted/50 focus-visible:ring-2 focus-visible:ring-ring motion-safe:transition-[opacity,padding] motion-safe:duration-250 motion-safe:ease-out sm:gap-2.5',
		partner && 'flex-row-reverse text-right',
		!active && (partner ? 'sm:pl-6 lg:pl-10' : 'sm:pr-6 lg:pr-10'),
		dimmed && 'opacity-40 hover:opacity-100 focus-visible:opacity-100'
	]}
>
	<span class="hidden text-xs text-muted-foreground tabular-nums sm:block">
		{entry.position}
	</span>
	{#if category !== 'genre'}
		<SpotifyItemPicture class="w-7 shrink-0 sm:w-11" src={entry.picture} alt={entry.name} />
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
				<!-- Fade in after the count passes, but clear immediately so the returning count never overlaps -->
				<span
					class={[
						'flex-1 truncate text-muted-foreground',
						active
							? 'motion-safe:transition-opacity motion-safe:delay-150 motion-safe:duration-100'
							: 'opacity-0'
					]}
				>
					{entry.artists}
				</span>
			{/if}
			<!--
				Animate only translate and opacity so the number and label stay together when the page is busy.
				The hidden number reserves the selected width, letting the label sit outside the layout.
			-->
			<span
				class={[
					'relative shrink-0 tabular-nums',
					ListenerColors[listener].count,
					nameOnly && !active && (partner ? 'mr-auto' : 'ml-auto'),
					!partner && slide,
					!partner && !active && 'translate-x-[calc(100%-100cqi)]',
					!partner && nameOnly && !active && 'translate-y-2'
				]}
			>
				<span class="invisible">{entry.plays}</span>
				<span
					class={[
						'absolute top-0 left-0 whitespace-pre',
						partner && slide,
						partner && !active && 'translate-x-[calc(100cqi-100%)]',
						partner && nameOnly && !active && 'translate-y-2'
					]}
				>
					{entry.plays}<span
						class={[
							'motion-safe:transition-opacity motion-safe:duration-250 motion-safe:ease-out',
							active && 'opacity-0'
						]}
					>
						{entry.plays === 1 ? ' play' : ' plays'}
					</span>
				</span>
			</span>
		</span>
	</span>
	<!-- Balance the extra space after the left column’s ellipsis against the right column’s first letter -->
	<span
		class={[
			'hidden font-semibold tabular-nums sm:block',
			partner && 'mr-1.5',
			ListenerColors[listener].count
		]}
	>
		{entry.plays}
	</span>
</button>
