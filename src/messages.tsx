// Messagerie gérée par DulyAgrivia (lot 143, V4-61).
// Tous les droits sont contrôlés CÔTÉ SERVEUR (fonctions chat_*) : une personne ne voit que ses conversations,
// les numéros / e-mails / liens WhatsApp écrits par les utilisateurs sont masqués, DulyAgrivia modère.
// Les textes sont affichés en texte brut ; les photos sont privées (lien signé de 15 minutes).
import React, { useCallback, useEffect, useRef, useState } from 'react';
import type { SupabaseClient } from '@supabase/supabase-js';
import { compressImage } from './photos';
import { peekFocus } from './notiflink';
import { DictateButton } from './speak';

export type ChatKind = 'support' | 'tender' | 'market' | 'coop';
const OPEN_EVENT = 'duly-open-chat';
const BUCKET = 'chat-photos';

type Row = { id: string; kind: ChatKind; title: string; closed: boolean; last_message_at: string; last_body: string | null; unread: number; who: string | null; reports: number };
type Msg = { id: string; mine: boolean; from: string; at: string; body: string | null; photo: string | null; masked: boolean; hidden: boolean; reported: boolean; reason: string | null };
type Thread = { id: string; kind: ChatKind; title: string; closed: boolean; can_post: boolean; moderator: boolean; role: string; who: string | null; messages: Msg[] };

// La conversation demandée par un bouton « Écrire un message » reste en mémoire le temps que l'écran s'ouvre.
let pending: { kind: ChatKind; ref: string } | null = null;
export function openChat(kind: ChatKind, ref: string) {
  pending = { kind, ref };
  window.dispatchEvent(new Event(OPEN_EVENT));
}
export const CHAT_OPEN_EVENT = OPEN_EVENT;

export function ChatButton({ kind, refId, label = '✉ Écrire un message' }: { kind: ChatKind; refId: string; label?: string }) {
  return <button type="button" className="secondary chatlink" onClick={() => openChat(kind, refId)}>{label}</button>;
}

const errText = (e: any): string => String(e?.message || e || 'Erreur').replace(/^(?:[A-Za-z]*Error|ERROR)\s*:\s*/, '').slice(0, 240);
const when = (s: string) => new Date(s).toLocaleString('fr-FR', { day: '2-digit', month: '2-digit', hour: '2-digit', minute: '2-digit' });
const FROM: Record<string, string> = { acheteur: 'Acheteur', producteur: 'Producteur', membre: 'Utilisateur', dulyagrivia: 'DulyAgrivia' };

function Photo({ db, path, cache }: { db: SupabaseClient; path: string; cache: React.MutableRefObject<Map<string, { url: string; at: number }>> }) {
  const known = cache.current.get(path);
  const [url, setUrl] = useState(known && Date.now() - known.at < 600000 ? known.url : '');
  const [failed, setFailed] = useState(false);
  useEffect(() => {
    if (url) return;
    let off = false;
    db.storage.from(BUCKET).createSignedUrl(path, 900).then(({ data, error }) => {
      if (off) return;
      if (error || !data?.signedUrl) { setFailed(true); return; }
      cache.current.set(path, { url: data.signedUrl, at: Date.now() });
      setUrl(data.signedUrl);
    });
    return () => { off = true; };
  }, [db, path, url, cache]);
  if (failed) return <p className="muted">Photo illisible pour le moment.</p>;
  return url ? <img className="chatphoto" src={url} alt="Photo jointe au message" /> : <p className="muted">Chargement de la photo…</p>;
}

