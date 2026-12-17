-- Private artist music submissions with founder-only moderation.
-- Unreviewed audio and artwork never enter the public catalogue buckets.

ALTER TABLE public.tracks
  ADD COLUMN IF NOT EXISTS audio_sha256 text
    CHECK (audio_sha256 IS NULL OR audio_sha256 ~ '^[a-f0-9]{64}$');

CREATE UNIQUE INDEX IF NOT EXISTS tracks_audio_sha256_unique
  ON public.tracks (audio_sha256)
  WHERE audio_sha256 IS NOT NULL;

ALTER TABLE public.releases
  ADD COLUMN IF NOT EXISTS release_type text NOT NULL DEFAULT 'album'
    CHECK (release_type IN ('single','album')),
  ADD COLUMN IF NOT EXISTS label_name text;

ALTER TABLE public.tracks
  ADD COLUMN IF NOT EXISTS producer_credits text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS composer_credits text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS featured_artists text[] NOT NULL DEFAULT '{}',
  ADD COLUMN IF NOT EXISTS record_label text,
  ADD COLUMN IF NOT EXISTS isrc text;

CREATE TABLE IF NOT EXISTS public.music_submissions (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submitted_by uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  release_type text NOT NULL CHECK (release_type IN ('single','album')),
  release_title text NOT NULL CHECK (char_length(btrim(release_title)) BETWEEN 1 AND 180),
  primary_artist text NOT NULL CHECK (char_length(btrim(primary_artist)) BETWEEN 1 AND 180),
  featured_artists text[] NOT NULL DEFAULT '{}',
  label_name text,
  artwork_path text NOT NULL,
  rights_declaration jsonb NOT NULL DEFAULT '{}'::jsonb,
  agreement_version text NOT NULL DEFAULT 'hte-music-submission-v1',
  metadata_fingerprint text NOT NULL,
  risk_score integer NOT NULL DEFAULT 0 CHECK (risk_score BETWEEN 0 AND 100),
  risk_flags text[] NOT NULL DEFAULT '{}',
  copyright_status text NOT NULL DEFAULT 'manual_review'
    CHECK (copyright_status IN ('manual_review','flagged','cleared','disputed')),
  status text NOT NULL DEFAULT 'pending_review'
    CHECK (status IN ('pending_review','needs_changes','approved','rejected','cancelled')),
  decision_note text,
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  published_release_id uuid REFERENCES public.releases(id) ON DELETE SET NULL,
  promotion_fee_zmw numeric(8,2) NOT NULL DEFAULT 75.00 CHECK (promotion_fee_zmw = 75.00),
  promotion_status text NOT NULL DEFAULT 'not_requested'
    CHECK (promotion_status IN ('not_requested','requested','awaiting_payment','paid','scheduled','completed','cancelled')),
  promotion_requested_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now(),
  updated_at timestamptz NOT NULL DEFAULT now()
);

ALTER TABLE public.music_submissions
  ADD COLUMN IF NOT EXISTS royalty_terms_confirmed boolean NOT NULL DEFAULT false,
  ADD COLUMN IF NOT EXISTS royalty_terms_reference text;

