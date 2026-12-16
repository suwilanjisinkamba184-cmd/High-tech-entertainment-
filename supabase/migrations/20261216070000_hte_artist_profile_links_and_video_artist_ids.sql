begin;
alter table public.artists
  add column if not exists youtube_url text,
  add column if not exists spotify_url text;
alter table public.videos add column if not exists artist_id uuid;
do $$
begin
  if not exists (select 1 from pg_constraint where conrelid='public.videos'::regclass and conname='videos_artist_id_fkey') then
    alter table public.videos add constraint videos_artist_id_fkey
      foreign key (artist_id) references public.artists(id) on delete set null;
  end if;
end $$;
do $$
begin
  if not exists (select 1 from pg_constraint where conrelid='public.artists'::regclass and conname='artists_youtube_url_https_check') then
    alter table public.artists add constraint artists_youtube_url_https_check
      check (youtube_url is null or youtube_url ~* '^https://(www\\.)?youtube\\.com/(channel/UC[A-Za-z0-9_-]{20,}|@[^/?#]+|c/[^/?#]+|user/[^/?#]+)([/?#].*)?$');
  end if;
  if not exists (select 1 from pg_constraint where conrelid='public.artists'::regclass and conname='artists_spotify_url_https_check') then
    alter table public.artists add constraint artists_spotify_url_https_check
      check (spotify_url is null or spotify_url ~* '^https://open\\.spotify\\.com/artist/[A-Za-z0-9]+([/?#].*)?$');
  end if;
end $$;
create index if not exists videos_artist_published_idx on public.videos (artist_id, published_at desc) where is_published = true;
create index if not exists tracks_artist_release_idx on public.tracks (artist_id, release_id) where is_published = true;
with video_names as (
  select id, lower(regexp_replace(trim(coalesce(artist, '')), '[^[:alnum:]]', '', 'g')) normalized_name from public.videos
), artist_names as (
  select id, lower(regexp_replace(trim(name), '[^[:alnum:]]', '', 'g')) normalized_name from public.artists where is_published = true
), mapped as (
  select v.id, a.id artist_id, count(*) over (partition by v.id) match_count
  from video_names v join artist_names a on a.normalized_name = case v.normalized_name
    when 'robertozambia' then 'roberto'
    when 'macky2music' then 'macky2'
    when 'shenkyshugah' then 'shenky'
    when 'yomapsyo' then 'yomaps'
    else v.normalized_name end
)
update public.videos target set artist_id=mapped.artist_id
from mapped where target.id=mapped.id and mapped.match_count=1 and target.artist_id is null;
with track_matches as (
  select t.id, a.id artist_id, count(*) over (partition by t.id) match_count
  from public.tracks t join public.artists a
    on lower(regexp_replace(trim(coalesce(t.artist,'')), '[^[:alnum:]]', '', 'g')) =
       lower(regexp_replace(trim(a.name), '[^[:alnum:]]', '', 'g'))
   and a.is_published=true
  where t.artist_id is null
)
update public.tracks target set artist_id=track_matches.artist_id
from track_matches where target.id=track_matches.id and track_matches.match_count=1 and target.artist_id is null;
with artist_channels as (
  select artist_id, min(youtube_channel_id) channel_id
  from public.videos
  where artist_id is not null and youtube_channel_id ~ '^UC[A-Za-z0-9_-]{20,}$'
  group by artist_id having count(distinct youtube_channel_id)=1
)
update public.artists a set youtube_url='https://www.youtube.com/channel/'||c.channel_id
from artist_channels c where a.id=c.artist_id and (a.youtube_url is null or btrim(a.youtube_url)='');
update public.releases
set spotify_url=regexp_replace(spotify_url,'^https://open\\.spotify\\.com/embed/(album|track|playlist)/','https://open.spotify.com/\\1/')
where spotify_url ~* '^https://open\\.spotify\\.com/embed/(album|track|playlist)/[A-Za-z0-9]+';
commit;
