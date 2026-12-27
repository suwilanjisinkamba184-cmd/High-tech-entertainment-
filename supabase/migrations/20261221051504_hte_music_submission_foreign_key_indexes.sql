-- Cover foreign-key lookups introduced by private artist submissions.
CREATE INDEX IF NOT EXISTS music_submission_activity_actor_idx
  ON public.music_submission_activity (actor_id);
CREATE INDEX IF NOT EXISTS music_submission_appeals_reviewed_by_idx
  ON public.music_submission_appeals (reviewed_by);
CREATE INDEX IF NOT EXISTS music_submission_tracks_published_track_idx
  ON public.music_submission_tracks (published_track_id);
CREATE INDEX IF NOT EXISTS music_submissions_published_release_idx
  ON public.music_submissions (published_release_id);
CREATE INDEX IF NOT EXISTS music_submissions_reviewed_by_idx
  ON public.music_submissions (reviewed_by);
