// Adapted from Blake Embrey's title-case 4.3.2 (MIT, see LICENSE in this directory)
// https://github.com/blakeembrey/change-case/tree/master/packages/title-case

/** Words that can remain lowercase inside a title */
const smallWords = new Set(
	(
		'a an and as at because but by en for from if in neither nor of on only or over per so ' +
		'some than that the to up upon v versus via vs when with without yet'
	).split(' ')
);

const separator = /[—–―/-]/;
const terminator = /[.!?:"'”]/;

/**
 * Capitalize English UI text while preserving spacing, acronyms and mixed-case names
 * @param text Trimmed title or static fragment
 * @param before Whether a dynamic word precedes the fragment
 * @param after Whether a dynamic word follows the fragment
 * @returns The fragment with title capitalization
 */
export function titleCase(text: string, before: boolean, after: boolean): string {
	let first = !before;
	return text.replace(/\S+/gu, (token: string, start: number) => {
		const initial = first;
		first = terminator.test(token.slice(-1));

		// Leave links, email addresses, hashtags and dotted names intact
		if (/[.#][\p{L}\p{N}]/u.test(token)) return token;

		const last = !after && start + token.length === text.length;
		const words = [...token.matchAll(/[\p{L}\p{N}]+/gu)];
		let result = token;
		// Work backwards so an uppercase expansion cannot shift later offsets
		for (let i = words.length - 1; i >= 0; i--) {
			const { 0: word, index } = words[i];
			if (i > 0 && !separator.test(token.charAt(index - 1))) continue;
			if (/\p{Ll}\p{Lu}/u.test(word)) continue;
			const next = token.charAt(index + word.length);
			if (smallWords.has(word) && !(initial && i === 0)) {
				if (words.length === 1 && !last && !terminator.test(next)) continue;
				if (i > 0 && separator.test(next)) continue;
			}
			result = result.slice(0, index) + word.charAt(0).toUpperCase() + result.slice(index + 1);
		}
		return result;
	});
}
