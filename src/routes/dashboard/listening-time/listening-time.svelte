<script lang="ts">
	import * as Card from '#lib/components/ui/card/index.js';
	import * as Chart from '#lib/components/ui/chart/index.js';
	import { Skeleton } from '#lib/components/ui/skeleton/index.js';
	import { LineChart, Text as ChartText } from 'layerchart';

	import { TopListensListener } from '../shared';
	import { getListeningTime } from './listening-time.remote';
	import { ListeningTimeBucketFormats } from './shared';

	/** Dashboard filters and display name for the listening time card */
	interface Props {
		/** Number of days to include, or null for all time */
		rangeDays: number | null;
		/** Dashboard listener selection */
		listener: TopListensListener;
		/** Name of the other listener */
		partnerName: string;
	}

	const { rangeDays, listener, partnerName }: Props = $props();
	const result = $derived(getListeningTime(rangeDays));
	const data = $derived(result.current ?? []);
	const series = $derived(
		(
			[
				{ key: 'you', label: 'You', color: 'var(--color-teal-600)' },
				{ key: 'partner', label: partnerName, color: 'var(--color-indigo-500)' }
			] as const
		).filter(({ key }) => listener === 'combined' || key === listener)
	);
	const points = $derived(
		data.map(({ user_duration_ms, partner_duration_ms }, index) => ({
			index,
			you: user_duration_ms / 60_000,
			partner: partner_duration_ms / 60_000
		}))
	);
	const totals = $derived(
		data.reduce(
			(sum, row) => ({
				you: sum.you + row.user_duration_ms,
				partner: sum.partner + row.partner_duration_ms
			}),
			{ you: 0, partner: 0 }
		)
	);
	const hasPlays = $derived(series.some(({ key }) => totals[key] > 0));
	const maxMinutes = $derived(
		points.reduce((maximum, point) => Math.max(maximum, ...series.map(({ key }) => point[key])), 1)
	);
	const lastIndex = $derived(points.length - 1);
	const ticks = $derived(
		lastIndex < 2 ? points.map(({ index }) => index) : [0, Math.floor(lastIndex / 2), lastIndex]
	);

	/**
	 * Format a duration for the total and tooltip
	 * @param milliseconds - Estimated duration in milliseconds
	 * @returns Duration in hours and minutes
	 */
	function formatDuration(milliseconds: number): string {
		const minutes = Math.round(milliseconds / 60_000);
		if (!minutes && milliseconds > 0) return '<1 min';
		const hours = Math.floor(minutes / 60);
		return hours ? `${hours} hr ${minutes % 60} min` : `${minutes} min`;
	}
</script>

{#snippet dateTick({
	props,
	index
}: {
	props: import('svelte').ComponentProps<typeof ChartText>;
	index: number;
})}
	<!-- Keep the endpoint labels inside the plot and clear of the zero-minute tick -->
	<ChartText
		{...props}
		textAnchor={ticks.length === 1
			? 'middle'
			: index === 0
				? 'start'
				: index === ticks.length - 1
					? 'end'
					: 'middle'}
	/>
{/snippet}

<Card.Root class="min-w-0 bg-background">
	<Card.Header>
		<Card.Title><h2 class="text-xl font-semibold tracking-tight">Listening time</h2></Card.Title>
	</Card.Header>
	<Card.Content>
		{#if result.loading}
			<Skeleton class="h-52 w-full" />
		{:else if result.error || !hasPlays}
			<p class="flex h-52 items-center justify-center text-center text-sm text-muted-foreground">
				{result.error ? 'Couldn’t load listening time.' : 'No recorded plays in this range.'}
			</p>
		{:else}
			{@const { resolved_bucket_size: bucketSize } = data[0]}
			{@const dates = new Intl.DateTimeFormat('en', {
				timeZone: 'UTC',
				...ListeningTimeBucketFormats[bucketSize]
			})}
			{@const formatBucket = (index: number) =>
				data[index] ? dates.format(new Date(data[index].bucket)) : ''}
			<Chart.Container
				config={Object.fromEntries(series.map((entry) => [entry.key, entry]))}
				class="aspect-auto h-52 w-full sm:h-60"
				role="img"
				aria-label={`Estimated listening time by ${bucketSize} in UTC. ${series.map(({ key, label }) => `${label}: ${formatDuration(totals[key])}`).join(', ')}`}
			>
				<LineChart
					data={points}
					x="index"
					xDomain={lastIndex === 0 ? [-1, 1] : [0, lastIndex]}
					yDomain={[0, maxMinutes]}
					{series}
					seriesLayout="overlap"
					points={lastIndex === 0 ? { r: 4 } : false}
					padding={{ left: 44, right: 12, bottom: 28, top: 8 }}
					props={{
						xAxis: { ticks, format: formatBucket, tickLabel: dateTick, tickLabelProps: { dy: 8 } },
						yAxis: { ticks: 4, format: (value: number) => `${value}m`, tickLabelProps: { dx: -8 } },
						spline: { strokeWidth: 2 }
					}}
				>
					{#snippet tooltip()}
						<Chart.Tooltip labelFormatter={formatBucket}>
							{#snippet formatter({ value, name, item })}
								<span class="size-2 shrink-0 rounded-full" style:background={item.color}></span>
								<span class="text-muted-foreground">{name}</span>
								<span class="ml-auto font-medium tabular-nums">
									{formatDuration(Number(value) * 60_000)}
								</span>
							{/snippet}
						</Chart.Tooltip>
					{/snippet}
				</LineChart>
			</Chart.Container>
		{/if}
	</Card.Content>
	{#if !result.loading && !result.error}
		<Card.Footer class="flex-wrap gap-x-5 gap-y-2 text-sm">
			{#each series as { key, label, color } (key)}
				<div class="flex min-w-0 items-center gap-2">
					<span class="size-2 shrink-0 rounded-full" style:background={color}></span>
					<span class="min-w-0 truncate text-muted-foreground">{label}</span>
					<span class="shrink-0 font-medium tabular-nums">{formatDuration(totals[key])}</span>
				</div>
			{/each}
		</Card.Footer>
	{/if}
</Card.Root>
