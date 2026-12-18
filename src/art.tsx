// Illustrations vectorielles de cultures et d'animaux (style plat, palette Duly Agrivia).
// Elles occupent la place des PHOTOS en attendant les vraies photos du promoteur :
// un emplacement affiche la photo si elle existe, sinon cette illustration.
// 100 % SVG intégré : aucun fichier externe, aucun droit d'auteur à gérer.
import React from 'react';

type Art = { bg: string; body: React.ReactNode };
const SHADOW = <ellipse cx="60" cy="97" rx="30" ry="5" fill="#000" opacity=".10"/>;
// Sol de champ : colline et sillons, commun à toutes les cultures
const GROUND = <><path d="M0 98 Q60 84 120 98 V120 H0z" fill="#16a34a" opacity=".16"/><path d="M0 106 Q60 94 120 106M0 113 Q60 102 120 113" stroke="#15803d" strokeWidth="1.4" fill="none" opacity=".22"/></>;
const LEAF = (d: string, f = '#22c55e') => <path d={d} fill={f}/>;

const CROPS: Record<string, Art> = {
  tomate: { bg:'#fee2e2', body:<><circle cx="60" cy="62" r="29" fill="#ef4444"/><ellipse cx="49" cy="51" rx="9" ry="5" fill="#fca5a5" transform="rotate(-30 49 51)"/>{LEAF('M60 34l-12 7 7 2-5 8 10-5 10 5-5-8 7-2z','#16a34a')}<rect x="58" y="26" width="4" height="10" rx="2" fill="#15803d"/></> },
  mais: { bg:'#fef9c3', body:<>{LEAF('M60 96C36 88 32 58 44 32c6 22 12 44 16 64z','#16a34a')}{LEAF('M60 96c24-8 28-38 16-64-6 22-12 44-16 64z','#22c55e')}<rect x="48" y="24" width="24" height="64" rx="12" fill="#fbbf24"/><path d="M54 28v58M60 26v62M66 28v58M48 44h24M48 58h24M48 72h24" stroke="#f59e0b" strokeWidth="1.6" opacity=".7"/></> },
  plantain: { bg:'#fef3c7', body:<><path d="M24 52C26 82 58 98 94 80 70 86 46 76 38 46z" fill="#facc15" stroke="#ca8a04" strokeWidth="1.5" strokeLinejoin="round"/><path d="M30 38C32 68 64 84 98 66 74 72 52 62 44 32z" fill="#fde047" stroke="#ca8a04" strokeWidth="1.5" strokeLinejoin="round"/><path d="M38 26C40 54 70 68 100 52 78 58 58 48 50 20z" fill="#facc15" stroke="#ca8a04" strokeWidth="1.5" strokeLinejoin="round"/><rect x="36" y="14" width="14" height="12" rx="4" fill="#65a30d"/></> },
  cacao: { bg:'#ffedd5', body:<><ellipse cx="60" cy="58" rx="22" ry="36" fill="#d97706" transform="rotate(-22 60 58)"/><g stroke="#92400e" strokeWidth="2" fill="none" transform="rotate(-22 60 58)"><path d="M60 22v72M48 28C42 50 42 66 48 88M72 28c6 22 6 38 0 60"/></g><ellipse cx="54" cy="44" rx="6" ry="14" fill="#fbbf24" opacity=".5" transform="rotate(-22 54 44)"/><rect x="66" y="16" width="5" height="10" rx="2" fill="#78350f"/></> },
  cafe: { bg:'#fce7f3', body:<><path d="M24 78C50 70 74 50 98 30" stroke="#78350f" strokeWidth="4" fill="none" strokeLinecap="round"/><ellipse cx="42" cy="58" rx="16" ry="8" fill="#16a34a" transform="rotate(-30 42 58)"/><ellipse cx="78" cy="42" rx="16" ry="8" fill="#22c55e" transform="rotate(-35 78 42)"/><circle cx="54" cy="76" r="8" fill="#dc2626"/><circle cx="68" cy="68" r="8" fill="#ef4444"/><circle cx="62" cy="82" r="8" fill="#b91c1c"/><circle cx="82" cy="58" r="7" fill="#dc2626"/></> },
  legumes: { bg:'#dcfce7', body:<><circle cx="60" cy="62" r="32" fill="#4ade80"/><circle cx="60" cy="62" r="24" fill="#22c55e"/><circle cx="60" cy="62" r="15" fill="#86efac"/><path d="M60 32v60M32 62h56M40 42c10 8 30 8 40 0M40 82c10-8 30-8 40 0" stroke="#15803d" strokeWidth="1.6" fill="none" opacity=".5"/></> },
  piment: { bg:'#fee2e2', body:<><path d="M40 38C72 34 96 58 90 94 76 78 58 66 36 58z" fill="#dc2626"/><path d="M44 42C66 42 84 58 84 80" stroke="#f87171" strokeWidth="3" fill="none" strokeLinecap="round" opacity=".7"/><path d="M36 58c-2-10 0-16 6-22" stroke="#15803d" strokeWidth="5" fill="none" strokeLinecap="round"/>{LEAF('M30 40c4-10 12-12 18-8-2 8-10 12-18 8z','#16a34a')}</> },
  pasteque: { bg:'#ffe4e6', body:<><path d="M20 54A40 40 0 0 0 100 54z" fill="#15803d"/><path d="M25 54A35 35 0 0 0 95 54z" fill="#fef9c3"/><path d="M29 54A31 31 0 0 0 91 54z" fill="#f43f5e"/>{[[44,66],[60,72],[76,66],[52,80],[68,80]].map(([x,y],i)=><ellipse key={i} cx={x} cy={y} rx="2.4" ry="4" fill="#111827"/>)}</> },
  avocat: { bg:'#ecfccb', body:<><path d="M60 22C74 22 80 42 88 58 98 82 82 98 60 98 38 98 22 82 32 58 40 42 46 22 60 22z" fill="#166534"/><path d="M60 32C70 32 74 48 80 60 88 78 76 90 60 90 44 90 32 78 40 60 46 48 50 32 60 32z" fill="#bef264"/><circle cx="60" cy="70" r="13" fill="#92400e"/><ellipse cx="55" cy="65" rx="4" ry="3" fill="#b45309"/></> },
  manioc: { bg:'#fef3c7', body:<><path d="M22 84C38 72 68 42 94 28c4 12-4 30-22 44C56 84 38 92 22 84z" fill="#a16207"/><path d="M30 80C48 70 72 50 90 36" stroke="#ca8a04" strokeWidth="2" fill="none" opacity=".6"/><ellipse cx="92" cy="32" rx="7" ry="5" fill="#fef3c7" transform="rotate(-35 92 32)"/>{LEAF('M92 26c6-12 16-14 22-10-4 10-14 14-22 10z','#16a34a')}</> },
  tubercule: { bg:'#ffedd5', body:<><ellipse cx="58" cy="64" rx="34" ry="24" fill="#b45309" transform="rotate(-18 58 64)"/><ellipse cx="82" cy="52" rx="9" ry="7" fill="#fde68a" transform="rotate(-18 82 52)"/>{[[44,66],[60,60],[52,76],[70,70],[38,56]].map(([x,y],i)=><circle key={i} cx={x} cy={y} r="2" fill="#78350f"/>)}</> },
  pdt: { bg:'#fef3c7', body:<><path d="M30 62C28 40 54 30 78 38c18 6 20 28 12 42-10 18-40 20-50 6-6-8-10-14-10-24z" fill="#d6a45f"/>{[[46,54],[66,48],[58,68],[78,62],[44,72]].map(([x,y],i)=><circle key={i} cx={x} cy={y} r="2.2" fill="#a16207"/>)}</> },
  legumineuse: { bg:'#ecfccb', body:<><path d="M20 76C30 40 76 24 100 36 92 70 52 94 20 76z" fill="#86efac" stroke="#16a34a" strokeWidth="2.5" strokeLinejoin="round"/>{[[42,62],[56,54],[70,48],[82,44]].map(([x,y],i)=><circle key={i} cx={x} cy={y} r="7" fill="#22c55e" stroke="#15803d" strokeWidth="1.5"/>)}<path d="M100 36c6-6 10-6 14-4" stroke="#15803d" strokeWidth="3" fill="none" strokeLinecap="round"/></> },
  ananas: { bg:'#fef9c3', body:<><ellipse cx="60" cy="68" rx="24" ry="30" fill="#f59e0b"/><path d="M42 54l36 28M54 40l24 18M42 70l22 18M78 54L46 84M66 40L42 62" stroke="#b45309" strokeWidth="1.8" opacity=".55"/>{LEAF('M60 38C50 28 44 20 46 10c8 6 12 14 14 20 2-6 6-14 14-20 2 10-4 18-14 28z','#16a34a')}{LEAF('M60 38c-12-4-22-2-28 6 10 2 20 0 28-6zM60 38c12-4 22-2 28 6-10 2-20 0-28-6z','#22c55e')}</> },
  mangue: { bg:'#ffedd5', body:<><path d="M30 62C30 38 56 28 78 40c14 8 16 30 6 46-12 18-48 16-54-24z" fill="#fb923c"/><path d="M66 36c14 4 22 20 14 40-6 10-16 14-24 14 22-8 26-38 10-54z" fill="#facc15" opacity=".8"/>{LEAF('M62 32c6-10 16-12 22-8-4 8-14 12-22 8z','#16a34a')}</> },
  oignon: { bg:'#f3e8ff', body:<><path d="M60 26C64 38 88 46 88 68c0 18-12 28-28 28S32 86 32 68c0-22 24-30 28-42z" fill="#c084fc"/><path d="M60 30c-6 18-10 40-6 64M60 30c6 18 10 40 6 64M46 40c-6 14-8 34-2 52M74 40c6 14 8 34 2 52" stroke="#9333ea" strokeWidth="1.6" fill="none" opacity=".5"/><path d="M60 26c-2-6 0-10 4-14" stroke="#16a34a" strokeWidth="4" fill="none" strokeLinecap="round"/></> },
  carotte: { bg:'#ffedd5', body:<><path d="M42 40C60 34 80 40 78 52L62 96C58 100 52 96 50 90z" fill="#f97316" transform="rotate(18 60 66)"/><path d="M52 56h14M54 70h12M56 84h8" stroke="#c2410c" strokeWidth="2" strokeLinecap="round" opacity=".6" transform="rotate(18 60 66)"/>{LEAF('M52 34c-8-10-6-20 0-24 4 8 4 16 0 24z','#16a34a')}{LEAF('M60 32c0-12 6-20 14-22 0 10-4 18-14 22z','#22c55e')}</> },
  palmier: { bg:'#e0f2fe', body:<><path d="M58 98C56 76 60 56 64 38" stroke="#92400e" strokeWidth="6" fill="none" strokeLinecap="round"/><g fill="none" stroke="#16a34a" strokeWidth="5" strokeLinecap="round"><path d="M64 38C50 30 36 32 26 42"/><path d="M64 38C78 30 92 32 100 44"/><path d="M64 38C54 22 44 18 34 20"/><path d="M64 38C74 22 86 18 96 22"/><path d="M64 38C64 26 64 20 66 12"/></g><circle cx="60" cy="42" r="4.5" fill="#f97316"/><circle cx="68" cy="44" r="4.5" fill="#ea580c"/></> },
  agrume: { bg:'#ffedd5', body:<><circle cx="60" cy="62" r="30" fill="#fb923c"/><ellipse cx="50" cy="50" rx="9" ry="5" fill="#fdba74" transform="rotate(-30 50 50)"/>{LEAF('M60 34c6-10 16-12 24-6-6 8-16 10-24 6z','#16a34a')}</> },
  aubergine: { bg:'#ede9fe', body:<><path d="M36 52C34 40 48 36 58 42c18 10 34 32 28 48-4 8-14 8-26-2-10-8-22-22-24-36z" fill="#7c3aed" transform="rotate(10 60 64)"/><ellipse cx="50" cy="56" rx="4" ry="9" fill="#a78bfa" opacity=".6" transform="rotate(-30 50 56)"/>{LEAF('M32 44l10-8 6 8-6 6z','#15803d')}</> },
  concombre: { bg:'#dcfce7', body:<><rect x="22" y="48" width="76" height="28" rx="14" fill="#16a34a" transform="rotate(-24 60 62)"/>{[[40,66],[56,58],[72,50],[48,56],[66,68]].map(([x,y],i)=><circle key={i} cx={x} cy={y} r="1.8" fill="#bbf7d0"/>)}</> },
  pousse: { bg:'#dcfce7', body:<><path d="M60 92V54" stroke="#15803d" strokeWidth="5" strokeLinecap="round"/>{LEAF('M60 58C60 38 76 28 94 30 94 50 80 60 60 58z','#22c55e')}{LEAF('M60 70C60 54 48 46 30 48 30 64 42 74 60 70z','#16a34a')}<ellipse cx="60" cy="94" rx="24" ry="7" fill="#92400e" opacity=".75"/></> },
};