CREATE TABLE IF NOT EXISTS public.music_submission_upload_intents (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL UNIQUE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  release_type text NOT NULL CHECK (release_type IN ('single','album')),
  artwork_path text NOT NULL,
  artwork_size_bytes bigint NOT NULL CHECK (artwork_size_bytes BETWEEN 1 AND 10485760),
  expected_tracks jsonb NOT NULL,
  status text NOT NULL DEFAULT 'uploading'
    CHECK (status IN ('uploading','submitted','cancelled','expired')),
  expires_at timestamptz NOT NULL,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS music_submission_upload_intents_user_created_idx
  ON public.music_submission_upload_intents (user_id,created_at DESC);
CREATE INDEX IF NOT EXISTS music_submission_upload_intents_expiry_idx
  ON public.music_submission_upload_intents (expires_at)
  WHERE status = 'uploading';

ALTER TABLE public.music_submission_upload_intents ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public.music_submission_upload_intents FROM PUBLIC, anon, authenticated;
GRANT ALL ON public.music_submission_upload_intents TO service_role;

CREATE TABLE IF NOT EXISTS private.music_submission_rate_limits (
  action text NOT NULL CHECK (action IN ('upload_intent','submit')),
  ip_hash text NOT NULL CHECK (ip_hash ~ '^[a-f0-9]{64}
CREATE TABLE IF NOT EXISTS public.music_submission_tracks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  track_number integer NOT NULL CHECK (track_number BETWEEN 1 AND 30),
  title text NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 180),
  audio_path text NOT NULL,
  original_file_name text NOT NULL,
  mime_type text NOT NULL,
  file_size_bytes bigint NOT NULL CHECK (file_size_bytes BETWEEN 1 AND 52428800),
  audio_sha256 text NOT NULL CHECK (audio_sha256 ~ '^[a-f0-9]{64}$'),
  producer_credits text[] NOT NULL DEFAULT '{}',
  composer_credits text[] NOT NULL DEFAULT '{}',
  featured_artists text[] NOT NULL DEFAULT '{}',
  record_label text,
  isrc text,
  published_track_id uuid REFERENCES public.tracks(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (submission_id, track_number),
  UNIQUE (audio_sha256)
);

CREATE TABLE IF NOT EXISTS public.music_submission_appeals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  appeal_reason text NOT NULL CHECK (char_length(btrim(appeal_reason)) BETWEEN 20 AND 3000),
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','reopened','upheld')),
  decision_note text,
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS music_submission_one_pending_appeal_idx
  ON public.music_submission_appeals (submission_id)
  WHERE status = 'pending';

CREATE TABLE IF NOT EXISTS public.music_submission_activity (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL CHECK (event_type IN (
    'submitted','reviewed','appealed','appeal_reviewed','promotion_requested','promotion_updated','royalty_terms_confirmed','cancelled'
  )),
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS music_submissions_owner_status_created_idx
  ON public.music_submissions (submitted_by, status, created_at DESC);
CREATE INDEX IF NOT EXISTS music_submissions_review_queue_idx
  ON public.music_submissions (status, risk_score DESC, created_at ASC);
CREATE INDEX IF NOT EXISTS music_submissions_fingerprint_idx
  ON public.music_submissions (metadata_fingerprint);
CREATE INDEX IF NOT EXISTS music_submission_tracks_hash_idx
  ON public.music_submission_tracks (audio_sha256);
CREATE INDEX IF NOT EXISTS music_submission_appeals_user_created_idx
  ON public.music_submission_appeals (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS music_submission_activity_submission_created_idx
  ON public.music_submission_activity (submission_id, created_at DESC);

ALTER TABLE public.music_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_tracks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_appeals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_activity ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.music_submissions, public.music_submission_tracks,
  public.music_submission_appeals, public.music_submission_activity FROM PUBLIC, anon;
GRANT SELECT ON public.music_submissions, public.music_submission_tracks,
  public.music_submission_appeals, public.music_submission_activity TO authenticated;

DROP POLICY IF EXISTS "Submitters and HTE reviewers read music submissions" ON public.music_submissions;
CREATE POLICY "Submitters and HTE reviewers read music submissions"
  ON public.music_submissions FOR SELECT TO authenticated
  USING (
    submitted_by = (SELECT auth.uid())
    OR private.hte_has_role(ARRAY['owner'])
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission tracks" ON public.music_submission_tracks;
CREATE POLICY "Submitters and HTE reviewers read submission tracks"
  ON public.music_submission_tracks FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.music_submissions s
      WHERE s.id = submission_id
        AND (
          s.submitted_by = (SELECT auth.uid())
          OR private.hte_has_role(ARRAY['owner'])
        )
    )
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission appeals" ON public.music_submission_appeals;
CREATE POLICY "Submitters and HTE reviewers read submission appeals"
  ON public.music_submission_appeals FOR SELECT TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    OR private.hte_has_role(ARRAY['owner'])
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission activity" ON public.music_submission_activity;
CREATE POLICY "Submitters and HTE reviewers read submission activity"
  ON public.music_submission_activity FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.music_submissions s
      WHERE s.id = submission_id
        AND (
          s.submitted_by = (SELECT auth.uid())
          OR private.hte_has_role(ARRAY['owner'])
        )
    )
  );

-- These buckets are deliberately private. The service-role review function
-- copies files to the existing public catalogue buckets only after approval.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'hte-music-submissions',
  'hte-music-submissions',
  false,
  52428800,
  ARRAY['audio/mpeg','audio/mp3','audio/mp4','audio/x-m4a','audio/aac',
        'audio/wav','audio/x-wav','audio/ogg','audio/flac','audio/x-flac']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'hte-submission-artwork',
  'hte-submission-artwork',
  false,
  10485760,
  ARRAY['image/jpeg','image/png','image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS "Users upload their own private music submission files" ON storage.objects;
-- No direct INSERT policy is granted. Uploads use short-lived, object-scoped
-- signed upload URLs issued by the authenticated create-music-upload-intent function.

DROP POLICY IF EXISTS "Submitters and HTE reviewers read private music submission files" ON storage.objects;
CREATE POLICY "Submitters and HTE reviewers read private music submission files"
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id IN ('hte-music-submissions','hte-submission-artwork')
    AND (
      (storage.foldername(name))[1] = (SELECT auth.uid())::text
      OR private.hte_has_role(ARRAY['owner'])
    )
  );

-- Permit users to clean up only orphaned uploads. Once an object is attached
-- to a submission, the uploader cannot remove or replace it.
CREATE OR REPLACE FUNCTION private.hte_can_delete_unsubmitted_music_object(
  _bucket_id text,
  _object_name text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT
    (storage.foldername(_object_name))[1] = (SELECT auth.uid())::text
    AND CASE
      WHEN _bucket_id = 'hte-music-submissions' THEN NOT EXISTS (
        SELECT 1 FROM public.music_submission_tracks t WHERE t.audio_path = _object_name
      )
      WHEN _bucket_id = 'hte-submission-artwork' THEN NOT EXISTS (
        SELECT 1 FROM public.music_submissions s WHERE s.artwork_path = _object_name
      )
      ELSE false
    END;
$function$;

REVOKE ALL ON FUNCTION private.hte_can_delete_unsubmitted_music_object(text,text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.hte_can_delete_unsubmitted_music_object(text,text)
  TO authenticated;

DROP POLICY IF EXISTS "Users clean up only unsubmitted private music files" ON storage.objects;
CREATE POLICY "Users clean up only unsubmitted private music files"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id IN ('hte-music-submissions','hte-submission-artwork')
    AND private.hte_can_delete_unsubmitted_music_object(bucket_id,name)
  );

-- Only the verified founder can finalize a submission and create public catalogue rows.
CREATE OR REPLACE FUNCTION public.hte_finalize_music_submission(
  _submission_id uuid,
  _reviewer_id uuid,
  _decision text,
  _decision_note text DEFAULT NULL,
  _artwork_url text DEFAULT NULL,
  _published_tracks jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_submission public.music_submissions%ROWTYPE;
  v_release_id uuid;
  v_track jsonb;
  v_track_id uuid;
  v_features text[];
  v_count integer;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM private.user_roles
    WHERE user_id = _reviewer_id AND role = 'owner' AND is_active = true
  ) THEN
    RAISE EXCEPTION 'Only the verified founder can review music submissions'
      USING errcode = '42501';
  END IF;

  IF _decision NOT IN ('approved','rejected','needs_changes','cancelled') THEN
    RAISE EXCEPTION 'Unsupported music submission decision'
      USING errcode = '22023';
  END IF;

  SELECT * INTO v_submission
  FROM public.music_submissions
  WHERE id = _submission_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Music submission not found' USING errcode = 'P0002';
  END IF;

  IF v_submission.status NOT IN ('pending_review','needs_changes') THEN
    RAISE EXCEPTION 'This submission is no longer awaiting review'
      USING errcode = '55000';
  END IF;

  IF _decision IN ('rejected','needs_changes') AND char_length(btrim(coalesce(_decision_note,''))) < 10 THEN
    RAISE EXCEPTION 'Provide a clear review note for this decision'
      USING errcode = '22023';
  END IF;

  IF _decision = 'approved' THEN
    IF coalesce(_artwork_url,'') = '' THEN
      RAISE EXCEPTION 'Approved releases require verified artwork'
        USING errcode = '22023';
    END IF;

    SELECT count(*) INTO v_count
    FROM public.music_submission_tracks
    WHERE submission_id = _submission_id;

    IF v_count < 1 OR jsonb_typeof(_published_tracks) <> 'array'
       OR jsonb_array_length(_published_tracks) <> v_count THEN
      RAISE EXCEPTION 'The approved audio files do not match the submitted track list'
        USING errcode = '22023';
    END IF;

    INSERT INTO public.releases (
      title, cover_url, release_date, is_published, description, release_type, label_name
    )
    VALUES (
      v_submission.release_title,
      _artwork_url,
      current_date,
      true,
      'Approved HTE Universe artist submission.',
      v_submission.release_type,
      v_submission.label_name
    )
    RETURNING id INTO v_release_id;

    FOR v_track IN SELECT value FROM jsonb_array_elements(_published_tracks)
    LOOP
      SELECT coalesce(array_agg(DISTINCT btrim(feature)), ARRAY[]::text[])
      INTO v_features
      FROM unnest(
        v_submission.featured_artists ||
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'featured_artists','[]'::jsonb)))
      ) AS feature_list(feature)
      WHERE char_length(btrim(feature)) > 0;

      INSERT INTO public.tracks (
        title, artist, uploader, release_id, audio_url, cover_url, is_published,
        source_platform, rights_status, download_allowed, download_branding_status, audio_sha256,
        producer_credits, composer_credits, featured_artists, record_label, isrc
      )
      VALUES (
        v_track->>'title',
        v_submission.primary_artist ||
          CASE WHEN cardinality(v_features) > 0
            THEN ' feat. ' || array_to_string(v_features, ', ')
            ELSE '' END,
        'HTE Universe',
        v_release_id,
        v_track->>'audio_url',
        _artwork_url,
        true,
        'direct',
        'owned_or_licensed',
        false,
        'not_applicable',
        v_track->>'audio_sha256',
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'producer_credits','[]'::jsonb))),
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'composer_credits','[]'::jsonb))),
        v_features,
        coalesce(nullif(v_track->>'record_label',''),v_submission.label_name),
        nullif(v_track->>'isrc','')
      )
      RETURNING id INTO v_track_id;

      UPDATE public.music_submission_tracks
      SET published_track_id = v_track_id
      WHERE submission_id = _submission_id
        AND track_number = (v_track->>'track_number')::integer;
    END LOOP;

    UPDATE public.music_submissions
    SET status = 'approved',
        copyright_status = 'cleared',
        decision_note = nullif(btrim(coalesce(_decision_note,'')),''),
        reviewed_by = _reviewer_id,
        reviewed_at = now(),
        published_release_id = v_release_id,
        updated_at = now()
    WHERE id = _submission_id;
  ELSE
    UPDATE public.music_submissions
    SET status = _decision,
        decision_note = nullif(btrim(coalesce(_decision_note,'')),''),
        reviewed_by = _reviewer_id,
        reviewed_at = now(),
        updated_at = now()
    WHERE id = _submission_id;
  END IF;

  INSERT INTO public.music_submission_activity (submission_id,actor_id,event_type,details)
  VALUES (
    _submission_id,
    _reviewer_id,
    CASE WHEN _decision = 'cancelled' THEN 'cancelled' ELSE 'reviewed' END,
    jsonb_build_object('decision',_decision,'note',coalesce(_decision_note,''),'release_id',v_release_id)
  );

  RETURN jsonb_build_object(
    'submission_id',_submission_id,
    'status',_decision,
    'release_id',v_release_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.hte_finalize_music_submission(uuid,uuid,text,text,text,jsonb)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.hte_finalize_music_submission(uuid,uuid,text,text,text,jsonb)
  TO service_role;

COMMENT ON TABLE public.music_submissions IS
  'Private artist music submissions. Pending files remain in private storage until founder approval.';
COMMENT ON COLUMN public.music_submissions.risk_flags IS
  'Deterministic duplicate/spam screening flags for manual founder review; not a legal copyright determination.';
COMMENT ON COLUMN public.music_submissions.promotion_fee_zmw IS
  'The HTE music promotion request fee in ZMW. Uploading and submitting music is free.';
),
  window_started_at timestamptz NOT NULL,
  request_count integer NOT NULL CHECK (request_count >= 1),
  updated_at timestamptz NOT NULL DEFAULT now(),
  PRIMARY KEY (action,ip_hash)
);
ALTER TABLE private.music_submission_rate_limits ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON private.music_submission_rate_limits FROM PUBLIC, anon, authenticated;
GRANT ALL ON private.music_submission_rate_limits TO service_role;

