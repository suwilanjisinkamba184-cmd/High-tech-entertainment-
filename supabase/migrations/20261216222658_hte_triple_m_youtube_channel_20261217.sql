begin;
update public.artists
set youtube_url = 'https://www.youtube.com/@triplemzambia2508'
where slug = 'triple-m-ft-driemo'
  and (youtube_url is null or btrim(youtube_url) = '');
commit;
