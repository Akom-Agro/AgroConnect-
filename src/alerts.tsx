// Accueil du producteur (lot 131) : « À faire aujourd'hui » et « Appels d'offres pour vous ».
// Lecture seule, avec les droits du compte (RLS). Une lecture en échec est signalée : jamais « rien à faire » à tort.
import React, { useEffect, useState } from 'react';
import { openFocus, type NotifTarget } from './notiflink';

type Item = { id: string; name: string; product: string | null; productId: string | null };
type Props = {
  db: any;
  userId: string;
  sector: 'agriculture' | 'elevage';
  farmIds: string[];
  /** Champs (agriculture) ou troupeaux (élevage) du compte. */
  items: Item[];
  forecasts?: { field_id: string | null; estimated_date: string | null }[];
  proUntil?: string | null;
  go: (screen: any) => void;
  openField?: (id: string) => void;
};
type Row = { key: string; text: string; note?: string; warn?: boolean; action: string; run: () => void };
type Tender = { id: string; volume_kg: number; delivery_to: string | null; delivery_zone: string | null; crop_id: string | null; livestock_type_id: string | null };

const DAY = 86400000;
const two = (n: number) => String(n).padStart(2, '0');
// Date du téléphone (et non UTC) : « aujourd'hui » reste juste le soir comme le matin.
const isoDay = (d: Date) => `${d.getFullYear()}-${two(d.getMonth() + 1)}-${two(d.getDate())}`;
const addDays = (iso: string, n: number) => { const d = new Date(iso + 'T12:00:00'); d.setDate(d.getDate() + n); return isoDay(d); };
const daysUntil = (iso: string, today: string) => Math.round((Date.parse(iso + 'T12:00:00') - Date.parse(today + 'T12:00:00')) / DAY);
const frDate = (iso: string) => new Date(iso.length === 10 ? iso + 'T12:00:00' : iso).toLocaleDateString('fr-FR', { day: 'numeric', month: 'long', year: 'numeric' });
const short = (id: string) => id.slice(0, 8);
const plural = (n: number, one: string, many: string) => `${n} ${n > 1 ? many : one}`;

