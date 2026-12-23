// Assistant d'aide DulyAgrivia (lot 86) : répond automatiquement aux questions courantes à partir d'une base de réponses
// modifiable par l'administration (table help_entries). Ce n'est PAS une intelligence artificielle : il compare les mots de la
// question à des mots-clés. Si rien ne correspond, la question est transmise à l'équipe (help_log_question) et l'utilisateur en
// est informé. Tous les textes sont affichés en texte brut. Aucune donnée n'est conservée dans le navigateur.
import React, { useEffect, useMemo, useRef, useState } from 'react';
import './helpchat.css';

type Entry = { id: string; category: string; question: string; answer: string; keywords: string; audience: string[] | null; sort_order: number };
type Msg = { who: 'me' | 'bot'; text: string; entry?: Entry; asked?: string; rated?: boolean };

const STOP = new Set(('le la les un une des du de d l et ou a au aux en dans sur pour par avec sans ce ces cet cette mon ma mes ton ta tes son sa ses je j tu il elle on nous vous ils elles me m te t se s ne n pas plus que qu qui quoi est suis es sommes etes sont ai as avons avez ont y faire fait veux veut peux peut puis comment ou quand pourquoi quel quelle quels quelles svp stp merci bonjour bonsoir salut hello').split(' '));

export function norm(s: string): string {
  return String(s || '').toLowerCase().normalize('NFD').replace(/[\u0300-\u036f]/g, '').replace(/[^a-z0-9]+/g, ' ').trim();
}
function stem(w: string): string { return w.length > 4 ? w.replace(/(s|x)$/, '') : w; }
export function tokens(s: string): string[] {
  return norm(s).split(' ').filter(w => w && !STOP.has(w) && (w.length > 2 || /^\d+$/.test(w))).map(stem);
}
function same(a: string, b: string): boolean {
  if (a === b) return true;
  if (a.length >= 5 && b.length >= 5 && (a.startsWith(b) || b.startsWith(a))) return true;
  return false;
}
// Classement des réponses : mot-clé exact +3, mot de la question +2, mot de la réponse +0,5 ; +1 si la réponse vise le profil de la personne.
export function rank(query: string, entries: Entry[], aud: string): { e: Entry; score: number }[] {
  const q = tokens(query); if (!q.length) return [];
  const out = entries.map(e => {
    const kw = tokens(e.keywords), qs = tokens(e.question), an = new Set(tokens(e.answer));
    let score = 0;
    for (const t of new Set(q)) {
      if (kw.some(k => same(k, t))) score += 3;
      else if (qs.some(k => same(k, t))) score += 2;
      else if ([...an].some(k => same(k, t))) score += 0.5;
    }
    if (score > 0 && e.audience && e.audience.includes(aud)) score += 1;
    return { e, score };
  }).filter(x => x.score >= 3).sort((a, b) => b.score - a.score || a.e.sort_order - b.e.sort_order);
  if (!out.length) return [];
  return out.filter(x => x.score >= out[0].score * 0.75).slice(0, 2);
}

// Mots de politesse (merci, ok, au revoir…) : réponse aimable, sans transmettre de « question sans réponse » à l'équipe.
export function isCourtesy(q: string): boolean {
  const n = norm(q);
  return n.length <= 60 && /\b(merci|ok|okay|d accord|daccord|parfait|super|bravo|genial|compris|entendu|cool|au revoir|bye|bonne journee|bonne soiree|a bientot)\b/.test(n);
}

// Lot 137 : une fois connecté, le bouton d'aide est dans la barre du haut ; il ouvre cette fenêtre par cet évènement.
export const HELP_TOGGLE = 'duly-help';

