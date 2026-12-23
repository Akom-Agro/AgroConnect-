// Icônes en traits fins (style du design choisi) et illustrations vectorielles.
// 100 % SVG intégré : aucun fichier externe, aucune image à licencier.
import React from 'react';

const P: Record<string,string> = {
  home:'M3 11.5 12 4l9 7.5M5.5 10v9.5h13V10M10 19.5v-5h4v5',
  sprout:'M12 21v-8M12 13c0-4 2.5-6.5 7-6.5 0 4.2-2.7 6.5-7 6.5zM12 15.5c0-3-2-5-6-5 0 3.2 2 5 6 5z',
  cart:'M3 4h2.4l2.2 10.2h9.6l2-7.6H6.3M9.5 19.2h.01M16.5 19.2h.01',
  tender:'M7 17 17 7M9 7h8v8',
  pin:'M12 21s6.5-5.6 6.5-11a6.5 6.5 0 1 0-13 0c0 5.4 6.5 11 6.5 11zM12 12a2.2 2.2 0 1 0 0-4.4 2.2 2.2 0 0 0 0 4.4z',
  cow:'M4 8l2.2 1.6M20 8l-2.2 1.6M7 9.5h10l1 4.5a3 3 0 0 1-3 3.5H9a3 3 0 0 1-3-3.5zM10 14h.01M14 14h.01M5 5.5c1 .5 1.6 1.4 1.8 2.5M19 5.5c-1 .5-1.6 1.4-1.8 2.5',
  coin:'M12 21a9 9 0 1 0 0-18 9 9 0 0 0 0 18zM14.5 9.2c-.5-.8-1.4-1.2-2.5-1.2-1.4 0-2.5.7-2.5 1.8s1 1.6 2.5 2 2.5.9 2.5 2-1.1 1.9-2.5 1.9c-1.2 0-2.2-.5-2.7-1.3M12 6.5V8M12 16v1.5',
  chat:'M5 5h14a1.5 1.5 0 0 1 1.5 1.5v8A1.5 1.5 0 0 1 19 16H10l-4.5 3.5V16H5A1.5 1.5 0 0 1 3.5 14.5v-8A1.5 1.5 0 0 1 5 5z',
  med:'M12 5v14M5 12h14M7 3.5h10A3.5 3.5 0 0 1 20.5 7v10a3.5 3.5 0 0 1-3.5 3.5H7A3.5 3.5 0 0 1 3.5 17V7A3.5 3.5 0 0 1 7 3.5z',
  group:'M9 11a3 3 0 1 0 0-6 3 3 0 0 0 0 6zM3.5 19c.4-3 2.6-4.8 5.5-4.8s5.1 1.8 5.5 4.8M16.5 11a2.5 2.5 0 1 0 0-5M17 14.4c2 .3 3.2 1.8 3.5 4.1',
  box:'M3.5 7.5 12 3l8.5 4.5v9L12 21l-8.5-4.5zM3.5 7.5 12 12l8.5-4.5M12 12v9',
  spark:'M12 3.5l1.9 5.2 5.1 1.9-5.1 1.9L12 17.7l-1.9-5.2L5 10.6l5.1-1.9zM18.5 16l.7 1.8 1.8.7-1.8.7-.7 1.8-.7-1.8-1.8-.7 1.8-.7z',
  cash:'M3.5 7.5h17v9h-17zM12 14.2a2.2 2.2 0 1 0 0-4.4 2.2 2.2 0 0 0 0 4.4zM6.5 10.5h.01M17.5 13.5h.01',
  star:'M12 3.8l2.4 5 5.5.7-4 3.8 1 5.4L12 16.1 7.1 18.7l1-5.4-4-3.8 5.5-.7z',
  scale:'M12 4v16M6.5 20h11M5 8h14M5 8l-2.5 6a3 3 0 0 0 5 0zM19 8l-2.5 6a3 3 0 0 0 5 0z',
  shield:'M12 3.5 19.5 6v5.6c0 4.4-3 7.6-7.5 9-4.5-1.4-7.5-4.6-7.5-9V6z',
  check:'M5 12.5l4.5 4.5L19 7.5',
  bell:'M6 16.5V11a6 6 0 1 1 12 0v5.5l1.5 1.5h-15zM10 20.5a2 2 0 0 0 4 0',
  user:'M12 12a4 4 0 1 0 0-8 4 4 0 0 0 0 8zM4.5 20.5c.6-3.7 3.5-6 7.5-6s6.9 2.3 7.5 6',
  menu:'M4 7h16M4 12h16M4 17h16',
  plus:'M12 5v14M5 12h14',
  arrow:'M5 12h14M13 6l6 6-6 6',
};