export function Messages({ db, userId, isAdmin, onRead }: { db: SupabaseClient; userId: string; isAdmin: boolean; onRead: () => void }) {
  const [rows, setRows] = useState<Row[] | undefined | null>(undefined); // undefined : lecture en cours ; null : lecture impossible
  const [openId, setOpenId] = useState<string | null>(() => (history.state as any)?.chat || null);
  const [thread, setThread] = useState<Thread | null>(null);
  const [threadError, setThreadError] = useState('');
  const [text, setText] = useState('');
  const [file, setFile] = useState<File | null>(null);
  const [fileKey, setFileKey] = useState(0);
  const [busy, setBusy] = useState(false);
  const [msg, setMsg] = useState('');
  const [query, setQuery] = useState('');
  const [found, setFound] = useState<{ id: string; full_name: string | null; role: string }[] | null>(null);
  // Signalement en cours : saisi sous le message concerné, pour que la réponse reste visible à l'écran.
  const [rep, setRep] = useState<{ id: string; reason: string; error: string; sending: boolean } | null>(null);
  const photos = useRef(new Map<string, { url: string; at: number }>());
  const current = useRef<string | null>(openId);
  const bottom = useRef<HTMLDivElement>(null);
  const count = useRef(0);
  current.current = openId;

  const loadList = useCallback(async () => {
    const { data, error } = await db.rpc('chat_list');
    if (error || !Array.isArray(data)) { setRows(v => (Array.isArray(v) ? v : null)); return null; }
    setRows(data as Row[]);
    return data as Row[];
  }, [db]);

  const loadThread = useCallback(async (id: string) => {
    const { data, error } = await db.rpc('chat_thread', { p_thread: id });
    if (current.current !== id) return;
    if (error || !data || !Array.isArray((data as any).messages)) { setThreadError(errText(error || 'Conversation non chargée.')); return; }
    setThreadError('');
    setThread(data as Thread);
    onRead();
  }, [db, onRead]);

  const open = useCallback((id: string) => {
    setThread(null); setThreadError(''); setMsg(''); setRep(null); setText(''); setFile(null); setFileKey(k => k + 1); count.current = 0;
    setOpenId(id);
    // Le bouton Retour du téléphone revient à la liste des conversations.
    const st = (history.state || {}) as any;
    try { if (st.chat) history.replaceState({ ...st, chat: id }, ''); else history.pushState({ ...st, duly: 1, screen: 'messages', chat: id }, ''); } catch { /* ignore */ }
  }, []);
  const back = () => { if ((history.state as any)?.chat) history.back(); else setOpenId(null); };

  const openTarget = useCallback(async (kind: ChatKind, ref: string) => {
    setMsg('');
    const { data, error } = await db.rpc('chat_open', { p_kind: kind, p_ref: ref });
    if (error || typeof data !== 'string') { setMsg(errText(error || 'Conversation impossible à ouvrir.')); return; }
    open(data);
  }, [db, open]);

  useEffect(() => {
    const onPop = (e: PopStateEvent) => setOpenId((e.state as any)?.chat || null);
    const onAsk = () => { const p = pending; pending = null; if (p) void openTarget(p.kind, p.ref); };
    window.addEventListener('popstate', onPop);
    window.addEventListener(OPEN_EVENT, onAsk);
    const wanted = peekFocus('messages')?.ref; // toucher une notification ouvre la bonne conversation
    loadList().then(list => {
      const hit = wanted && list ? list.find(r => r.id.slice(0, 8) === wanted) : null;
      if (hit) open(hit.id);
    });
    onAsk();
    return () => { window.removeEventListener('popstate', onPop); window.removeEventListener(OPEN_EVENT, onAsk); };
  }, [loadList, open, openTarget]);

  useEffect(() => {
    if (openId) void loadThread(openId); else { setThread(null); void loadList().then(() => onRead()); }
    const tick = () => { if (document.visibilityState !== 'visible') return; if (current.current) void loadThread(current.current); else void loadList(); };
    const t = window.setInterval(tick, 15000);
    document.addEventListener('visibilitychange', tick);
    return () => { window.clearInterval(t); document.removeEventListener('visibilitychange', tick); };
  }, [openId, loadThread, loadList, onRead]);

  // À l'ouverture et à l'arrivée d'un message : montrer le dernier message.
  useEffect(() => {
    const n = thread?.messages.length || 0;
    if (n > count.current) bottom.current?.scrollIntoView({ block: 'end' });
    count.current = n;
  }, [thread]);

  async function send(e: React.FormEvent) {
    e.preventDefault();
    const id = openId;
    if (busy || !id || (!text.trim() && !file)) return;
    setBusy(true); setMsg('');
    let path: string | null = null;
    try {
      if (file) {
        path = `${userId}/${crypto.randomUUID()}.jpg`;
        const blob = await compressImage(file);
        const up = await db.storage.from(BUCKET).upload(path, blob, { contentType: 'image/jpeg', upsert: false });
        if (up.error) throw up.error;
      }
      const { error } = await db.rpc('chat_send', { p_thread: id, p_body: text.trim() || null, p_photo: path });
      if (error) { if (path) await db.storage.from(BUCKET).remove([path]); throw error; }
      setText(''); setFile(null); setFileKey(k => k + 1);
      await loadThread(id);
    } catch (err: any) {
      setMsg(errText(err));
    } finally {
      setBusy(false);
    }
  }

  async function act(fn: string, args: Record<string, unknown>, done?: string) {
    setMsg('');
    const { error } = await db.rpc(fn, args);
    if (error) { setMsg(errText(error)); return; }
    if (done) setMsg(done);
    if (openId) await loadThread(openId);
  }
  async function sendReport() {
    if (!rep || rep.sending) return;
    const reason = rep.reason.trim();
    if (reason.length < 3) { setRep({ ...rep, error: 'Écrivez au moins 3 lettres pour expliquer.' }); return; }
    const id = rep.id;
    setRep({ ...rep, error: '', sending: true });
    const { error } = await db.rpc('chat_report', { p_message: id, p_reason: reason.slice(0, 300) });
    if (error) { setRep(r => (r && r.id === id ? { ...r, error: errText(error), sending: false } : r)); return; }
    setRep(null);
    setThread(t => (t ? { ...t, messages: t.messages.map(x => (x.id === id ? { ...x, reported: true } : x)) } : t));
    if (openId) await loadThread(openId);
  }

  async function search(e: React.FormEvent) {
    e.preventDefault();
    const q = query.trim().replace(/[%_\\]/g, ' ').trim();
    if (q.length < 2) { setMsg('Écrivez au moins 2 lettres du nom.'); return; }
    setMsg('');
    const { data, error } = await db.from('profiles').select('id, full_name, role').ilike('full_name', `%${q}%`).neq('role', 'ouvrier').neq('id', userId).limit(10);
    if (error) { setMsg(errText(error)); return; }
    setFound((data || []) as any);
  }

  if (openId) return <div className="chat">
    <button type="button" className="secondary" onClick={back}>‹ Toutes les conversations</button>
    {!thread ? <p className="notice" role="status">{threadError || 'Chargement de la conversation…'}</p> : <>
      <div className="chathead">
        <h2>{thread.title}</h2>
        {thread.who && <p className="muted">{thread.who}</p>}
        {thread.moderator && <button type="button" className="secondary" onClick={() => { if (thread.closed || window.confirm('Fermer cette conversation ? Les participants ne pourront plus écrire.')) void act('chat_close', { p_thread: thread.id, p_closed: !thread.closed }); }}>{thread.closed ? 'Rouvrir la conversation' : 'Fermer la conversation'}</button>}
      </div>
      {threadError && <p className="notice">Actualisation impossible : {threadError}</p>}
      <div className="chatlist">
        {!thread.messages.length && <p className="muted">Aucun message. Écrivez le premier.</p>}
        {thread.messages.map(m => <div key={m.id} className={'bubble' + (m.mine ? ' mine' : '') + (m.from === 'dulyagrivia' ? ' staff' : '')}>
          <small><b>{m.mine ? 'Vous' : FROM[m.from] || 'Participant'}</b> • {when(m.at)}</small>
          {m.hidden && <p className="muted">Message retiré par DulyAgrivia.</p>}
          {m.body && <p>{m.body}</p>}
          {m.photo && <Photo db={db} path={m.photo} cache={photos} />}
          {m.masked && <small className="muted">Un numéro ou un contact a été masqué.</small>}
          {thread.moderator && m.reason && <small className="chatwarn">Signalé : {m.reason}</small>}
          {thread.moderator ? <div className="bubbleact">
            {!m.mine && <button type="button" onClick={() => void act('chat_moderate', { p_message: m.id, p_hidden: !m.hidden })}>{m.hidden ? 'Rétablir' : 'Retirer'}</button>}
            {m.reported && <button type="button" onClick={() => void act('chat_moderate', { p_message: m.id, p_hidden: m.hidden }, '✓ Signalement classé.')}>{m.hidden ? 'Classer le signalement' : 'Classer sans retirer'}</button>}
          </div> : !m.mine && (m.reported || !m.hidden) && <div className="bubbleact">
            {m.reported ? <small className="chatwarn" role="status">✓ Signalé à DulyAgrivia</small>
              : rep?.id !== m.id && <button type="button" onClick={() => setRep({ id: m.id, reason: '', error: '', sending: false })}>Signaler</button>}
          </div>}
          {!thread.moderator && !m.mine && !m.reported && !m.hidden && rep?.id === m.id && <form className="reportform" onSubmit={e => { e.preventDefault(); void sendReport(); }}>
            <label>Qu’est-ce qui ne va pas ?
              <input autoFocus value={rep.reason} maxLength={300} placeholder="Ex. : insulte, arnaque" onChange={e => setRep({ ...rep, reason: e.target.value, error: '' })} /></label>
            <div className="reportchoices">{['Insulte', 'Arnaque', 'Paiement hors plateforme'].map(c => <button type="button" key={c} onClick={() => setRep({ ...rep, reason: c, error: '' })}>{c}</button>)}</div>
            {rep.error && <p className="notice" role="alert">{rep.error}</p>}
            <button className="primary" disabled={rep.sending}>{rep.sending ? 'Envoi…' : 'Envoyer le signalement'}</button>
            <button type="button" className="secondary" onClick={() => setRep(null)}>Annuler</button>
          </form>}
        </div>)}
        <div ref={bottom} />
      </div>
      {msg && <p className="notice" role="status">{msg}</p>}
      {thread.can_post ? <form className="chatform" onSubmit={send}>
        {thread.closed && <small className="muted">Conversation fermée : vous seul (DulyAgrivia) pouvez écrire.</small>}
        <textarea value={text} maxLength={1000} rows={3} placeholder="Écrivez votre message" aria-label="Votre message" onChange={e => { setText(e.target.value); setMsg(''); }} />
        <DictateButton current={text} max={1000} onText={setText} />
        <label className="chatfile"><span>Photo (facultatif)</span><input key={fileKey} type="file" accept="image/*" onChange={e => { setFile(e.target.files?.[0] || null); setMsg(''); }} /></label>
        <button className="primary" disabled={busy || (!text.trim() && !file)}>{busy ? 'Envoi…' : 'Envoyer'}</button>
      </form> : <p className="notice">Cette conversation est fermée. Pour toute question, écrivez à DulyAgrivia depuis la liste des conversations.</p>}
    </>}
  </div>;

  return <div className="chat">
    <div className="pageintro"><div><span className="eyebrow">VIA DULYAGRIVIA</span><h1>Messages</h1>
      <p>{isAdmin ? 'Toutes les conversations de la plateforme. Vous pouvez répondre, retirer un message ou fermer une conversation.' : 'Échangez ici sans donner votre numéro. DulyAgrivia peut lire les conversations pour protéger acheteurs et producteurs.'}</p></div></div>
    {!isAdmin && <button type="button" className="primary" onClick={() => void openTarget('support', userId)}>✉ Écrire à DulyAgrivia</button>}
    {isAdmin && <form className="chatsearch" onSubmit={search}>
      <label>Écrire à un utilisateur<input value={query} maxLength={80} placeholder="Nom de la personne" onChange={e => { setQuery(e.target.value); setFound(null); }} /></label>
      <button className="secondary">Chercher</button>
      {found && (found.length ? found.map(f => <button type="button" key={f.id} className="secondary" onClick={() => { setFound(null); setQuery(''); void openTarget('support', f.id); }}>{f.full_name || 'Sans nom'} • {f.role}</button>) : <p className="muted">Aucun compte à ce nom.</p>)}
    </form>}
    {msg && <p className="notice" role="status">{msg}</p>}
    {rows === undefined && <p className="muted">Chargement des conversations…</p>}
    {rows === null && <div className="notice">Vos conversations ne sont pas chargées. Rien n’est effacé. <button type="button" className="secondary" onClick={() => { setRows(undefined); void loadList(); }}>Réessayer</button></div>}
    {rows && !rows.length && <p className="muted">Aucune conversation pour le moment. Une conversation s’ouvre depuis une proposition d’appel d’offres ou une commande payée.</p>}
    {rows && rows.map(r => <button type="button" key={r.id} className={'threadrow' + (r.unread ? ' unread' : '')} data-order={r.id.slice(0, 8)} onClick={() => open(r.id)}>
      <span className="threadtop"><b>{r.title}</b><small>{when(r.last_message_at)}</small></span>
      {r.who && <small className="muted">{r.who}</small>}
      <span className="threadlast">{r.last_body}</span>
      <span className="threadtags">
        {r.unread > 0 && <span className="badge green">{r.unread} non lu{r.unread > 1 ? 's' : ''}</span>}
        {r.reports > 0 && <span className="badge chatwarn">{r.reports} signalé{r.reports > 1 ? 's' : ''}</span>}
        {r.closed && <span className="badge">fermée</span>}
      </span>
    </button>)}
  </div>;
}
