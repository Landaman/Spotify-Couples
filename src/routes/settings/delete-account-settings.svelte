<script lang="ts">
	import { Trash2, TriangleAlert } from '@lucide/svelte';
	import * as AlertDialog from '#lib/components/ui/alert-dialog/index.js';
	import { Button } from '#lib/components/ui/button/index.js';
	import { Input } from '#lib/components/ui/input/index.js';
	import { enhance } from '$app/forms';
	import { DeleteAccountConfirmation } from './delete-account';

	let { accountId, message }: { accountId: string; message?: string } = $props();
	let confirmOpen = $state(false);
	let confirmation = $state('');
	let pending = $state(false);
	let showError = $state(false);
</script>

<section
	id="delete-account"
	aria-labelledby="delete-account-heading"
	class="mt-10 scroll-mt-24 rounded-xl border border-destructive/40 bg-destructive/5 p-5 sm:p-6"
>
	<h2
		id="delete-account-heading"
		class="flex items-center gap-2 text-lg font-semibold text-destructive"
	>
		<TriangleAlert class="size-5" aria-hidden="true" />
		Danger Zone
	</h2>
	<p class="mt-2 mb-4 text-sm text-muted-foreground">
		Permanently delete your Spotify Couples account and listening history.
	</p>

	<AlertDialog.Root
		bind:open={confirmOpen}
		onOpenChange={(open) => {
			if (!open) {
				confirmation = '';
				showError = false;
			}
		}}
	>
		<AlertDialog.Trigger>
			{#snippet child({ props })}
				<Button {...props} variant="destructive"><Trash2 />Delete Account</Button>
			{/snippet}
		</AlertDialog.Trigger>
		<AlertDialog.Content escapeKeydownBehavior={pending ? 'ignore' : 'close'}>
			<AlertDialog.Header>
				<AlertDialog.Title>Delete Your Account?</AlertDialog.Title>
				<AlertDialog.Description>
					This permanently deletes your Spotify Couples account and imported listening history. It
					also ends your pairing. This action cannot be undone.
				</AlertDialog.Description>
			</AlertDialog.Header>
			<form
				method="post"
				action="?/deleteAccount"
				class="grid gap-4"
				use:enhance={() => {
					pending = true;
					showError = false;
					return async ({ result, update }) => {
						if (result.type === 'redirect') {
							window.location.replace(result.location);
							return;
						}
						try {
							await update({ reset: false, invalidateAll: false });
							showError = result.type === 'failure';
						} finally {
							pending = false;
						}
					};
				}}
			>
				<input type="hidden" name="accountId" value={accountId} />
				<div class="grid gap-2">
					<label for="delete-account-confirmation" class="text-sm">
						Type <strong>“{DeleteAccountConfirmation}”</strong> to confirm.
					</label>
					<Input
						id="delete-account-confirmation"
						name="confirmation"
						placeholder={DeleteAccountConfirmation}
						bind:value={confirmation}
						autocomplete="off"
						autocapitalize="none"
						spellcheck={false}
						readonly={pending}
						required
					/>
				</div>
				{#if showError}
					<p role="alert" class="text-sm text-destructive">
						{message ?? 'Unable to delete your account. Please try again.'}
					</p>
				{/if}
				<AlertDialog.Footer>
					<AlertDialog.Cancel disabled={pending}>Cancel</AlertDialog.Cancel>
					<Button
						type="submit"
						variant="destructive"
						disabled={pending || confirmation !== DeleteAccountConfirmation}
					>
						{pending ? 'Deleting Account…' : 'Permanently Delete Account'}
					</Button>
				</AlertDialog.Footer>
			</form>
		</AlertDialog.Content>
	</AlertDialog.Root>
</section>