// Correspondance entre les anciens emojis de la navigation et les icônes.
const MAP: Record<string,string> = {
  '⌂':'home','🌱':'sprout','🛒':'cart','↗':'tender','📍':'pin','🐄':'cow','💰':'coin','💬':'chat','🩺':'med','🗣':'chat',
  '🤝':'group','📦':'box','✦':'spark','👥':'group','💵':'cash','★':'star','⚖':'scale','🛡':'shield','✓':'check','◔':'bell','✉':'chat','🏢':'group','◯':'user','☰':'menu',
};

export function Ico({k,size=22}:{k:string;size?:number}){
  const name = MAP[k] || (P[k] ? k : '');
  if(!name) return <span aria-hidden="true">{k}</span>;
  return <svg className="ico" width={size} height={size} viewBox="0 0 24 24" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" aria-hidden="true"><path d={P[name]}/></svg>;
}

// Illustrations de catégories d'intrants (remplacent la boîte unique en emoji).
const ART: Record<string,{bg:string;body:React.ReactNode}> = {
  semences:{bg:'#e7f6ec',body:<><rect x="38" y="30" width="44" height="58" rx="8" fill="#fff" stroke="#16a34a" strokeWidth="3"/><path d="M60 78V56M60 60c0-7 4-11 11-11 0 7-4 11-11 11zM60 66c0-5-3-8-9-8 0 5 3 8 9 8z" stroke="#15803d" strokeWidth="3" fill="#bbf7d0" strokeLinecap="round" strokeLinejoin="round"/><rect x="46" y="38" width="28" height="7" rx="3" fill="#16a34a"/></>},
  engrais:{bg:'#fff4de',body:<><path d="M36 40h48l6 46a4 4 0 0 1-4 4H34a4 4 0 0 1-4-4z" fill="#fff" stroke="#f59e0b" strokeWidth="3" strokeLinejoin="round"/><path d="M40 40c2-8 8-12 20-12s18 4 20 12" fill="none" stroke="#f59e0b" strokeWidth="3"/><rect x="44" y="56" width="32" height="18" rx="4" fill="#f59e0b"/><text x="60" y="69" textAnchor="middle" fontSize="11" fontWeight="700" fill="#fff" fontFamily="Poppins,sans-serif">NPK</text></>},
  phytosanitaire:{bg:'#e8f0ff',body:<><path d="M48 34h24v10l6 8v34a5 5 0 0 1-5 5H47a5 5 0 0 1-5-5V52l6-8z" fill="#fff" stroke="#2563eb" strokeWidth="3" strokeLinejoin="round"/><rect x="50" y="26" width="20" height="8" rx="3" fill="#2563eb"/><path d="M42 66h36" stroke="#2563eb" strokeWidth="3"/><path d="M60 72c-3 4-5 6-5 9a5 5 0 0 0 10 0c0-3-2-5-5-9z" fill="#93c5fd"/></>},
  materiel:{bg:'#eef0f3',body:<><path d="M40 84 76 38M70 32l16 12-8 10" fill="none" stroke="#374151" strokeWidth="5" strokeLinecap="round" strokeLinejoin="round"/><circle cx="44" cy="80" r="9" fill="#f59e0b" stroke="#374151" strokeWidth="3"/></>},
  irrigation:{bg:'#e3f4fb',body:<><path d="M30 44h40a10 10 0 0 1 10 10v6" fill="none" stroke="#0284c7" strokeWidth="5" strokeLinecap="round"/><path d="M30 44v-8h-6v24h6z" fill="#0284c7"/><path d="M80 66c-4 6-7 9-7 13a7 7 0 0 0 14 0c0-4-3-7-7-13z" fill="#7dd3fc" stroke="#0284c7" strokeWidth="3"/><path d="M50 62c-2 3-3 5-3 7a3 3 0 0 0 6 0c0-2-1-4-3-7zM62 70c-2 3-3 5-3 7a3 3 0 0 0 6 0c0-2-1-4-3-7z" fill="#7dd3fc"/></>},
};
const ALIAS: Record<string,string> = {semence:'semences',semences:'semences',engrais:'engrais',phytosanitaire:'phytosanitaire',phyto:'phytosanitaire',materiel:'materiel',matériel:'materiel',irrigation:'irrigation'};

export function CategoryArt({category}:{category?:string}){
  const key = ALIAS[String(category||'').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'')] || ALIAS[String(category||'').toLowerCase()] || 'materiel';
  const a = ART[key];
  return <svg className="catart" viewBox="0 0 120 120" role="img" aria-label={String(category||'Intrant')} style={{background:a.bg}}>{a.body}</svg>;
}
