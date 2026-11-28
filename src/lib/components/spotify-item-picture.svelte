<script lang="ts">
	import placeholderUrl from '#lib/assets/spotify-artwork-placeholder.svg?inline';
	import { onMount } from 'svelte';

	let imageRotateX = $state(0);
	let imageRotateY = $state(0);

	// We want to transition on initial enter and exit
	let transitionTransform = $state(true);
	let transitionTransformTimeoutId = $state<number | undefined>();

	/** Spotify artwork and its accessible label */
	interface Props {
		/** URL of the artwork, when available */
		src?: string | null;
		/** Description of the artwork */
		alt: string;
		/** Optional sizing and layout classes */
		class?: string;
	}

	const { src, alt, class: className }: Props = $props();
	let failedSrc = $state<string>();
	const imageSrc = $derived(src && src !== failedSrc ? src : placeholderUrl);
	const isPlaceholder = $derived(imageSrc === placeholderUrl);

	// Allow a new artwork URL to load even if the previous one failed
	$effect.pre(() => {
		if (failedSrc !== src) failedSrc = undefined;
	});

	onMount(() => {
		// Cleanup on exit
		return () => {
			if (transitionTransformTimeoutId) {
				clearTimeout(transitionTransformTimeoutId);
			}
		};
	});
</script>

<div
	class={[className, 'transition-all hover:scale-105']}
	role="img"
	aria-label={isPlaceholder ? undefined : alt}
	aria-hidden={isPlaceholder ? true : undefined}
	onmousemove={(event) => {
		const bounds = event.currentTarget.getBoundingClientRect();

		imageRotateX = -(event.clientY - bounds.top - bounds.height / 2) / 100;
		imageRotateY = (event.clientX - bounds.left - bounds.width / 2) / 100;

		// If we don't have a timeout and we need one, set it
		if (transitionTransformTimeoutId === undefined && transitionTransform) {
			transitionTransformTimeoutId = window.setTimeout(() => {
				transitionTransform = false;
				transitionTransformTimeoutId = undefined;
			}, 150);
		}
	}}
	onmouseleave={() => {
		// If we have a timeout on exit, clear it
		if (transitionTransformTimeoutId) {
			window.clearTimeout(transitionTransformTimeoutId);
			transitionTransformTimeoutId = undefined;
		}

		transitionTransform = true;
		imageRotateX = 0;
		imageRotateY = 0;
	}}
>
	<img
		src={imageSrc}
		alt={isPlaceholder ? '' : alt}
		onerror={() => {
			if (src && !isPlaceholder) failedSrc = src;
		}}
		class={[
			'aspect-square w-full rounded-sm shadow-xl md:rounded-md',
			isPlaceholder ? 'bg-muted object-scale-down' : 'object-cover',
			transitionTransform && 'transition-transform duration-150 ease-linear'
		]}
		style="transform: perspective(10px) rotateX({imageRotateX}deg) rotateY({imageRotateY}deg);"
	/>
</div>
