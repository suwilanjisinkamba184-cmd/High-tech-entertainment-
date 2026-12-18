import { useEffect, useState } from 'react';
import { createClient } from '@supabase/supabase-js';
import { slugify } from '../lib/slugify';

type Track = { id:string; title:string; artist?:string|null; cover_url?:string|null; created_at?:string|null };
type Video = { id:string; title:string; artist?:string|null; thumbnail_url?:string|null; published_at?:string|null; created_at?:string|null };
type Props = { base:string };

export default function PublicDiscoveryHighlights({base}:Props) {
  const [tracks,setTracks] = useState<Track[]>([]);
  const [videos,setVideos] = useState<Video[]>([]);
  const [loading,setLoading] = useState(true);
  const [failed,setFailed] = useState(false);

  useEffect(() => {
    let active = true;
    const load = async () => {
      try {
        const config = (window as Window & { HTE_SUPABASE_CONFIG?:{url:string;publishableKey:string} }).HTE_SUPABASE_CONFIG;
        if (!config?.url || !config?.publishableKey) throw new Error('Catalogue unavailable');
        const client = createClient(config.url,config.publishableKey,{auth:{persistSession:false,autoRefreshToken:false,detectSessionInUrl:false}});
        const [trackResult,videoResult] = await Promise.all([
          client.from('tracks').select('id,title,artist,cover_url,created_at').eq('is_published',true).order('created_at',{ascending:false}).limit(3),
          client.from('videos').select('id,title,artist,thumbnail_url,published_at,created_at').eq('is_published',true).order('published_at',{ascending:false,nullsFirst:false}).order('created_at',{ascending:false}).limit(3)
        ]);
        if (trackResult.error) throw trackResult.error;
        if (videoResult.error) throw videoResult.error;
        if (!active) return;
        setTracks(trackResult.data || []);
        setVideos(videoResult.data || []);
      } catch {
        if (active) setFailed(true);
      } finally {
        if (active) setLoading(false);
      }
    };
    void load();
    return () => { active = false; };
  },[]);

  const fallback = base + 'images/brand/hte-universe-official-logo.webp';
  const renderCards = (items:(Track|Video)[],kind:'music'|'video') => {
    if (!items.length) return <p className="hte-discovery-empty">{kind === 'music' ? 'New music releases will appear here.' : 'New videos will appear here.'}</p>;
    return <div className="hte-discovery-grid">
      {items.map((item) => {
        const image = kind === 'music' ? (item as Track).cover_url : (item as Video).thumbnail_url;
        const title = item.title || (kind === 'music' ? 'New release' : 'New video');
        const artist = item.artist || 'HTE Universe';
        const detailPath = kind === 'music'
          ? 'tracks/' + encodeURIComponent(item.id) + '-' + slugify(title,'track') + '/'
          : 'videos/' + encodeURIComponent(item.id) + '-' + slugify(title,'video') + '/';
        return <a className="hte-discovery-card" href={base + detailPath} aria-label={kind === 'music' ? 'Open track page: ' + title : 'Open video page: ' + title} key={item.id}>
          <img src={image || fallback} alt={title + ' artwork'} loading="lazy" decoding="async" onError={(event) => { event.currentTarget.src = fallback; }} />
          <span className="hte-discovery-card-copy">
            <small>{kind === 'music' ? 'Latest music' : 'Latest video'}</small>
            <strong>{title}</strong>
            <em>{artist}</em>
            <b>{kind === 'music' ? 'Explore music ↗' : 'Watch videos ↗'}</b>
          </span>
        </a>;
      })}
    </div>;
  };

  return <section className="section hte-content-discovery" aria-label="Latest music and videos">
    <div className="wrap">
      <div className="hte-discovery-block">
        <div className="section-head">
          <div><div className="eyebrow">Fresh from the catalogue</div><h2>Latest music</h2><p>New published tracks from HTE Universe artists.</p></div>
          <a className="btn ghost" href={base + 'music/'}>Browse all music ↗</a>
        </div>
        {loading ? <div className="hte-discovery-grid"><div className="hte-discovery-skeleton"/><div className="hte-discovery-skeleton"/><div className="hte-discovery-skeleton"/></div> : failed ? <p className="hte-discovery-empty">The latest music list is temporarily unavailable. Browse the music catalogue instead.</p> : renderCards(tracks,'music')}
      </div>
      <div className="hte-discovery-block">
        <div className="section-head">
          <div><div className="eyebrow">Watch and discover</div><h2>Latest videos</h2><p>Fresh published visuals from artists and creators.</p></div>
          <a className="btn ghost" href={base + 'videos/'}>Browse all videos ↗</a>
        </div>
        {loading ? <div className="hte-discovery-grid"><div className="hte-discovery-skeleton"/><div className="hte-discovery-skeleton"/><div className="hte-discovery-skeleton"/></div> : failed ? <p className="hte-discovery-empty">The latest video list is temporarily unavailable. Browse the video library instead.</p> : renderCards(videos,'video')}
      </div>
    </div>
  </section>;
}