const ANIMALS: Record<string, Art> = {
  bovin: { bg:'#fef3c7', body:<><path d="M30 44c-10-2-14-12-10-18 8 0 14 6 16 12M90 44c10-2 14-12 10-18-8 0-14 6-16 12" stroke="#78350f" strokeWidth="4" fill="none" strokeLinecap="round"/><ellipse cx="28" cy="54" rx="9" ry="6" fill="#d6a45f"/><ellipse cx="92" cy="54" rx="9" ry="6" fill="#d6a45f"/><rect x="34" y="34" width="52" height="52" rx="22" fill="#f5f5f4"/><path d="M34 52c0-12 10-18 24-18-8 10-6 18-12 26z" fill="#57534e"/><rect x="40" y="62" width="40" height="26" rx="13" fill="#fda4af"/><circle cx="52" cy="74" r="2.6" fill="#9f1239"/><circle cx="68" cy="74" r="2.6" fill="#9f1239"/><circle cx="48" cy="52" r="3" fill="#111827"/><circle cx="72" cy="52" r="3" fill="#111827"/></> },
  volaille: { bg:'#ffedd5', body:<><ellipse cx="58" cy="68" rx="30" ry="24" fill="#fafaf9"/><path d="M82 52c10-2 16 4 14 12-8 0-14-4-14-12z" fill="#fafaf9"/><circle cx="84" cy="46" r="13" fill="#fafaf9"/><path d="M80 34c0-6 6-8 8-4 2-4 8-2 6 4z" fill="#dc2626"/><path d="M96 46l10 4-10 4z" fill="#f59e0b"/><circle cx="87" cy="44" r="2.4" fill="#111827"/><path d="M82 58c0 6 2 8 4 8" stroke="#dc2626" strokeWidth="5" strokeLinecap="round"/><path d="M36 66c8 8 22 10 30 2" fill="#e7e5e4"/><path d="M50 92v8M62 92v8" stroke="#f59e0b" strokeWidth="3" strokeLinecap="round"/></> },
  caprin: { bg:'#e7e5e4', body:<><path d="M42 36c-6-12-2-22 6-26 0 10 2 18 6 24M78 36c6-12 2-22-6-26 0 10-2 18-6 24" stroke="#78716c" strokeWidth="4" fill="none" strokeLinecap="round"/><ellipse cx="34" cy="52" rx="12" ry="6" fill="#a8a29e" transform="rotate(20 34 52)"/><ellipse cx="86" cy="52" rx="12" ry="6" fill="#a8a29e" transform="rotate(-20 86 52)"/><path d="M40 40c0-6 40-6 40 0 0 20-6 40-20 44-14-4-20-24-20-44z" fill="#d6d3d1"/><ellipse cx="60" cy="72" rx="12" ry="8" fill="#fda4af"/><path d="M56 84c0 8 2 12 4 14 2-2 4-6 4-14" fill="#f5f5f4"/><circle cx="50" cy="54" r="3" fill="#111827"/><circle cx="70" cy="54" r="3" fill="#111827"/></> },
  porcin: { bg:'#fce7f3', body:<><path d="M32 44c-8-2-10-14-4-20 8 0 14 8 14 14zM88 44c8-2 10-14 4-20-8 0-14 8-14 14z" fill="#f9a8d4"/><circle cx="60" cy="60" r="32" fill="#fbcfe8"/><ellipse cx="60" cy="70" rx="16" ry="12" fill="#f472b6"/><circle cx="54" cy="70" r="3" fill="#9d174d"/><circle cx="66" cy="70" r="3" fill="#9d174d"/><circle cx="46" cy="52" r="3.2" fill="#111827"/><circle cx="74" cy="52" r="3.2" fill="#111827"/></> },
  poisson: { bg:'#e0f2fe', body:<><path d="M86 60l22-18v36z" fill="#0284c7"/><ellipse cx="54" cy="60" rx="38" ry="22" fill="#38bdf8"/><path d="M28 56c14-6 34-4 48 4" stroke="#bae6fd" strokeWidth="3" fill="none" strokeLinecap="round" opacity=".8"/><path d="M54 40c4-8 12-10 18-8-2 6-8 10-14 12z" fill="#0284c7"/><circle cx="34" cy="55" r="4" fill="#fff"/><circle cx="33" cy="55" r="2" fill="#111827"/><path d="M14 90c8-4 14 4 22 0s14 4 22 0 14 4 22 0" stroke="#7dd3fc" strokeWidth="2.5" fill="none" strokeLinecap="round"/></> },
  ovin: { bg:'#f1f5f9', body:<>{[[40,52],[60,44],[80,52],[34,70],[86,70],[50,80],[72,80],[60,62]].map(([x,y],i)=><circle key={i} cx={x} cy={y} r="17" fill="#f8fafc" stroke="#e2e8f0" strokeWidth="1.5"/>)}<ellipse cx="60" cy="68" rx="17" ry="20" fill="#44403c"/><circle cx="53" cy="64" r="2.6" fill="#fff"/><circle cx="67" cy="64" r="2.6" fill="#fff"/><ellipse cx="60" cy="76" rx="6" ry="4" fill="#a8a29e"/></> },
  lapin: { bg:'#fae8ff', body:<><ellipse cx="46" cy="30" rx="8" ry="24" fill="#f5f5f4" stroke="#e7e5e4" strokeWidth="1.5"/><ellipse cx="46" cy="32" rx="3.6" ry="16" fill="#f9a8d4"/><ellipse cx="74" cy="30" rx="8" ry="24" fill="#f5f5f4" stroke="#e7e5e4" strokeWidth="1.5"/><ellipse cx="74" cy="32" rx="3.6" ry="16" fill="#f9a8d4"/><circle cx="60" cy="68" r="28" fill="#fafaf9"/><ellipse cx="60" cy="76" rx="6" ry="4.5" fill="#f472b6"/><circle cx="49" cy="64" r="3.2" fill="#111827"/><circle cx="71" cy="64" r="3.2" fill="#111827"/><path d="M60 80v4M54 86c3 2 9 2 12 0" stroke="#9d174d" strokeWidth="2" fill="none" strokeLinecap="round"/></> },
};