export function HelpChat({ db }: { db: any }) {
  const [open, setOpen] = useState(false);
  const [entries, setEntries] = useState<Entry[]>([]);
  const [aud, setAud] = useState('visiteur');
  const [msgs, setMsgs] = useState<Msg[]>([]);
  const [text, setText] = useState('');
  const [busy, setBusy] = useState(false);
  const loaded = useRef(false);
  const endRef = useRef<HTMLDivElement>(null);

  useEffect(() => {
    const toggle = () => setOpen(o => !o);
    window.addEventListener(HELP_TOGGLE, toggle);
    return () => window.removeEventListener(HELP_TOGGLE, toggle);
  }, []);

  useEffect(() => {
    if (!db) return;
    let alive = true;
    const setRole = async (uid?: string) => {
      if (!uid) { if (alive) setAud('visiteur'); return; }
      try {
        const { data } = await db.from('profiles').select('role').eq('id', uid).maybeSingle();
        const r = String(data?.role || '');
        if (alive) setAud(r === 'super_admin' ? 'admin' : (['producteur', 'acheteur', 'ouvrier', 'admin'].includes(r) ? r : 'visiteur'));
      } catch { /* garde visiteur */ }
    };
    db.auth.getSession().then((r: any) => setRole(r?.data?.session?.user?.id));
    const sub = db.auth.onAuthStateChange((_e: string, s: any) => { setRole(s?.user?.id); });
    return () => { alive = false; try { sub?.data?.subscription?.unsubscribe(); } catch { /* ignore */ } };
  }, [db]);

  useEffect(() => {
    if (!open || loaded.current || !db) return;
    loaded.current = true;
    (async () => {
      try {
        const { data } = await db.from('help_entries').select('id,category,question,answer,keywords,audience,sort_order').eq('active', true).order('sort_order').limit(300);
        setEntries((data || []) as Entry[]);
      } catch { /* liste vide : l'assistant le dit */ }
    })();
  }, [open, db]);

  useEffect(() => { endRef.current?.scrollIntoView({ block: 'end' }); }, [msgs, open]);

  const chips = useMemo(() => entries.filter(e => !e.audience || e.audience.includes(aud)).slice(0, 5), [entries, aud]);

  async function log(q: string) {
    try { await db.rpc('help_log_question', { p_question: q.slice(0, 500), p_role: aud }); } catch { /* sans effet pour l'utilisateur */ }
  }
  async function ask(raw?: string) {
    const q = (raw ?? text).trim().slice(0, 300);
    if (q.length < 2 || busy) return;
    setBusy(true); setText('');
    const mine: Msg = { who: 'me', text: q };
    if (/^(bonjour|bonsoir|salut|hello|coucou|allo)\b/i.test(norm(q)) && tokens(q).length === 0) {
      setMsgs(m => [...m, mine, { who: 'bot', text: 'Bonjour ! Posez-moi votre question avec vos mots (par exemple : « comment vendre mes tomates ? »), ou touchez une suggestion.' }]);
      setBusy(false); return;
    }
    const found = rank(q, entries, aud);
    if (found.length) {
      setMsgs(m => [...m, mine, ...found.map((f, i) => ({ who: 'bot' as const, text: f.e.answer, entry: f.e, asked: i === 0 ? q : undefined }))]);
    } else if (isCourtesy(q)) {
      setMsgs(m => [...m, mine, { who: 'bot', text: 'Avec plaisir ! Si vous avez une autre question, je suis là.' }]);
    } else {
      await log(q);
      setMsgs(m => [...m, mine, { who: 'bot', text: 'Je n\'ai pas de réponse prête pour cette question. Je viens de la transmettre à l\'équipe, qui complétera l\'aide. En attendant, vous pouvez aussi nous écrire dans le menu « Votre avis », ou la poser aux autres producteurs dans « Communauté ».' }]);
    }
    setBusy(false);
  }
  async function rate(i: number, good: boolean) {
    const m = msgs[i]; if (!m || m.rated) return;
    setMsgs(list => list.map((x, k) => k === i ? { ...x, rated: true } : x));
    if (!good && m.asked) { await log('[réponse non utile] ' + m.asked); setMsgs(l => [...l, { who: 'bot', text: 'Merci. J\'ai transmis votre question à l\'équipe pour améliorer l\'aide.' }]); }
  }

  return <>
    <button type="button" className="helpfab" onClick={() => setOpen(o => !o)} aria-label={open ? 'Fermer l\'aide' : 'Ouvrir l\'aide'} aria-expanded={open}>{open ? '✕' : '💬'}<span>{open ? 'Fermer' : 'Aide'}</span></button>
    {open && <div className="helppanel" role="dialog" aria-label="Assistant d'aide">
      <div className="helphead"><b>Assistant DulyAgrivia</b><small>Réponses automatiques aux questions courantes</small><button type="button" className="helpclose" aria-label="Fermer l’aide" onClick={() => setOpen(false)}>✕</button></div>
      <div className="helpbody">
        {msgs.length === 0 && <div className="helpmsg bot">
          <p>Bonjour ! Je réponds aux questions sur le compte, la ferme, la vente, les paiements et la sécurité. Écrivez votre question ou touchez une suggestion.</p>
          {!entries.length && <p className="helpsmall">L'aide n'est pas disponible pour le moment. Réessayez dans un moment, ou écrivez à DulyAgrivia dans « Messages ».</p>}
          <div className="helpchips">{chips.map(c => <button type="button" key={c.id} onClick={() => ask(c.question)}>{c.question}</button>)}</div>
        </div>}
        {msgs.map((m, i) => <div key={i} className={'helpmsg ' + m.who}>
          <p style={{ whiteSpace: 'pre-wrap' }}>{m.text}</p>
          {m.who === 'bot' && m.entry && m.asked && !m.rated && <div className="helprate"><span>Cela vous aide ?</span><button type="button" onClick={() => rate(i, true)}>👍 Oui</button><button type="button" onClick={() => rate(i, false)}>👎 Non</button></div>}
        </div>)}
        <div ref={endRef} />
      </div>
      <form className="helpform" onSubmit={e => { e.preventDefault(); ask(); }}>
        <input value={text} onChange={e => setText(e.target.value)} maxLength={300} placeholder="Votre question…" aria-label="Votre question" />
        <button type="submit" disabled={busy || text.trim().length < 2}>Envoyer</button>
      </form>
      <small className="helpsmall">Ne saisissez jamais de mot de passe ni de code de paiement ici.</small>
    </div>}
  </>;
}
