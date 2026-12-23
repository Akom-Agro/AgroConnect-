// Alarme de travail de l'ouvrier (lot 136).
// Elle sonne tant qu'une tâche du jour (ou en retard) n'est pas terminée. « Commencer » donne une heure de calme.
// Limite : un site web ne peut sonner sans arrêt que lorsqu'il est ouvert ; application fermée, voir push.ts.
import React, { useEffect, useState } from 'react';
import { lateText } from './late';
import { disablePush, enablePush, pushState, refreshPush, type PushState } from './push';

type Row = { id: string; title: string; status: string; due_date: string | null; started_at?: string | null; created_at?: string | null };

export const TASKS_CHANGED = 'duly-tasks-changed';
export const tasksChanged = () => window.dispatchEvent(new Event(TASKS_CHANGED));

const START_HOUR = 6, END_HOUR = 20;       // la nuit, silence
const EVERY_MS = 10000;                    // une sonnerie toutes les 10 secondes
const PAUSE_MS = 60 * 60 * 1000;           // calme après « Commencer »

const today = () => new Date().toLocaleDateString('sv-SE');

export function dueNow(rows: Row[], now = Date.now()): Row[] {
  const d = today();
  return rows.filter((t) => !!t.due_date && t.due_date <= d
    && (t.status === 'pending' || (t.status === 'in_progress' && now - Date.parse(t.started_at || t.created_at || '') >= PAUSE_MS)));
}

export const daytime = (hour = new Date().getHours()) => hour >= START_HOUR && hour < END_HOUR;

// ---------- Son : fabriqué par le téléphone, aucun fichier à charger ----------
let audio: AudioContext | null = null;

// Les navigateurs n'autorisent le son qu'après un toucher de la personne.
function unlock() {
  try {
    const A = window.AudioContext || (window as any).webkitAudioContext;
    if (!A) return;
    if (!audio) audio = new A();
    if (audio.state === 'suspended') audio.resume();
  } catch { /* pas de son sur cet appareil */ }
}

const soundReady = () => !!audio && audio.state === 'running';

export function ring(): boolean {
  if (!audio || audio.state !== 'running') return false;
  const t0 = audio.currentTime;
  for (let i = 0; i < 8; i++) {
    const o = audio.createOscillator(), g = audio.createGain(), t = t0 + i * 0.22;
    o.type = 'square';
    o.frequency.value = i % 2 ? 740 : 990;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.9, t + 0.02);
    g.gain.exponentialRampToValueAtTime(0.0001, t + 0.2);
    o.connect(g).connect(audio.destination);
    o.start(t);
    o.stop(t + 0.21);
  }
  try { navigator.vibrate?.([500, 200, 500, 200, 500]); } catch { /* sans vibreur */ }
  return true;
}