const norm = (s: string) => String(s||'').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g,'');
const CROP_KEYS: [RegExp,string][] = [
  [/pomme de terre/,'pdt'],[/tomate/,'tomate'],[/mais/,'mais'],[/plantain|banane/,'plantain'],[/cacao/,'cacao'],[/cafe|robusta|arabica/,'cafe'],
  [/piment|poivron|poivre/,'piment'],[/pasteque|melon/,'pasteque'],[/avocat/,'avocat'],[/manioc/,'manioc'],
  [/igname|patate|taro|macabo|gingembre|curcuma|tubercule/,'tubercule'],[/haricot|arachide|niebe|soja|pois|lentille|voandzou/,'legumineuse'],
  [/ananas/,'ananas'],[/papaye|mangue|goyave|fruit|corossol|mangoustan|ramboutan|jacquier|grenade|dattier/,'mangue'],
  [/oignon|echalote|ail\b/,'oignon'],[/carotte|betterave|navet|radis/,'carotte'],[/palmier|palme|cocotier|raphia|bambou|elaeis/,'palmier'],
  [/orange|citron|mandarine|pamplemousse|agrume|lime/,'agrume'],[/aubergine/,'aubergine'],[/concombre|courgette|courge|calebasse|chayot|margose|luffa/,'concombre'],
  [/legume|laitue|salade|chou|epinard|gombo|celeri|persil|basilic|menthe|amarante|oseille|baselle|blette|roquette|folon|corete|celosie|poireau/,'legumes'],
];
const ANIMAL_KEYS: [RegExp,string][] = [
  [/bovin|boeuf|vache|taureau/,'bovin'],[/volaille|poulet|poule|canard|dinde|pintade|oie|caille/,'volaille'],[/caprin|chevre|bouc/,'caprin'],
  [/porc|cochon/,'porcin'],[/aqua|poisson|tilapia|silure|clarias|carpe/,'poisson'],[/ovin|mouton|brebis/,'ovin'],[/lapin|cobaye|cunicul/,'lapin'],
];
export function artKey(name?: string|null, livestock = false): string {
  const n = norm(name||''); for (const [re,k] of (livestock?ANIMAL_KEYS:CROP_KEYS)) if (re.test(n)) return k;
  return livestock ? 'bovin' : 'pousse';
}