CREATE OR REPLACE FUNCTION public.hte_consume_music_submission_rate_limit(
  _action text,
  _ip_hash text,
  _max_requests integer DEFAULT 10,
  _window_seconds integer DEFAULT 86400
)
RETURNS boolean
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_now timestamptz := now();
  v_count integer;
BEGIN
  IF coalesce(auth.jwt()->>'role','') <> 'service_role' THEN
    RAISE EXCEPTION 'Server-only operation' USING ERRCODE='42501';
  END IF;
  IF _action NOT IN ('upload_intent','submit')
     OR _ip_hash IS NULL OR _ip_hash !~ '^[a-f0-9]{64}
CREATE TABLE IF NOT EXISTS public.music_submission_tracks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  track_number integer NOT NULL CHECK (track_number BETWEEN 1 AND 30),
  title text NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 180),
  audio_path text NOT NULL,
  original_file_name text NOT NULL,
  mime_type text NOT NULL,
  file_size_bytes bigint NOT NULL CHECK (file_size_bytes BETWEEN 1 AND 52428800),
  audio_sha256 text NOT NULL CHECK (audio_sha256 ~ '^[a-f0-9]{64}$'),
  producer_credits text[] NOT NULL DEFAULT '{}',
  composer_credits text[] NOT NULL DEFAULT '{}',
  featured_artists text[] NOT NULL DEFAULT '{}',
  record_label text,
  isrc text,
  published_track_id uuid REFERENCES public.tracks(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (submission_id, track_number),
  UNIQUE (audio_sha256)
);

