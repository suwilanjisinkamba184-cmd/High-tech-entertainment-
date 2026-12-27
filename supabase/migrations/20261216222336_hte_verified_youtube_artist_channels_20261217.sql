begin;
update public.artists as a
set youtube_url = v.youtube_url
from (values
  ('artist-608d4c6f-a1c9-438b-8497-89fba99a38a7', 'https://www.youtube.com/@4na5wafwanokufwa15'),
  ('brokenhill-emmy', 'https://www.youtube.com/channel/UCEYwo97mOFZC58KRbUW8bhQ'),
  ('dope-boys-bapele', 'https://www.youtube.com/channel/UCV3n9i7Pvi33S8a1aDBylJg'),
  ('drimz-mr-muziq', 'https://www.youtube.com/c/drimzmrmuziq'),
  ('riskey-chimo', 'https://www.youtube.com/@riskeychimo')
) as v(slug, youtube_url)
where a.slug = v.slug
  and (a.youtube_url is null or btrim(a.youtube_url) = '');
commit;
