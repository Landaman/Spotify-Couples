BEGIN;

CREATE EXTENSION IF NOT EXISTS pgtap WITH SCHEMA extensions;

SELECT plan(13);

INSERT INTO auth.users (id)
  VALUES ('00000000-0000-4000-8000-000000000018');

SET LOCAL request.jwt.claim.sub = '00000000-0000-4000-8000-000000000018';

SELECT is(public.observe_listener_time_zone('UTC'), 'initialized', 'First visit initializes the setting');
SELECT is(public.observe_listener_time_zone('Europe/Paris'), 'unchanged', 'A new zone starts a run');

UPDATE private.listener_settings
SET observed_since = now() - interval '15 days'
WHERE listener_id = auth.uid();

SELECT is(public.observe_listener_time_zone('Europe/Paris'), 'unchanged', 'Two weeks is too soon');
SELECT is((SELECT observed_since FROM private.listener_settings WHERE listener_id = auth.uid()),
  now() - interval '15 days', 'Repeat visits preserve the first observation');

UPDATE private.listener_settings
SET observed_since = now() - interval '1 month'
WHERE listener_id = auth.uid();

SELECT is(public.observe_listener_time_zone('Asia/Tokyo'), 'unchanged', 'A third zone interrupts the run');
SELECT is(public.observe_listener_time_zone('Europe/Paris'), 'unchanged', 'Returning starts over');

UPDATE private.listener_settings
SET observed_since = now() - interval '1 month'
WHERE listener_id = auth.uid();

SELECT is(public.observe_listener_time_zone('Europe/Paris'), 'suggest', 'An established run prompts');
SELECT is(public.observe_listener_time_zone('Europe/Paris'), 'unchanged', 'Prompt only once per run');
SELECT is((public.get_listener_settings()).time_zone, 'UTC', 'Suggestions preserve the saved zone');

SELECT is(public.observe_listener_time_zone('UTC'), 'unchanged', 'Returning home does not prompt');
SELECT is((SELECT observed_time_zone FROM private.listener_settings WHERE listener_id = auth.uid()),
  NULL, 'Returning home clears the run');

SELECT is(public.observe_listener_time_zone('Europe/Paris'), 'unchanged', 'A new trip starts fresh');
SELECT public.set_listener_time_zone('Asia/Tokyo');
SELECT is((SELECT observed_time_zone FROM private.listener_settings WHERE listener_id = auth.uid()),
  NULL, 'Manual saves clear pending observations');

SELECT * FROM finish();

ROLLBACK;
