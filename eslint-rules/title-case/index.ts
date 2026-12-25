import type { Rule } from 'eslint';
import type { Node as EstreeNode } from 'estree';
import type { AST } from 'svelte-eslint-parser';
import { titleCase } from './format.ts';

const heading = /^(?:h[1-6]|title|(?:AlertDialog|Dialog|Sheet|Drawer|Card)\.Title)$/;
const menu =
	/^(?:DropdownMenu|ContextMenu|Menubar|Select)\.(?:Item|RadioItem|CheckboxItem|Label|GroupHeading|SubTrigger)$/;

/** Enforce title case in app headings, menus and notifications */
const rule: Rule.RuleModule = {
	meta: {
		type: 'suggestion',
		fixable: 'code',
		schema: [],
		messages: { casing: 'Use title case: “{{expected}}”.' }
	},
	/** Create title visitors for the current ESLint context */
	create(context) {
		const source = context.sourceCode;

		/**
		 * Read a component or tag name from its parser offsets
		 * @param element Markup element
		 * @returns The full name, including any namespace
		 */
		function elementName(element: AST.SvelteElement): string {
			return element.name.range ? source.text.slice(...element.name.range) : '';
		}

		/**
		 * Report and fix a static range, accounting for adjacent dynamic words
		 * @param range Source offsets excluding quotes and template delimiters
		 * @param before Whether another word precedes this fragment
		 * @param after Whether another word follows this fragment
		 */
		function check(range: [number, number], before: boolean, after: boolean): void {
			const raw = source.text.slice(...range);
			const text = raw.trim();
			if (!text || text.includes('\\') || /&(?:#\w+|\w+);/.test(text)) return;
			const expected = titleCase(text, before, after);
			if (expected !== text)
				context.report({
					loc: { start: source.getLocFromIndex(range[0]), end: source.getLocFromIndex(range[1]) },
					messageId: 'casing',
					data: { expected },
					fix: (fixer) =>
						fixer.replaceTextRange(
							range,
							raw.replace(text, () => expected)
						)
				});
		}

		/** Check literal display text without evaluating runtime data
		 * @param node Expression to inspect
		 */
		function expression(node: EstreeNode | undefined): void {
			if (!node?.range) return;
			if (node.type === 'Literal' && typeof node.value === 'string')
				check([node.range[0] + 1, node.range[1] - 1], false, false);
			if (node.type === 'TemplateLiteral') {
				for (const part of node.quasis)
					if (part.range)
						check(
							[part.range[0] + 1, part.range[1] - (part.tail ? 1 : 2)],
							part !== node.quasis[0],
							!part.tail
						);
			}
			if (node.type === 'ConditionalExpression') {
				expression(node.consequent);
				expression(node.alternate);
			}
			if (node.type === 'ArrowFunctionExpression') expression(node.body);
		}

		return {
			/** @param markup Parser-specific node supplied by ESLint */
			SvelteText(markup: unknown) {
				const node = markup as AST.SvelteText;
				let parent: AST.SvelteNode | null = node;
				while ((parent = parent.parent)) {
					if (parent.type !== 'SvelteElement') continue;
					const name = elementName(parent);
					if (
						name === 'title' &&
						parent.parent.type === 'SvelteElement' &&
						elementName(parent.parent) === 'svg'
					)
						return;
					if (heading.test(name) || menu.test(name)) {
						if (!('children' in node.parent)) return;
						const children = node.parent.children;
						const index = children.findIndex((child) => child === node);
						check(
							node.range,
							children[index - 1]?.type === 'SvelteMustacheTag',
							children[index + 1]?.type === 'SvelteMustacheTag'
						);
						return;
					}
				}
			},
			/** @param markup Parser-specific node supplied by ESLint */
			SvelteMustacheTag(markup: unknown) {
				const node = markup as AST.SvelteMustacheTag;
				if (node.parent.type !== 'SvelteElement') return;
				const name = elementName(node.parent);
				if (heading.test(name) || menu.test(name)) expression(node.expression);
			},
			/** @param markup Parser-specific node supplied by ESLint */
			SvelteAttribute(markup: unknown) {
				const node = markup as AST.SvelteAttribute;
				if (node.parent.parent.type !== 'SvelteElement') return;
				const name = elementName(node.parent.parent);
				if (
					!(name === 'PageLayout' && node.key.name === 'title') &&
					!(menu.test(name) && node.key.name === 'label')
				)
					return;
				for (const part of node.value) {
					if (part.type === 'SvelteLiteral') check(part.range, false, false);
					else expression(part.expression);
				}
			},
			Property(node) {
				// Dashboard menus render these collections indirectly through each blocks
				const key =
					node.key.type === 'Identifier' ? node.key.name : source.getText(node.key).slice(1, -1);
				if (
					key === 'title' ||
					source
						.getAncestors(node)
						.some(
							(parent) =>
								parent.type === 'VariableDeclarator' &&
								parent.id.type === 'Identifier' &&
								(['TopListensCategories', 'listenerLabels'].includes(parent.id.name) ||
									(key === 'label' && parent.id.name === 'TopListensDateRanges'))
						)
				)
					expression(node.value);
			},
			CallExpression(node) {
				const callee = source.getText(node.callee);
				if (/^toast(?:\.(?:success|error|info|warning|message|loading))?$/.test(callee))
					expression(node.arguments[0]);
				if (callee === 'toast.promise' && node.arguments[1]?.type === 'ObjectExpression') {
					for (const prop of node.arguments[1].properties) {
						if (
							prop.type === 'Property' &&
							prop.key.type === 'Identifier' &&
							['loading', 'success', 'error'].includes(prop.key?.name)
						)
							expression(prop.value);
					}
				}
			}
		};
	}
};
export default rule;
