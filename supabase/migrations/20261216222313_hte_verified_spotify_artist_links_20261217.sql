begin;
update public.artists as a
set spotify_url = v.spotify_url
from (values
  ('chef-187', 'https://open.spotify.com/artist/26fSO7cYQ1Txtb8xNi8byv'),
  ('chile-one-mr-zambia', 'https://open.spotify.com/artist/5odhOPSmoW63rQQ40qPKp2'),
  ('yo-maps', 'https://open.spotify.com/artist/6ctMiUYEAd4cy0CaH355Hk'),
  ('slapdee', 'https://open.spotify.com/artist/2LPkXn6qkjU2w6djSluOko'),
  ('triple-m-ft-driemo', 'https://open.spotify.com/artist/2rtXAAlmUadQoZk7iXi4Fe'),
  ('way-dee', 'https://open.spotify.com/artist/6OOsaAetzuM174u6vi7Lf3'),
  ('l-junior-zm', 'https://open.spotify.com/artist/15MbaDwHuXAtvQCyscJA0H'),
  ('ace-trap', 'https://open.spotify.com/artist/4sZEvqaXRGNTsSB8aJ8bvA'),
  ('briness-aka-spoon-mwaba', 'https://open.spotify.com/artist/1QN18pr0f2qeOnyqHlbRWB'),
  ('brokenhill-emmy', 'https://open.spotify.com/artist/72QZEE8kGmEUiOEnG5k0UQ'),
  ('drimz-mr-muziq', 'https://open.spotify.com/artist/226iSW6CcS2fPJcclnrU8D'),
  ('dope-boys-bapele', 'https://open.spotify.com/artist/7hlxGtqTyEluxliaCRQ6SL'),
  ('riskey-chimo', 'https://open.spotify.com/artist/5hV5gvaX0LdEC44HOTbulG'),
  ('roberto', 'https://open.spotify.com/artist/0t8NlZqAvwg7B5h9abux6l'),
  ('shenky', 'https://open.spotify.com/artist/2PXo65tz0w74MMBGWNl5CD'),
  ('vinchenzo-m-bale', 'https://open.spotify.com/artist/7FXacsrvUGy62sfNbVWMC1')
) as v(slug, spotify_url)
where a.slug = v.slug
  and (a.spotify_url is null or btrim(a.spotify_url) = '');
commit;
