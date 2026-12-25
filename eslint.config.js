// @ts-check

import eslint from '@eslint/js';
import eslintConfigPrettier from 'eslint-config-prettier';
import eslintPluginSvelte from 'eslint-plugin-svelte';
import eslintPluginTailwindcss from 'eslint-plugin-tailwindcss';
import eslintPluginSvelteParser from 'svelte-eslint-parser';
import tseslint, { parser as tseslintParser } from 'typescript-eslint';
import titleCaseRule from './eslint-rules/title-case/index.ts';

export default tseslint.config(
	eslint.configs.recommended,
	...tseslint.configs.strict,
	...tseslint.configs.stylistic,
	...eslintPluginSvelte.configs['flat/recommended'],
	...eslintPluginSvelte.configs['flat/prettier'],
	eslintPluginTailwindcss.configs.recommended,
	eslintConfigPrettier,
	{ ignores: ['.svelte-kit', '.vercel', '.agents/skills/shadcn-svelte/**'] },
	{
		settings: {
			tailwindcss: {
				cssConfigPath: './src/app.css'
			}
		}
	},
	{
		rules: {
			semi: 'error',
			'no-restricted-syntax': [
				'error',
				{
					selector:
						':matches(FunctionDeclaration, FunctionExpression, ArrowFunctionExpression) > AssignmentPattern.params',
					message: 'Pass an explicit argument instead of defaulting a parameter.'
				}
			],
			'tailwindcss/no-custom-classname': [
				'warn',
				{ whitelist: ['^cn-.*$', 'toaster', 'ph-no-capture'] }
			],
			'no-empty': 'warn',
			'@typescript-eslint/no-empty-function': 'warn',
			'prefer-const': 'warn',
			'no-undef': 'off',
			'@typescript-eslint/no-unused-vars': 'warn',
			'@typescript-eslint/no-empty-interface': 'warn',
			'@typescript-eslint/no-shadow': ['warn', { builtinGlobals: true, hoist: 'functions' }]
		},
		languageOptions: {
			parser: tseslintParser,
			parserOptions: {
				project: ['./tsconfig.json'],
				tsconfigRootDir: import.meta.dirname,
				extraFileExtensions: ['.svelte']
			}
		}
	},
	{
		files: ['src/**/*.svelte', 'src/**/*.ts', 'src/error.html'],
		ignores: ['src/lib/components/ui/**'],
		plugins: { local: { rules: { 'title-case': titleCaseRule } } },
		rules: { 'local/title-case': 'error' }
	},
	{
		files: ['src/error.html'],
		rules: {
			'tailwindcss/no-custom-classname': 'off',
			'svelte/no-raw-special-elements': 'off',
			'svelte/no-navigation-without-resolve': 'off'
		},
		languageOptions: { parser: eslintPluginSvelteParser, parserOptions: { project: false } }
	},
	{
		files: ['**/*.svelte'],
		languageOptions: {
			parser: eslintPluginSvelteParser,
			parserOptions: {
				parser: tseslintParser
			}
		},
		rules: {
			'@typescript-eslint/no-unused-vars': [
				'warn',
				{
					argsIgnorePattern: '^_',
					varsIgnorePattern: '^\\$\\$(Props|Events|Slots|Generic)$'
				}
			],
			'prefer-const': 'off',
			'svelte/prefer-const': 'warn'
		}
	},
	{
		files: ['./src/lib/components/ui/**/*'],
		rules: {
			'@typescript-eslint/no-shadow': 'off',
			'svelte/no-navigation-without-resolve': 'off'
		}
	}
);