CREATE TABLE IF NOT EXISTS public.music_submission_appeals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  appeal_reason text NOT NULL CHECK (char_length(btrim(appeal_reason)) BETWEEN 20 AND 3000),
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','reopened','upheld')),
  decision_note text,
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS music_submission_one_pending_appeal_idx
  ON public.music_submission_appeals (submission_id)
  WHERE status = 'pending';

CREATE TABLE IF NOT EXISTS public.music_submission_activity (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL CHECK (event_type IN (
    'submitted','reviewed','appealed','appeal_reviewed','promotion_requested','promotion_updated','royalty_terms_confirmed','cancelled'
  )),
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS music_submissions_owner_status_created_idx
  ON public.music_submissions (submitted_by, status, created_at DESC);
CREATE INDEX IF NOT EXISTS music_submissions_review_queue_idx
  ON public.music_submissions (status, risk_score DESC, created_at ASC);
CREATE INDEX IF NOT EXISTS music_submissions_fingerprint_idx
  ON public.music_submissions (metadata_fingerprint);
CREATE INDEX IF NOT EXISTS music_submission_tracks_hash_idx
  ON public.music_submission_tracks (audio_sha256);
CREATE INDEX IF NOT EXISTS music_submission_appeals_user_created_idx
  ON public.music_submission_appeals (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS music_submission_activity_submission_created_idx
  ON public.music_submission_activity (submission_id, created_at DESC);

ALTER TABLE public.music_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_tracks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_appeals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_activity ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.music_submissions, public.music_submission_tracks,
  public.music_submission_appeals, public.music_submission_activity FROM PUBLIC, anon;
GRANT SELECT ON public.music_submissions, public.music_submission_tracks,
  public.music_submission_appeals, public.music_submission_activity TO authenticated;

DROP POLICY IF EXISTS "Submitters and HTE reviewers read music submissions" ON public.music_submissions;
CREATE POLICY "Submitters and HTE reviewers read music submissions"
  ON public.music_submissions FOR SELECT TO authenticated
  USING (
    submitted_by = (SELECT auth.uid())
    OR private.hte_has_role(ARRAY['owner'])
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission tracks" ON public.music_submission_tracks;
CREATE POLICY "Submitters and HTE reviewers read submission tracks"
  ON public.music_submission_tracks FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.music_submissions s
      WHERE s.id = submission_id
        AND (
          s.submitted_by = (SELECT auth.uid())
          OR private.hte_has_role(ARRAY['owner'])
        )
    )
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission appeals" ON public.music_submission_appeals;
CREATE POLICY "Submitters and HTE reviewers read submission appeals"
  ON public.music_submission_appeals FOR SELECT TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    OR private.hte_has_role(ARRAY['owner'])
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission activity" ON public.music_submission_activity;
CREATE POLICY "Submitters and HTE reviewers read submission activity"
  ON public.music_submission_activity FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.music_submissions s
      WHERE s.id = submission_id
        AND (
          s.submitted_by = (SELECT auth.uid())
          OR private.hte_has_role(ARRAY['owner'])
        )
    )
  );

-- These buckets are deliberately private. The service-role review function
-- copies files to the existing public catalogue buckets only after approval.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'hte-music-submissions',
  'hte-music-submissions',
  false,
  52428800,
  ARRAY['audio/mpeg','audio/mp3','audio/mp4','audio/x-m4a','audio/aac',
        'audio/wav','audio/x-wav','audio/ogg','audio/flac','audio/x-flac']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'hte-submission-artwork',
  'hte-submission-artwork',
  false,
  10485760,
  ARRAY['image/jpeg','image/png','image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS "Users upload their own private music submission files" ON storage.objects;
-- No direct INSERT policy is granted. Uploads use short-lived, object-scoped
-- signed upload URLs issued by the authenticated create-music-upload-intent function.

DROP POLICY IF EXISTS "Submitters and HTE reviewers read private music submission files" ON storage.objects;
CREATE POLICY "Submitters and HTE reviewers read private music submission files"
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id IN ('hte-music-submissions','hte-submission-artwork')
    AND (
      (storage.foldername(name))[1] = (SELECT auth.uid())::text
      OR private.hte_has_role(ARRAY['owner'])
    )
  );

