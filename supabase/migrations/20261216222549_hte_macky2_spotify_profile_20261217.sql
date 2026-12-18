begin;
update public.artists
set spotify_url = 'https://open.spotify.com/artist/58hnd9MB3cU3rr8djcNTUb'
where slug = 'macky-2'
  and (spotify_url is null or btrim(spotify_url) = '');
commit;
