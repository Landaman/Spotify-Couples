<script lang="ts">
	import { Heart, TriangleAlert } from '@lucide/svelte';
	import PageLayout from '#lib/components/page-layout.svelte';
	import { Button } from '#lib/components/ui/button/index.js';
	import type { PageProps } from './$types';
	import DeleteAccountSettings from './delete-account-settings.svelte';
	import PartnerSettings from './partner-settings.svelte';

	let { data, form }: PageProps = $props();
</script>

<PageLayout title="Settings" description="A little housekeeping for your shared listening">
	{#snippet navigation(onNavigate?: () => void)}
		<Button
			href="#partner"
			variant="secondary"
			class="w-full justify-start gap-3"
			aria-current="location"
			onclick={onNavigate}
		>
			<Heart />Partner
		</Button>
		<Button
			href="#delete-account"
			variant="ghost"
			class="w-full justify-start gap-3"
			onclick={onNavigate}
		>
			<TriangleAlert />Danger Zone
		</Button>
	{/snippet}

	<PartnerSettings partner={data.partner} message={form?.message} id="partner" />
	<DeleteAccountSettings accountId={data.accountId} message={form?.deleteAccountError} />
</PageLayout>
