// Administration → « Images de l'application » : l'administrateur choisit quelle PHOTO remplace
// quelle illustration (par famille de cultures/animaux, ou pour une culture précise).
// Droits : lecture publique, écriture réservée aux administrateurs (règles côté base, voir v4_10).
import React, { useEffect, useState } from 'react';
import { ArtPic, ART_GROUPS, slotNorm, useAppImages } from './art';
import { compressImage } from './photos';

const BUCKET = 'app-images';
const MAX_INPUT = 15 * 1024 * 1024; // photo brute de téléphone : 15 Mo max avant compression

export function AdminImages({db}:{db:any}){
  const {urls, reload} = useAppImages();
  const [paths,setPaths] = useState<Record<string,string>>({});
  const [busy,setBusy] = useState<string>('');
  const [msg,setMsg] = useState<{ok:boolean;text:string}|null>(null);
  const [crops,setCrops] = useState<string[]>([]);
  const [pick,setPick] = useState('');
  const [open,setOpen] = useState(false);

  async function loadPaths(){
    const {data} = await db.from('app_images').select('slot_key,storage_path').limit(500);
    const m: Record<string,string> = {}; for(const r of (data||[]) as any[]) m[r.slot_key]=r.storage_path; setPaths(m);
  }
  useEffect(()=>{ if(!open) return; loadPaths(); (async()=>{
    const {data} = await db.from('crops').select('name').order('name').limit(500);
    setCrops(Array.from(new Set(((data||[]) as any[]).map(x=>String(x.name)))));
  })(); },[open]);

  async function upload(slot:string, file?: File|null){
    if(!file) return;
    setMsg(null);
    if(!/^image\/(jpeg|png|webp)$/.test(file.type)){ setMsg({ok:false,text:'Choisissez une image JPEG, PNG ou WebP.'}); return; }
    if(file.size>MAX_INPUT){ setMsg({ok:false,text:'Photo trop lourde (15 Mo maximum).'}); return; }
    if(!/^(group|crop):[a-z0-9 _-]{1,60}$/.test(slot)){ setMsg({ok:false,text:'Emplacement invalide.'}); return; }
    setBusy(slot);
    try{
      const blob = await compressImage(file,1280,0.8);
      const path = `slots/${slot.replace(/[^a-z0-9]+/g,'-')}-${Date.now()}.jpg`;
      const up = await db.storage.from(BUCKET).upload(path, blob, {contentType:'image/jpeg', upsert:false});
      if(up.error) throw new Error(up.error.message);
      const old = paths[slot];
      const row = await db.from('app_images').upsert({slot_key:slot, storage_path:path, updated_at:new Date().toISOString()}, {onConflict:'slot_key'});
      if(row.error){ await db.storage.from(BUCKET).remove([path]); throw new Error(row.error.message); }
      if(old && old!==path) await db.storage.from(BUCKET).remove([old]); // ménage de l'ancienne photo
      await loadPaths(); reload();
      setMsg({ok:true,text:'Photo enregistrée. Elle remplace l’illustration partout dans l’application.'});
    }catch(e:any){ setMsg({ok:false,text:'Échec : '+(e?.message||'erreur inconnue')+' (réservé aux administrateurs).'}); }
    finally{ setBusy(''); }
  }

  async function restore(slot:string){
    if(!window.confirm('Rétablir l’illustration pour cet emplacement ? La photo sera supprimée.')) return;
    setBusy(slot); setMsg(null);
    try{
      const old = paths[slot];
      const del = await db.from('app_images').delete().eq('slot_key',slot);
      if(del.error) throw new Error(del.error.message);
      if(old) await db.storage.from(BUCKET).remove([old]);
      await loadPaths(); reload();
      setMsg({ok:true,text:'Illustration rétablie.'});
    }catch(e:any){ setMsg({ok:false,text:'Échec : '+(e?.message||'erreur inconnue')}); }
    finally{ setBusy(''); }
  }

  const cropSlots = Object.keys(paths).filter(k=>k.startsWith('crop:')).sort();
  const Row = ({slot,label,sample,livestock}:{slot:string;label:string;sample:string;livestock:boolean}) => (
    <div className="imgrow">
      <div className="imgprev"><ArtPic name={sample} livestock={livestock} slot={slot}/></div>
      <div className="imginfo"><b>{label}</b><small>{urls[slot]?'Votre photo':'Illustration par défaut'}</small></div>
      <div className="imgact">
        <label className="secondary imgbtn">{busy===slot?'Envoi…':(urls[slot]?'Changer':'Choisir une photo')}
          <input type="file" accept="image/jpeg,image/png,image/webp" disabled={!!busy} onChange={e=>{const f=e.target.files?.[0]; e.target.value=''; upload(slot,f);}}/>
        </label>
        {urls[slot]&&<button type="button" className="linkbtn" disabled={!!busy} onClick={()=>restore(slot)}>Rétablir</button>}
      </div>
    </div>
  );

  return <div className="section">
    <div className="sectionhead"><h2>Images de l’application</h2><button type="button" className="secondary" onClick={()=>setOpen(!open)}>{open?'Fermer':'Ouvrir'}</button></div>
    {!open ? <p className="muted">Remplacez les illustrations par vos propres photos de champs et de cultures, emplacement par emplacement.</p> : <>
      <div className="notice">Choisissez une photo pour chaque famille. Elle s’affichera partout où cette culture ou cet animal apparaît (champs, marché, appels d’offres, vitrine). Pas de photo : l’illustration reste. Photos prises par vous uniquement (droits d’auteur).</div>
      {msg&&<div className="notice" style={msg.ok?undefined:{background:'#fef2f2',borderColor:'#fecaca',color:'#b91c1c'}}>{msg.text}</div>}
      <h3 style={{margin:'14px 0 6px'}}>Cultures précises (prioritaires sur la famille)</h3>
      <div className="imgrow" style={{flexWrap:'wrap'}}>
        <select aria-label="Culture ou famille à illustrer" value={pick} onChange={e=>setPick(e.target.value)} style={{flex:'1 1 180px'}}><option value="">Choisir une culture…</option>{crops.map(c=><option key={c} value={c}>{c}</option>)}</select>
        <label className={'secondary imgbtn'+(pick?'':' off')}>{busy==='crop:'+slotNorm(pick)?'Envoi…':'Choisir sa photo'}
          <input type="file" accept="image/jpeg,image/png,image/webp" disabled={!pick||!!busy} onChange={e=>{const f=e.target.files?.[0]; e.target.value=''; if(pick) upload('crop:'+slotNorm(pick),f);}}/>
        </label>
      </div>
      {cropSlots.map(k=>{const nm=k.slice(5); return <Row key={k} slot={k} label={nm.charAt(0).toUpperCase()+nm.slice(1)} sample={nm} livestock={false}/>;})}
      <h3 style={{margin:'18px 0 6px'}}>Familles de cultures</h3>
      {ART_GROUPS.filter(g=>!g.livestock).map(g=><Row key={g.key} slot={'group:'+g.key} label={g.label} sample={g.sample} livestock={false}/>)}
      <h3 style={{margin:'18px 0 6px'}}>Animaux</h3>
      {ART_GROUPS.filter(g=>g.livestock).map(g=><Row key={g.key} slot={'group:'+g.key} label={g.label} sample={g.sample} livestock/>)}
    </>}
  </div>;
}