// ---------- Bandeau visible sur toutes les pages de l'ouvrier ----------
export function TaskAlarm({ db, userId, screen, openTasks }: { db: any; userId: string; screen: string; openTasks: () => void }) {
  const [rows, setRows] = useState<Row[]>([]);
  const [sound, setSound] = useState(soundReady());
  const [, setTick] = useState(0);

  async function load() {
    if (!db) return;
    const { data, error } = await db.from('tasks').select('id,title,status,due_date,started_at,created_at')
      .eq('assigned_to', userId).in('status', ['pending', 'in_progress']).order('due_date');
    // Sans réseau, on garde la dernière liste connue : l'alarme ne s'arrête pas toute seule.
    if (!error) setRows((data || []) as Row[]);
  }

  useEffect(() => {
    load();
    const again = () => { if (document.visibilityState === 'visible') load(); setTick((x) => x + 1); };
    const timer = window.setInterval(again, 60000);
    document.addEventListener('visibilitychange', again);
    window.addEventListener(TASKS_CHANGED, load);
    return () => { window.clearInterval(timer); document.removeEventListener('visibilitychange', again); window.removeEventListener(TASKS_CHANGED, load); };
  }, [userId]);

  // Chaque changement de page relit la liste (tâche commencée ou terminée).
  useEffect(() => { load(); }, [screen]);

  useEffect(() => { refreshPush(db); }, [userId]);

  // Toucher une notification du téléphone ouvre « Mes tâches ».
  useEffect(() => {
    const sw = typeof navigator !== 'undefined' ? navigator.serviceWorker : undefined;
    if (!sw) return;
    const on = (e: MessageEvent) => { if (e.data?.type === 'duly-open') { openTasks(); load(); } };
    sw.addEventListener('message', on);
    return () => sw.removeEventListener('message', on);
  }, [userId]);

  const due = dueNow(rows);
  const active = due.length > 0 && daytime();

  useEffect(() => {
    if (!active) return;
    const touch = () => { unlock(); window.setTimeout(() => setSound(soundReady()), 150); };
    window.addEventListener('pointerdown', touch);
    const timer = window.setInterval(() => { setSound(soundReady()); ring(); }, EVERY_MS);
    return () => { window.removeEventListener('pointerdown', touch); window.clearInterval(timer); };
  }, [active]);

  if (!due.length) return null;
  return <div className="taskalarm" role="alert">
    <b>⏰ {due.length} {due.length > 1 ? 'travaux à faire' : 'travail à faire'}</b>
    <ul>{due.slice(0, 3).map((t) => <li key={t.id}>{t.title}{lateText(t) ? <em> — {lateText(t)}</em> : null}</li>)}</ul>
    {due.length > 3 && <small>et {due.length - 3} autre(s).</small>}
    <div className="taskalarm-actions">
      {screen !== 'tasks' && <button type="button" className="primary" onClick={openTasks}>Voir mes tâches</button>}
      {active && !sound && <button type="button" className="secondary" onClick={() => { unlock(); window.setTimeout(() => setSound(ring()), 150); }}>🔔 Activer la sonnerie</button>}
    </div>
    <small>{active
      ? 'La sonnerie continue jusqu’à « Terminer ». « Commencer » donne une heure de calme.'
      : 'Il fait nuit : la sonnerie reprend à 6 h.'}</small>
  </div>;
}

// ---------- Réglages sur l'accueil de l'ouvrier ----------
export function AlertSettings({ db }: { db: any }) {
  const [state, setState] = useState<PushState>('off');
  const [msg, setMsg] = useState('');
  const [busy, setBusy] = useState(false);
  useEffect(() => { pushState().then(setState); }, []);

  async function on() {
    setBusy(true); setMsg('');
    const err = await enablePush(db);
    setBusy(false);
    setMsg(err || '✅ Ce téléphone recevra les rappels, même application fermée.');
    setState(await pushState());
  }
  async function off() {
    setBusy(true); setMsg('');
    await disablePush(db);
    setBusy(false);
    setState(await pushState());
  }
  function test() {
    unlock();
    window.setTimeout(() => { if (!ring()) setMsg('Le son est bloqué sur cet appareil. Montez le volume, puis réessayez.'); else setMsg(''); }, 150);
  }

  return <div className="alertsettings">
    <div className="taskalarm-actions">
      <button type="button" className="secondary" onClick={test}>🔔 Écouter la sonnerie</button>
      {state === 'on'
        ? <button type="button" className="secondary" disabled={busy} onClick={off}>Arrêter les alertes du téléphone</button>
        : <button type="button" className="primary" disabled={busy || state === 'unsupported'} onClick={on}>{busy ? 'Patientez…' : '📳 Activer les alertes du téléphone'}</button>}
    </div>
    {msg && <div className="notice">{msg}</div>}
    <p className="muted">
      {state === 'on' ? 'Alertes du téléphone : activées. ' : state === 'unsupported' ? 'Ce navigateur ne reçoit pas les alertes : ouvrez le site avec Chrome. ' : state === 'denied' ? 'Notifications bloquées : cadenas à côté de l’adresse > Autorisations > Notifications. ' : ''}
      Application ouverte : ça sonne sans arrêt. Application fermée : une notification toutes les 30 minutes, de 6 h à 18 h 35, tant que le travail n’est pas terminé.
    </p>
  </div>;
}
