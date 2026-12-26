-- Seek directly to the next timeline page and break timestamp ties consistently
CREATE INDEX plays_user_time_id_idx ON public.plays (user_id, played_date_time, id);

-- Check earlier plays and nearby plays of the same track without scanning history
CREATE INDEX plays_user_track_time_id_idx ON public.plays (user_id, track_id, played_date_time, id);

CREATE TYPE public.timeline_participants AS enum('you', 'partner', 'both');

CREATE FUNCTION public.get_timeline (
  range_days integer,
  before_time timestamptz,
  before_id uuid
) RETURNS TABLE (
  play_id uuid,
  occurred_at timestamptz,
  participants public.timeline_participants,
  song_name text,
  artist_names text[],
  picture_url text
) LANGUAGE plpgsql SECURITY DEFINER
SET search_path = ''
AS $$
DECLARE
  viewer uuid := auth.uid ();
  partner uuid := private.get_partner_id ();
  range_end timestamptz := statement_timestamp();
  range_start timestamptz := coalesce(date_subtract(range_end, make_interval(days => range_days), 'UTC'), '-infinity');
BEGIN
  IF partner IS NULL THEN
    RAISE EXCEPTION 'NoPartnerException';
  END IF;
  IF range_days NOT IN (7, 30, 90) OR (before_time IS NULL) <> (before_id IS NULL) THEN
    RAISE EXCEPTION 'InvalidTimelineFiltersException' USING ERRCODE = 'invalid_parameter_value';
  END IF;

  -- Merge two ordered index scans so even a listener with no events needn't exhaust their history
  RETURN QUERY WITH candidates AS (
    (SELECT played.id, played.played_date_time, played.track_id, played.user_id,
      partner AS other_id, 'you'::public.timeline_participants AS label
    FROM public.plays AS played
    WHERE played.user_id = viewer
      AND played.played_date_time >= range_start AND played.played_date_time < range_end
      AND (played.played_date_time, played.id) < (coalesce(before_time, range_end), before_id)
    ORDER BY played.played_date_time DESC, played.id DESC)
    UNION ALL
    (SELECT played.id, played.played_date_time, played.track_id, played.user_id,
      viewer AS other_id, 'partner'::public.timeline_participants AS label
    FROM public.plays AS played
    WHERE played.user_id = partner
      AND played.played_date_time >= range_start AND played.played_date_time < range_end
      AND (played.played_date_time, played.id) < (coalesce(before_time, range_end), before_id)
    ORDER BY played.played_date_time DESC, played.id DESC)
  ), moments AS MATERIALIZED (
    SELECT candidate.id, candidate.played_date_time, candidate.track_id,
      CASE WHEN nearby.id IS NULL THEN candidate.label ELSE 'both' END AS audience
    FROM candidates AS candidate
    LEFT JOIN LATERAL (
      SELECT other.id, other.played_date_time
      FROM public.plays AS other
      WHERE other.user_id = candidate.other_id AND other.track_id = candidate.track_id
        AND other.played_date_time BETWEEN candidate.played_date_time - interval '30 seconds'
          AND candidate.played_date_time + interval '30 seconds'
        AND other.played_date_time < range_end
      ORDER BY other.played_date_time DESC, other.id DESC
      LIMIT 1
    ) AS nearby ON true
    -- Only the later play represents a shared moment, even across a page boundary
    WHERE (nearby.played_date_time, nearby.id) < (candidate.played_date_time, candidate.id)
      OR (nearby.id IS NULL
        -- A first listen must be new across all recorded history
        AND NOT EXISTS (
          SELECT 1 FROM public.plays AS earlier
          WHERE earlier.user_id = candidate.user_id AND earlier.track_id = candidate.track_id
            AND (earlier.played_date_time, earlier.id) < (candidate.played_date_time, candidate.id)
        ))
    ORDER BY candidate.played_date_time DESC, candidate.id DESC
    -- One extra event tells the client whether to offer Load More
    LIMIT 26
  )
  SELECT moment.id, moment.played_date_time, moment.audience, track.name,
    ARRAY (SELECT artist.name FROM unnest(track.artist_ids) WITH ORDINALITY AS credit (artist_id, position)
      JOIN public.artists AS artist ON artist.id = credit.artist_id ORDER BY credit.position),
    album.picture_url
  FROM moments AS moment
  JOIN public.tracks AS track ON track.id = moment.track_id
  JOIN public.albums AS album ON album.id = track.album_id
  ORDER BY moment.played_date_time DESC, moment.id DESC;
END;
$$;

REVOKE EXECUTE ON FUNCTION public.get_timeline (integer, timestamptz, uuid) FROM public, anon;

GRANT EXECUTE ON FUNCTION public.get_timeline (integer, timestamptz, uuid) TO authenticated;