// ---- Photos choisies par l'administrateur (table app_images, dépôt public « app-images ») ----
// Un emplacement = « crop:<nom de culture normalisé> » (précis) ou « group:<famille d'illustration> ».
export const slotNorm = (s: string) => norm(s).replace(/[^a-z0-9 _-]/g,'').trim().slice(0,60);
type Imgs = { urls: Record<string,string>; reload: () => void };
const ImgCtx = React.createContext<Imgs>({ urls:{}, reload:()=>{} });
export const useAppImages = () => React.useContext(ImgCtx);
export function AppImagesProvider({db, children}:{db:any; children:React.ReactNode}){
  const [urls,setUrls] = React.useState<Record<string,string>>({});
  const load = React.useCallback(async()=>{
    if(!db) return;
    try{
      const {data,error} = await db.from('app_images').select('slot_key,storage_path').limit(500);
      if(error||!data) return; // échec silencieux : on garde les illustrations
      const m: Record<string,string> = {};
      for(const r of data as any[]){ if(r?.slot_key&&r?.storage_path) m[r.slot_key] = db.storage.from('app-images').getPublicUrl(r.storage_path).data.publicUrl; }
      setUrls(m);
    }catch{ /* illustrations par défaut */ }
  },[db]);
  React.useEffect(()=>{ load(); },[load]);
  const v = React.useMemo(()=>({urls,reload:load}),[urls,load]);
  return <ImgCtx.Provider value={v}>{children}</ImgCtx.Provider>;
}

