<script lang="ts">
	import '../app.css';
	import { syncPostHogUser } from '#lib/analytics/analytics.js';
	import Footer from '#lib/components/footer.svelte';
	import MenuBar from '#lib/components/menu-bar/menu-bar.svelte';
	import SpotifyDataLoaderAwaiter from '#lib/components/spotify-data-loader-awaiter.svelte';
	import { Button, buttonVariants } from '#lib/components/ui/button/index.js';
	import * as Dialog from '#lib/components/ui/dialog/index.js';
	import { Toaster } from '#lib/components/ui/sonner/index.js';
	import { formatTimeZoneLabel, parseTimeZone } from '#lib/time-zone.js';
	import { invalidate, refreshAll } from '$app/navigation';
	import { resolve } from '$app/paths';
	import { page } from '$app/state';
	import { ModeWatcher } from 'mode-watcher';
	import { onMount, untrack } from 'svelte';
	import type { LayoutData } from './$types';
	import { observeListenerTimeZone } from './listener-time-zone.remote';
	import { SupabaseAuthDependency } from './shared';

	const {
		children,
		data
	}: {
		children?: import('svelte').Snippet;
		data: LayoutData;
	} = $props();

	const { session, supabase } = $derived(data);

	$effect(() => syncPostHogUser(session?.user));

	const timeZoneSettingsUrl = resolve('/settings#time-zone');
	let suggestion = $state<string>();
	const listenerId = $derived(session?.user.id);

	$effect(() => {
		suggestion = undefined;
		if (!listenerId) return;
		let active = true;

		const browserTimeZone = parseTimeZone(Intl.DateTimeFormat().resolvedOptions().timeZone);
		void untrack(() => observeListenerTimeZone(browserTimeZone))
			.then(async (result) => {
				if (!active) return;
				suggestion = result?.suggestion;
				// Refresh the active chart query and the Settings loader
				if (result?.initialized) await refreshAll();
			})
			.catch((error: unknown) => console.error('Could not check listening time zone', error));
		return () => {
			active = false;
		};
	});

	onMount(() => {
		const { data: authChangeData } = supabase.auth.onAuthStateChange((_, newSession) => {
			syncPostHogUser(newSession?.user);

			if (newSession?.expires_at !== session?.expires_at) {
				// What does this actually do? This reruns the layout loader (obviously),
				// which means that anyone who uses the session on the client will see the new one. This
				// is most important for stuff like changing a user's nickname (user still has a session, but it's different)
				// this doesn't necessarily handle redirects on logout or anything like that (that should be handled by the logic that does the logout)
				invalidate(SupabaseAuthDependency);
			}
		});
		return () => authChangeData.subscription.unsubscribe();
	});
</script>

<ModeWatcher themeColors={{ light: '#FFFFFF', dark: '#020817' }} />
<Toaster />

<Dialog.Root
	open={!!suggestion}
	onOpenChange={(open) => {
		if (!open) suggestion = undefined;
	}}
>
	<Dialog.Content>
		<Dialog.Header>
			<Dialog.Title>Update your listening time zone?</Dialog.Title>
			<Dialog.Description>
				For at least a month, your visits have been in {suggestion &&
					formatTimeZoneLabel(suggestion)}. If you’ve moved, update your time zone in
				<a
					href={timeZoneSettingsUrl}
					class="font-semibold underline"
					onclick={() => (suggestion = undefined)}
				>
					Settings
				</a> so your listening charts reflect your local time.
			</Dialog.Description>
		</Dialog.Header>
		<Dialog.Footer>
			<Dialog.Close class={buttonVariants({ variant: 'outline' })}>
				Keep current time zone
			</Dialog.Close>
			<Button href={timeZoneSettingsUrl} onclick={() => (suggestion = undefined)}>
				Open Settings
			</Button>
		</Dialog.Footer>
	</Dialog.Content>
</Dialog.Root>
<SpotifyDataLoaderAwaiter />

<svelte:head>
	<title
		>{page.data.pageInformation?.pageTitle
			? `${page.data.pageInformation.pageTitle} | `
			: ''}Spotify Couples</title
	>
	<meta
		name="description"
		content="Visualize you and your partners shared love of music. Track favorite songs, shared listens, shared listening time, listen together, and more. NOT AFFILIATED WITH SPOTIFY"
	/>
</svelte:head>

<MenuBar class="fixed top-0 z-50 p-[inherit]" />
<div class="flex size-full flex-col gap-3">
	<div class="flex min-h-screen flex-col gap-3">
		<MenuBar class="invisible" />

		<div class="flex flex-auto">
			{@render children?.()}
		</div>
	</div>

	<Footer />
</div>
