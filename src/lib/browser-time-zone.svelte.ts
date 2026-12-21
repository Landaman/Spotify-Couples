import { createContext, onMount } from 'svelte';
import { BrowserTimeZoneCookie } from '../routes/shared';
import { parseTimeZone } from './time-zone.js';

/** Current browser zone, undefined before detection and null if unavailable */
const [getBrowserTimeZone, setBrowserTimeZone] = createContext<() => string | null | undefined>();

export { getBrowserTimeZone };

/** Provide the browser zone to descendants and cache it for server rendering on mount */
export function provideBrowserTimeZone(): void {
	// Undefined until hydration, null if the browser has no usable zone
	let browserTimeZone = $state<string | null>();
	setBrowserTimeZone(() => browserTimeZone);

	onMount(() => {
		const zone = parseTimeZone(Intl.DateTimeFormat().resolvedOptions().timeZone) ?? null;
		browserTimeZone = zone;
		if (!zone) return;

		const secure = location.protocol === 'https:' ? '; Secure' : '';
		document.cookie = `${BrowserTimeZoneCookie}=${encodeURIComponent(zone)}; Path=/; Max-Age=31536000; SameSite=Lax${secure}`;
	});
}