// Un visuel : photo choisie (précise, puis famille) sinon illustration.
// `slot` force la consultation d'un seul emplacement (aperçu dans l'écran d'administration).
export function ArtPic({name, livestock=false, photo, slot}:{name?:string|null; livestock?:boolean; photo?:string|null; slot?:string}){
  const {urls} = useAppImages();
  const key = artKey(name, livestock); const a = (livestock?ANIMALS:CROPS)[key] || CROPS.pousse;
  const found = photo || (slot ? urls[slot] : ((name ? urls['crop:'+slotNorm(name)] : undefined) || urls['group:'+key]));
  if (found) return <img className="artphoto" src={found} alt={name||''} loading="lazy"/>;
  return <svg className="artsvg" viewBox="0 0 120 120" role="img" aria-label={name||'Culture'} preserveAspectRatio="xMidYMid slice" style={{background:a.bg}}><rect width="120" height="120" fill={a.bg}/>{GROUND}{SHADOW}{a.body}</svg>;
}

// Familles modifiables dans l'écran d'administration.
export const ART_GROUPS: {key:string; label:string; sample:string; livestock:boolean}[] = [
  ...([['tomate','Tomate','Tomate'],['mais','Maïs','Maïs'],['plantain','Plantain / banane','Plantain'],['cacao','Cacao','Cacao'],['cafe','Café','Café'],
  ['legumes','Légumes feuilles (gombo, laitue, chou…)','Gombo'],['piment','Piment / poivron','Piment'],['pasteque','Pastèque / melon','Pastèque'],['avocat','Avocat','Avocat'],
  ['manioc','Manioc','Manioc'],['tubercule','Igname / patate / taro','Igname'],['pdt','Pomme de terre','Pomme de terre'],['legumineuse','Haricot / arachide / niébé','Haricot'],
  ['ananas','Ananas','Ananas'],['mangue','Mangue / papaye / fruits','Mangue'],['oignon','Oignon / ail','Oignon'],['carotte','Carotte / racines','Carotte'],
  ['palmier','Palmier / cocotier','Palmier'],['agrume','Agrumes','Orange'],['aubergine','Aubergine','Aubergine'],['concombre','Concombre / courge','Concombre'],
  ['pousse','Autres cultures (image par défaut)','Autre']] as [string,string,string][]).map(([key,label,sample])=>({key,label,sample,livestock:false})),
  ...([['bovin','Bovins','Bovins'],['volaille','Volaille','Volaille'],['caprin','Caprins','Caprins'],['porcin','Porcins','Porcins'],['poisson','Aquaculture / poisson','Aquaculture'],['ovin','Ovins','Ovins'],['lapin','Lapins','Lapin']] as [string,string,string][]).map(([key,label,sample])=>({key,label,sample,livestock:true})),
];

// Remplace les anciennes tables d'emojis : chaque lecture cropEmoji[nom] / livestockEmoji[nom]
// renvoie maintenant une illustration (ou la photo choisie, une fois branchée).
export const cropEmoji = new Proxy({} as Record<string, React.ReactNode>, { get: (_t, k) => <ArtPic name={String(k)}/> });
export const livestockEmoji = new Proxy({} as Record<string, React.ReactNode>, { get: (_t, k) => <ArtPic name={String(k)} livestock/> });
export const ART_KEYS = { crops: Object.keys(CROPS), animals: Object.keys(ANIMALS) };