export function TodayPanel({ db, userId, sector, farmIds, items, forecasts = [], proUntil, go, openField }: Props) {
  const [rows, setRows] = useState<Row[]>([]);
  const [tenders, setTenders] = useState<Tender[]>([]);
  const [state, setState] = useState<'loading' | 'ok' | 'partial'>('loading');
  const [round, setRound] = useState(0);
  const agri = sector === 'agriculture';
  const key = `${sector}|${farmIds.join(',')}|${items.map(i => i.id + i.productId).join(',')}|${forecasts.map(f => f.field_id + '' + f.estimated_date).join(',')}`;

  useEffect(() => {
    let alive = true;
    (async () => {
      setState('loading');
      const today = isoDay(new Date());
      let failed = false;
      const read = async (query: PromiseLike<{ data: any; error: any }>): Promise<any[]> => {
        try { const { data, error } = await query; if (error) { failed = true; return []; } return data || []; }
        catch { failed = true; return []; }
      };
      const itemIds = items.map(i => i.id);
      const productIds = Array.from(new Set(items.map(i => i.productId).filter(Boolean))) as string[];
      const none = Promise.resolve({ data: [], error: null });
      const [market, coop, shop, tasks, works, offers, mine] = await Promise.all([
        read(db.from('market_orders').select('id').eq('seller_id', userId).in('status', ['avance_payee', 'paye']).limit(50)),
        read(db.from('coop_orders').select('id').eq('seller_id', userId).in('status', ['avance_payee', 'paye']).limit(50)),
        read(db.from('shop_orders').select('id').eq('partner_id', userId).eq('status', 'paye').limit(50)),
        read(farmIds.length ? db.from('tasks').select('id,title,status,due_date,validated_at,field_id,herd_id').in('farm_id', farmIds).in('status', ['pending', 'in_progress', 'completed']).is('validated_at', null).order('created_at', { ascending: false }).limit(100) : none),
        read(agri && itemIds.length ? db.from('treatments').select('id,field_id,type,treatment_date,pre_harvest_until,recurrence_days,work_type_id,work_types(name)').in('field_id', itemIds).order('treatment_date', { ascending: false }).limit(200) : none),
        read(productIds.length ? db.from('tenders').select('id,volume_kg,delivery_to,delivery_zone,crop_id,livestock_type_id,buyer_id,is_demo').eq('status', 'open').in(agri ? 'crop_id' : 'livestock_type_id', productIds).neq('buyer_id', userId).order('created_at', { ascending: false }).limit(30) : none),
        read(db.from('tender_responses').select('tender_id').eq('producer_id', userId).limit(200)),
      ]);
      if (!alive) return;

      const list: Row[] = [];
      const toScreen = (t: NotifTarget) => () => { openFocus(t); go(t.screen); };
      const byId = new Map(items.map(i => [i.id, i]));
      const toField = (fieldId: string, tab: string) => () => {
        openFocus({ screen: 'field', tab, ref: short(fieldId) });
        if (openField) openField(fieldId); else go('farm');
      };

      if (market.length) list.push({ key: 'market', text: `${plural(market.length, 'commande du marché', 'commandes du marché')} à préparer ou expédier`, action: 'Voir', run: toScreen({ screen: 'market', tab: 'cmd', ref: short(market[0].id) }) });
      if (coop.length) list.push({ key: 'coop', text: `${plural(coop.length, 'commande groupée', 'commandes groupées')} à préparer ou expédier`, action: 'Voir', run: toScreen({ screen: 'coop', tab: 'cmd', ref: short(coop[0].id) }) });
      if (shop.length) list.push({ key: 'shop', text: `${plural(shop.length, 'commande de la Boutique', 'commandes de la Boutique')} à expédier`, action: 'Voir', run: toScreen({ screen: 'boutique', tab: 'partenaire', ref: short(shop[0].id) }) });

      // Tâches : seulement celles du secteur affiché (champ ou troupeau du compte).
      const sectorTasks = tasks.filter((t: any) => agri ? !t.herd_id : !!t.herd_id);
      const taskRun = (t: any) => t.field_id && byId.has(t.field_id) ? toField(t.field_id, 'equipe') : () => go(agri ? 'farm' : 'herds');
      sectorTasks.filter((t: any) => t.status === 'completed').slice(0, 3).forEach((t: any) =>
        list.push({ key: 'done' + t.id, text: `Tâche terminée à vérifier : ${t.title}`, note: byId.get(t.field_id)?.name, action: 'Vérifier', run: taskRun(t) }));
      sectorTasks.filter((t: any) => t.status !== 'completed' && t.due_date && t.due_date < today).slice(0, 3).forEach((t: any) =>
        list.push({ key: 'late' + t.id, text: `Tâche en retard : ${t.title}`, note: `Échéance ${frDate(t.due_date)}`, warn: true, action: 'Voir', run: taskRun(t) }));

      if (agri) {
        // Délai avant récolte : la date la plus tardive de chaque champ.
        const wait = new Map<string, string>();
        works.forEach((w: any) => { if (w.pre_harvest_until && w.pre_harvest_until > today && w.pre_harvest_until > (wait.get(w.field_id) || '')) wait.set(w.field_id, w.pre_harvest_until); });
        wait.forEach((until, fieldId) => list.push({ key: 'phi' + fieldId, text: `${byId.get(fieldId)?.name} : ne pas récolter avant le ${frDate(until)}`, note: 'Délai après traitement', warn: true, action: 'Voir', run: toField(fieldId, 'journal') }));

        const seen = new Set<string>();
        forecasts.filter(f => f.field_id && byId.has(f.field_id) && f.estimated_date)
          .map(f => ({ fieldId: f.field_id as string, date: f.estimated_date as string, left: daysUntil(f.estimated_date as string, today) }))
          .filter(f => f.left >= -7 && f.left <= 14)
          .sort((a, b) => a.left - b.left)
          .forEach(f => {
            if (seen.has(f.fieldId)) return;
            seen.add(f.fieldId);
            const when = f.left > 0 ? `dans ${plural(f.left, 'jour', 'jours')}` : f.left === 0 ? 'aujourd’hui' : 'date prévue passée';
            list.push({ key: 'harvest' + f.fieldId, text: `Récolte ${when} : ${byId.get(f.fieldId)?.name}`, note: `Prévue le ${frDate(f.date)} (estimation)`, action: 'Voir', run: toField(f.fieldId, 'cycle') });
          });

        // Travaux à répéter : dernier enregistrement de chaque travail, à refaire d'ici demain.
        const done = new Set<string>();
        works.forEach((w: any) => {
          const id = `${w.field_id}|${w.type}|${w.work_type_id || ''}`;
          if (done.has(id)) return;
          done.add(id);
          if (!w.recurrence_days) return;
          const next = addDays(w.treatment_date, w.recurrence_days);
          if (next > addDays(today, 1) || next < addDays(today, -7)) return;
          list.push({ key: 'redo' + w.id, text: `À refaire : ${w.work_types?.name || w.type} (${byId.get(w.field_id)?.name})`, note: `Prévu le ${frDate(next)}`, warn: next < today, action: 'Voir', run: toField(w.field_id, 'journal') });
        });
      }

      if (proUntil) {
        const left = (Date.parse(proUntil) - Date.now()) / DAY;
        if (left > 0 && left <= 7) list.push({ key: 'pro', text: `Abonnement PRO : il prend fin le ${frDate(proUntil)}`, action: 'Voir', run: () => go('pro') });
      }

      const answered = new Set(mine.map((r: any) => r.tender_id));
      setTenders(offers.filter((t: any) => !t.is_demo && !answered.has(t.id) && (!t.delivery_to || t.delivery_to >= today)).slice(0, 5));
      setRows(list);
      setState(failed ? 'partial' : 'ok');
    })();
    return () => { alive = false; };
  }, [userId, key, proUntil, round]);

  const productName = (t: Tender) => items.find(i => i.productId === (agri ? t.crop_id : t.livestock_type_id))?.product || 'Produit';
  const hasProduct = items.some(i => i.productId);
  return <>
    <section className="section today">
      <div className="sectionhead"><h2>À faire aujourd’hui</h2></div>
      {state === 'loading' ? <div className="loading">Chargement…</div> : <>
        {rows.length > 0 && <div className="adminlist todaylist">{rows.map(r => <div key={r.key} className={r.warn ? 'todaywarn' : ''}>
          <b>{r.text}{r.note && <><br /><small className="muted">{r.note}</small></>}</b>
          <button type="button" className="secondary" onClick={r.run}>{r.action}</button>
        </div>)}</div>}
        {state === 'partial' && <div className="empty" role="alert"><p>Certaines informations ne sont pas chargées : vérifiez votre connexion.</p><button type="button" className="secondary" onClick={() => setRound(n => n + 1)}>Recharger</button></div>}
        {state === 'ok' && !rows.length && <div className="empty"><p>Rien d’urgent aujourd’hui.</p></div>}
      </>}
    </section>
    <section className="section today">
      <div className="sectionhead"><h2>Appels d’offres pour vous</h2></div>
      {state === 'loading' ? <div className="loading">Chargement…</div> : tenders.length ? <div className="adminlist todaylist">{tenders.map(t => <div key={t.id}>
        <b>{productName(t)} : {Number(t.volume_kg).toLocaleString('fr-FR')} kg demandés<br />
          <small className="muted">{[t.delivery_to ? `Livraison jusqu’au ${frDate(t.delivery_to)}` : '', t.delivery_zone || ''].filter(Boolean).join(' • ') || 'Sans date précisée'}</small></b>
        <button type="button" className="secondary" onClick={() => { openFocus({ screen: 'tenders', ref: short(t.id) }); go('tenders'); }}>Répondre</button>
      </div>)}</div> : <div className="empty"><p>{state === 'partial' ? 'Appels d’offres non chargés.' : hasProduct ? (agri ? 'Aucun appel d’offres à répondre sur vos cultures pour le moment.' : 'Aucun appel d’offres à répondre sur votre élevage pour le moment.') : (agri ? 'Ajoutez un champ avec sa culture pour voir les appels qui vous concernent.' : 'Ajoutez un troupeau pour voir les appels qui vous concernent.')}</p></div>}
    </section>
  </>;
}