-- Permit users to clean up only orphaned uploads. Once an object is attached
-- to a submission, the uploader cannot remove or replace it.
CREATE OR REPLACE FUNCTION private.hte_can_delete_unsubmitted_music_object(
  _bucket_id text,
  _object_name text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT
    (storage.foldername(_object_name))[1] = (SELECT auth.uid())::text
    AND CASE
      WHEN _bucket_id = 'hte-music-submissions' THEN NOT EXISTS (
        SELECT 1 FROM public.music_submission_tracks t WHERE t.audio_path = _object_name
      )
      WHEN _bucket_id = 'hte-submission-artwork' THEN NOT EXISTS (
        SELECT 1 FROM public.music_submissions s WHERE s.artwork_path = _object_name
      )
      ELSE false
    END;
$function$;

REVOKE ALL ON FUNCTION private.hte_can_delete_unsubmitted_music_object(text,text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.hte_can_delete_unsubmitted_music_object(text,text)
  TO authenticated;

DROP POLICY IF EXISTS "Users clean up only unsubmitted private music files" ON storage.objects;
CREATE POLICY "Users clean up only unsubmitted private music files"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id IN ('hte-music-submissions','hte-submission-artwork')
    AND private.hte_can_delete_unsubmitted_music_object(bucket_id,name)
  );

-- Only the verified founder can finalize a submission and create public catalogue rows.
CREATE OR REPLACE FUNCTION public.hte_finalize_music_submission(
  _submission_id uuid,
  _reviewer_id uuid,
  _decision text,
  _decision_note text DEFAULT NULL,
  _artwork_url text DEFAULT NULL,
  _published_tracks jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_submission public.music_submissions%ROWTYPE;
  v_release_id uuid;
  v_track jsonb;
  v_track_id uuid;
  v_features text[];
  v_count integer;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM private.user_roles
    WHERE user_id = _reviewer_id AND role = 'owner' AND is_active = true
  ) THEN
    RAISE EXCEPTION 'Only the verified founder can review music submissions'
      USING errcode = '42501';
  END IF;

  IF _decision NOT IN ('approved','rejected','needs_changes','cancelled') THEN
    RAISE EXCEPTION 'Unsupported music submission decision'
      USING errcode = '22023';
  END IF;

  SELECT * INTO v_submission
  FROM public.music_submissions
  WHERE id = _submission_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Music submission not found' USING errcode = 'P0002';
  END IF;

  IF v_submission.status NOT IN ('pending_review','needs_changes') THEN
    RAISE EXCEPTION 'This submission is no longer awaiting review'
      USING errcode = '55000';
  END IF;

  IF _decision IN ('rejected','needs_changes') AND char_length(btrim(coalesce(_decision_note,''))) < 10 THEN
    RAISE EXCEPTION 'Provide a clear review note for this decision'
      USING errcode = '22023';
  END IF;

  IF _decision = 'approved' THEN
    IF coalesce(_artwork_url,'') = '' THEN
      RAISE EXCEPTION 'Approved releases require verified artwork'
        USING errcode = '22023';
    END IF;

    SELECT count(*) INTO v_count
    FROM public.music_submission_tracks
    WHERE submission_id = _submission_id;

    IF v_count < 1 OR jsonb_typeof(_published_tracks) <> 'array'
       OR jsonb_array_length(_published_tracks) <> v_count THEN
      RAISE EXCEPTION 'The approved audio files do not match the submitted track list'
        USING errcode = '22023';
    END IF;

    INSERT INTO public.releases (
      title, cover_url, release_date, is_published, description, release_type, label_name
    )
    VALUES (
      v_submission.release_title,
      _artwork_url,
      current_date,
      true,
      'Approved HTE Universe artist submission.',
      v_submission.release_type,
      v_submission.label_name
    )
    RETURNING id INTO v_release_id;

    FOR v_track IN SELECT value FROM jsonb_array_elements(_published_tracks)
    LOOP
      SELECT coalesce(array_agg(DISTINCT btrim(feature)), ARRAY[]::text[])
      INTO v_features
      FROM unnest(
        v_submission.featured_artists ||
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'featured_artists','[]'::jsonb)))
      ) AS feature_list(feature)
      WHERE char_length(btrim(feature)) > 0;

      INSERT INTO public.tracks (
        title, artist, uploader, release_id, audio_url, cover_url, is_published,
        source_platform, rights_status, download_allowed, download_branding_status, audio_sha256,
        producer_credits, composer_credits, featured_artists, record_label, isrc
      )
      VALUES (
        v_track->>'title',
        v_submission.primary_artist ||
          CASE WHEN cardinality(v_features) > 0
            THEN ' feat. ' || array_to_string(v_features, ', ')
            ELSE '' END,
        'HTE Universe',
        v_release_id,
        v_track->>'audio_url',
        _artwork_url,
        true,
        'direct',
        'owned_or_licensed',
        false,
        'not_applicable',
        v_track->>'audio_sha256',
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'producer_credits','[]'::jsonb))),
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'composer_credits','[]'::jsonb))),
        v_features,
        coalesce(nullif(v_track->>'record_label',''),v_submission.label_name),
        nullif(v_track->>'isrc','')
      )
      RETURNING id INTO v_track_id;

      UPDATE public.music_submission_tracks
      SET published_track_id = v_track_id
      WHERE submission_id = _submission_id
        AND track_number = (v_track->>'track_number')::integer;
    END LOOP;

    UPDATE public.music_submissions
    SET status = 'approved',
        copyright_status = 'cleared',
        decision_note = nullif(btrim(coalesce(_decision_note,'')),''),
        reviewed_by = _reviewer_id,
        reviewed_at = now(),
        published_release_id = v_release_id,
        updated_at = now()
    WHERE id = _submission_id;
  ELSE
    UPDATE public.music_submissions
    SET status = _decision,
        decision_note = nullif(btrim(coalesce(_decision_note,'')),''),
        reviewed_by = _reviewer_id,
        reviewed_at = now(),
        updated_at = now()
    WHERE id = _submission_id;
  END IF;

  INSERT INTO public.music_submission_activity (submission_id,actor_id,event_type,details)
  VALUES (
    _submission_id,
    _reviewer_id,
    CASE WHEN _decision = 'cancelled' THEN 'cancelled' ELSE 'reviewed' END,
    jsonb_build_object('decision',_decision,'note',coalesce(_decision_note,''),'release_id',v_release_id)
  );

  RETURN jsonb_build_object(
    'submission_id',_submission_id,
    'status',_decision,
    'release_id',v_release_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.hte_finalize_music_submission(uuid,uuid,text,text,text,jsonb)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.hte_finalize_music_submission(uuid,uuid,text,text,text,jsonb)
  TO service_role;

COMMENT ON TABLE public.music_submissions IS
  'Private artist music submissions. Pending files remain in private storage until founder approval.';
COMMENT ON COLUMN public.music_submissions.risk_flags IS
  'Deterministic duplicate/spam screening flags for manual founder review; not a legal copyright determination.';
COMMENT ON COLUMN public.music_submissions.promotion_fee_zmw IS
  'The HTE music promotion request fee in ZMW. Uploading and submitting music is free.';

     OR _max_requests < 1 OR _max_requests > 100
     OR _window_seconds < 1 OR _window_seconds > 604800 THEN
    RAISE EXCEPTION 'Invalid music submission rate-limit arguments' USING ERRCODE='22023';
  END IF;

  INSERT INTO private.music_submission_rate_limits AS r
    (action,ip_hash,window_started_at,request_count,updated_at)
  VALUES (_action,_ip_hash,v_now,1,v_now)
  ON CONFLICT (action,ip_hash) DO UPDATE SET
    window_started_at = CASE
      WHEN r.window_started_at <= v_now - make_interval(secs => _window_seconds) THEN v_now
      ELSE r.window_started_at END,
    request_count = CASE
      WHEN r.window_started_at <= v_now - make_interval(secs => _window_seconds) THEN 1
      ELSE r.request_count + 1 END,
    updated_at = v_now
  RETURNING request_count INTO v_count;

  IF v_count = 1 THEN
    DELETE FROM private.music_submission_rate_limits
      WHERE updated_at < v_now - interval '7 days';
  END IF;
  RETURN v_count <= _max_requests;
END;
$function$;
REVOKE ALL ON FUNCTION public.hte_consume_music_submission_rate_limit(text,text,integer,integer) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.hte_consume_music_submission_rate_limit(text,text,integer,integer) TO service_role;

CREATE TABLE IF NOT EXISTS public.music_submission_tracks (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  track_number integer NOT NULL CHECK (track_number BETWEEN 1 AND 30),
  title text NOT NULL CHECK (char_length(btrim(title)) BETWEEN 1 AND 180),
  audio_path text NOT NULL,
  original_file_name text NOT NULL,
  mime_type text NOT NULL,
  file_size_bytes bigint NOT NULL CHECK (file_size_bytes BETWEEN 1 AND 52428800),
  audio_sha256 text NOT NULL CHECK (audio_sha256 ~ '^[a-f0-9]{64}$'),
  producer_credits text[] NOT NULL DEFAULT '{}',
  composer_credits text[] NOT NULL DEFAULT '{}',
  featured_artists text[] NOT NULL DEFAULT '{}',
  record_label text,
  isrc text,
  published_track_id uuid REFERENCES public.tracks(id) ON DELETE SET NULL,
  created_at timestamptz NOT NULL DEFAULT now(),
  UNIQUE (submission_id, track_number),
  UNIQUE (audio_sha256)
);

CREATE TABLE IF NOT EXISTS public.music_submission_appeals (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  user_id uuid NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
  appeal_reason text NOT NULL CHECK (char_length(btrim(appeal_reason)) BETWEEN 20 AND 3000),
  status text NOT NULL DEFAULT 'pending'
    CHECK (status IN ('pending','reopened','upheld')),
  decision_note text,
  reviewed_by uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  reviewed_at timestamptz,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE UNIQUE INDEX IF NOT EXISTS music_submission_one_pending_appeal_idx
  ON public.music_submission_appeals (submission_id)
  WHERE status = 'pending';

CREATE TABLE IF NOT EXISTS public.music_submission_activity (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  submission_id uuid NOT NULL REFERENCES public.music_submissions(id) ON DELETE CASCADE,
  actor_id uuid REFERENCES auth.users(id) ON DELETE SET NULL,
  event_type text NOT NULL CHECK (event_type IN (
    'submitted','reviewed','appealed','appeal_reviewed','promotion_requested','promotion_updated','royalty_terms_confirmed','cancelled'
  )),
  details jsonb NOT NULL DEFAULT '{}'::jsonb,
  created_at timestamptz NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS music_submissions_owner_status_created_idx
  ON public.music_submissions (submitted_by, status, created_at DESC);
CREATE INDEX IF NOT EXISTS music_submissions_review_queue_idx
  ON public.music_submissions (status, risk_score DESC, created_at ASC);
CREATE INDEX IF NOT EXISTS music_submissions_fingerprint_idx
  ON public.music_submissions (metadata_fingerprint);
CREATE INDEX IF NOT EXISTS music_submission_tracks_hash_idx
  ON public.music_submission_tracks (audio_sha256);
CREATE INDEX IF NOT EXISTS music_submission_appeals_user_created_idx
  ON public.music_submission_appeals (user_id, created_at DESC);
CREATE INDEX IF NOT EXISTS music_submission_activity_submission_created_idx
  ON public.music_submission_activity (submission_id, created_at DESC);

ALTER TABLE public.music_submissions ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_tracks ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_appeals ENABLE ROW LEVEL SECURITY;
ALTER TABLE public.music_submission_activity ENABLE ROW LEVEL SECURITY;

REVOKE ALL ON public.music_submissions, public.music_submission_tracks,
  public.music_submission_appeals, public.music_submission_activity FROM PUBLIC, anon;
GRANT SELECT ON public.music_submissions, public.music_submission_tracks,
  public.music_submission_appeals, public.music_submission_activity TO authenticated;

DROP POLICY IF EXISTS "Submitters and HTE reviewers read music submissions" ON public.music_submissions;
CREATE POLICY "Submitters and HTE reviewers read music submissions"
  ON public.music_submissions FOR SELECT TO authenticated
  USING (
    submitted_by = (SELECT auth.uid())
    OR private.hte_has_role(ARRAY['owner'])
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission tracks" ON public.music_submission_tracks;
CREATE POLICY "Submitters and HTE reviewers read submission tracks"
  ON public.music_submission_tracks FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.music_submissions s
      WHERE s.id = submission_id
        AND (
          s.submitted_by = (SELECT auth.uid())
          OR private.hte_has_role(ARRAY['owner'])
        )
    )
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission appeals" ON public.music_submission_appeals;
CREATE POLICY "Submitters and HTE reviewers read submission appeals"
  ON public.music_submission_appeals FOR SELECT TO authenticated
  USING (
    user_id = (SELECT auth.uid())
    OR private.hte_has_role(ARRAY['owner'])
  );

DROP POLICY IF EXISTS "Submitters and HTE reviewers read submission activity" ON public.music_submission_activity;
CREATE POLICY "Submitters and HTE reviewers read submission activity"
  ON public.music_submission_activity FOR SELECT TO authenticated
  USING (
    EXISTS (
      SELECT 1 FROM public.music_submissions s
      WHERE s.id = submission_id
        AND (
          s.submitted_by = (SELECT auth.uid())
          OR private.hte_has_role(ARRAY['owner'])
        )
    )
  );

-- These buckets are deliberately private. The service-role review function
-- copies files to the existing public catalogue buckets only after approval.
INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'hte-music-submissions',
  'hte-music-submissions',
  false,
  52428800,
  ARRAY['audio/mpeg','audio/mp3','audio/mp4','audio/x-m4a','audio/aac',
        'audio/wav','audio/x-wav','audio/ogg','audio/flac','audio/x-flac']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

INSERT INTO storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
VALUES (
  'hte-submission-artwork',
  'hte-submission-artwork',
  false,
  10485760,
  ARRAY['image/jpeg','image/png','image/webp']
)
ON CONFLICT (id) DO UPDATE SET
  public = false,
  file_size_limit = EXCLUDED.file_size_limit,
  allowed_mime_types = EXCLUDED.allowed_mime_types;

DROP POLICY IF EXISTS "Users upload their own private music submission files" ON storage.objects;
-- No direct INSERT policy is granted. Uploads use short-lived, object-scoped
-- signed upload URLs issued by the authenticated create-music-upload-intent function.

DROP POLICY IF EXISTS "Submitters and HTE reviewers read private music submission files" ON storage.objects;
CREATE POLICY "Submitters and HTE reviewers read private music submission files"
  ON storage.objects FOR SELECT TO authenticated
  USING (
    bucket_id IN ('hte-music-submissions','hte-submission-artwork')
    AND (
      (storage.foldername(name))[1] = (SELECT auth.uid())::text
      OR private.hte_has_role(ARRAY['owner'])
    )
  );

-- Permit users to clean up only orphaned uploads. Once an object is attached
-- to a submission, the uploader cannot remove or replace it.
CREATE OR REPLACE FUNCTION private.hte_can_delete_unsubmitted_music_object(
  _bucket_id text,
  _object_name text
)
RETURNS boolean
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO ''
AS $function$
  SELECT
    (storage.foldername(_object_name))[1] = (SELECT auth.uid())::text
    AND CASE
      WHEN _bucket_id = 'hte-music-submissions' THEN NOT EXISTS (
        SELECT 1 FROM public.music_submission_tracks t WHERE t.audio_path = _object_name
      )
      WHEN _bucket_id = 'hte-submission-artwork' THEN NOT EXISTS (
        SELECT 1 FROM public.music_submissions s WHERE s.artwork_path = _object_name
      )
      ELSE false
    END;
$function$;

REVOKE ALL ON FUNCTION private.hte_can_delete_unsubmitted_music_object(text,text)
  FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION private.hte_can_delete_unsubmitted_music_object(text,text)
  TO authenticated;

DROP POLICY IF EXISTS "Users clean up only unsubmitted private music files" ON storage.objects;
CREATE POLICY "Users clean up only unsubmitted private music files"
  ON storage.objects FOR DELETE TO authenticated
  USING (
    bucket_id IN ('hte-music-submissions','hte-submission-artwork')
    AND private.hte_can_delete_unsubmitted_music_object(bucket_id,name)
  );

-- Only the verified founder can finalize a submission and create public catalogue rows.
CREATE OR REPLACE FUNCTION public.hte_finalize_music_submission(
  _submission_id uuid,
  _reviewer_id uuid,
  _decision text,
  _decision_note text DEFAULT NULL,
  _artwork_url text DEFAULT NULL,
  _published_tracks jsonb DEFAULT '[]'::jsonb
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO ''
AS $function$
DECLARE
  v_submission public.music_submissions%ROWTYPE;
  v_release_id uuid;
  v_track jsonb;
  v_track_id uuid;
  v_features text[];
  v_count integer;
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM private.user_roles
    WHERE user_id = _reviewer_id AND role = 'owner' AND is_active = true
  ) THEN
    RAISE EXCEPTION 'Only the verified founder can review music submissions'
      USING errcode = '42501';
  END IF;

  IF _decision NOT IN ('approved','rejected','needs_changes','cancelled') THEN
    RAISE EXCEPTION 'Unsupported music submission decision'
      USING errcode = '22023';
  END IF;

  SELECT * INTO v_submission
  FROM public.music_submissions
  WHERE id = _submission_id
  FOR UPDATE;

  IF NOT FOUND THEN
    RAISE EXCEPTION 'Music submission not found' USING errcode = 'P0002';
  END IF;

  IF v_submission.status NOT IN ('pending_review','needs_changes') THEN
    RAISE EXCEPTION 'This submission is no longer awaiting review'
      USING errcode = '55000';
  END IF;

  IF _decision IN ('rejected','needs_changes') AND char_length(btrim(coalesce(_decision_note,''))) < 10 THEN
    RAISE EXCEPTION 'Provide a clear review note for this decision'
      USING errcode = '22023';
  END IF;

  IF _decision = 'approved' THEN
    IF coalesce(_artwork_url,'') = '' THEN
      RAISE EXCEPTION 'Approved releases require verified artwork'
        USING errcode = '22023';
    END IF;

    SELECT count(*) INTO v_count
    FROM public.music_submission_tracks
    WHERE submission_id = _submission_id;

    IF v_count < 1 OR jsonb_typeof(_published_tracks) <> 'array'
       OR jsonb_array_length(_published_tracks) <> v_count THEN
      RAISE EXCEPTION 'The approved audio files do not match the submitted track list'
        USING errcode = '22023';
    END IF;

    INSERT INTO public.releases (
      title, cover_url, release_date, is_published, description, release_type, label_name
    )
    VALUES (
      v_submission.release_title,
      _artwork_url,
      current_date,
      true,
      'Approved HTE Universe artist submission.',
      v_submission.release_type,
      v_submission.label_name
    )
    RETURNING id INTO v_release_id;

    FOR v_track IN SELECT value FROM jsonb_array_elements(_published_tracks)
    LOOP
      SELECT coalesce(array_agg(DISTINCT btrim(feature)), ARRAY[]::text[])
      INTO v_features
      FROM unnest(
        v_submission.featured_artists ||
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'featured_artists','[]'::jsonb)))
      ) AS feature_list(feature)
      WHERE char_length(btrim(feature)) > 0;

      INSERT INTO public.tracks (
        title, artist, uploader, release_id, audio_url, cover_url, is_published,
        source_platform, rights_status, download_allowed, download_branding_status, audio_sha256,
        producer_credits, composer_credits, featured_artists, record_label, isrc
      )
      VALUES (
        v_track->>'title',
        v_submission.primary_artist ||
          CASE WHEN cardinality(v_features) > 0
            THEN ' feat. ' || array_to_string(v_features, ', ')
            ELSE '' END,
        'HTE Universe',
        v_release_id,
        v_track->>'audio_url',
        _artwork_url,
        true,
        'direct',
        'owned_or_licensed',
        false,
        'not_applicable',
        v_track->>'audio_sha256',
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'producer_credits','[]'::jsonb))),
        ARRAY(SELECT jsonb_array_elements_text(coalesce(v_track->'composer_credits','[]'::jsonb))),
        v_features,
        coalesce(nullif(v_track->>'record_label',''),v_submission.label_name),
        nullif(v_track->>'isrc','')
      )
      RETURNING id INTO v_track_id;

      UPDATE public.music_submission_tracks
      SET published_track_id = v_track_id
      WHERE submission_id = _submission_id
        AND track_number = (v_track->>'track_number')::integer;
    END LOOP;

    UPDATE public.music_submissions
    SET status = 'approved',
        copyright_status = 'cleared',
        decision_note = nullif(btrim(coalesce(_decision_note,'')),''),
        reviewed_by = _reviewer_id,
        reviewed_at = now(),
        published_release_id = v_release_id,
        updated_at = now()
    WHERE id = _submission_id;
  ELSE
    UPDATE public.music_submissions
    SET status = _decision,
        decision_note = nullif(btrim(coalesce(_decision_note,'')),''),
        reviewed_by = _reviewer_id,
        reviewed_at = now(),
        updated_at = now()
    WHERE id = _submission_id;
  END IF;

  INSERT INTO public.music_submission_activity (submission_id,actor_id,event_type,details)
  VALUES (
    _submission_id,
    _reviewer_id,
    CASE WHEN _decision = 'cancelled' THEN 'cancelled' ELSE 'reviewed' END,
    jsonb_build_object('decision',_decision,'note',coalesce(_decision_note,''),'release_id',v_release_id)
  );

  RETURN jsonb_build_object(
    'submission_id',_submission_id,
    'status',_decision,
    'release_id',v_release_id
  );
END;
$function$;

REVOKE ALL ON FUNCTION public.hte_finalize_music_submission(uuid,uuid,text,text,text,jsonb)
  FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.hte_finalize_music_submission(uuid,uuid,text,text,text,jsonb)
  TO service_role;

COMMENT ON TABLE public.music_submissions IS
  'Private artist music submissions. Pending files remain in private storage until founder approval.';
COMMENT ON COLUMN public.music_submissions.risk_flags IS
  'Deterministic duplicate/spam screening flags for manual founder review; not a legal copyright determination.';
COMMENT ON COLUMN public.music_submissions.promotion_fee_zmw IS
  'The HTE music promotion request fee in ZMW. Uploading and submitting music is free.';
