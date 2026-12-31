import React, { useEffect, useRef, useState } from 'react';

// Lecture à voix haute (synthèse vocale du téléphone) : aucun service externe, aucune clé, aucune donnée envoyée.
// La qualité et les langues dépendent des voix installées sur l'appareil (français en général disponible sur Android).

const supported = typeof window !== 'undefined' && 'speechSynthesis' in window && 'SpeechSynthesisUtterance' in window;

export function cleanForSpeech(raw: string): string {
  return String(raw || '')
    .replace(/[\u{1F000}-\u{1FFFF}\u{2600}-\u{27BF}\u{2B00}-\u{2BFF}\u{FE0F}]/gu, ' ')
    .replace(/[•·▪●]/g, ', ')
    .replace(/\s*\n\s*/g, '. ')
    .replace(/\s{2,}/g, ' ')
    .trim();
}

function pickVoice(): SpeechSynthesisVoice | undefined {
  const voices = window.speechSynthesis.getVoices();
  return voices.find(v => /^fr(-|_)?FR/i.test(v.lang)) || voices.find(v => /^fr/i.test(v.lang));
}

export function stopSpeaking() { if (supported) window.speechSynthesis.cancel(); }

export function speak(text: string, onEnd?: () => void): boolean {
  if (!supported) return false;
  const clean = cleanForSpeech(text);
  if (!clean) return false;
  window.speechSynthesis.cancel();
  // Découpage en phrases (certains téléphones coupent les textes longs).
  const parts = clean.match(/[^.!?;:]+[.!?;:]?/g) || [clean];
  const chunks: string[] = [];
  let cur = '';
  for (const p of parts) {
    if ((cur + p).length > 180 && cur) { chunks.push(cur); cur = p; } else cur += p;
  }
  if (cur.trim()) chunks.push(cur);
  const voice = pickVoice();
  chunks.forEach((c, i) => {
    const u = new SpeechSynthesisUtterance(c.trim());
    u.lang = voice?.lang || 'fr-FR';
    if (voice) u.voice = voice;
    u.rate = 0.95;
    if (i === chunks.length - 1) { u.onend = () => onEnd?.(); u.onerror = () => onEnd?.(); }
    window.speechSynthesis.speak(u);
  });
  return true;
}

// Bouton « Écouter » pour un texte donné (ex. résultat d'une analyse).
export function ListenButton({ text, label = 'Écouter' }: { text: string; label?: string }) {
  const [on, setOn] = useState(false);
  const [err, setErr] = useState('');
  useEffect(() => () => { stopSpeaking(); }, []);
  if (!supported) return null;
  return <span>
    <button type="button" className="ghost" aria-label={on ? 'Arrêter la lecture' : 'Écouter à voix haute'}
      onClick={() => {
        setErr('');
        if (on) { stopSpeaking(); setOn(false); return; }
        const ok = speak(text, () => setOn(false));
        if (ok) setOn(true); else setErr('Rien à lire.');
      }}>{on ? '⏹ Arrêter' : '🔊 ' + label}</button>
    {err && <small> {err}</small>}
  </span>;
}

// Bouton de la barre du haut (lot 137) : lit le contenu de l’écran affiché (zone .content).
export function PageReader({ screen }: { screen: string }) {
  const [on, setOn] = useState(false);
  const first = useRef(true);
  useEffect(() => { if (first.current) { first.current = false; return; } stopSpeaking(); setOn(false); }, [screen]);
  useEffect(() => () => { stopSpeaking(); }, []);
  if (!supported) return null;
  return <button type="button" className="pagereader" aria-label={on ? 'Arrêter la lecture' : 'Écouter cette page'}
    onClick={() => {
      if (on) { stopSpeaking(); setOn(false); return; }
      const el = document.querySelector('.content') as HTMLElement | null;
      const txt = el ? el.innerText : '';
      if (speak(txt, () => setOn(false))) setOn(true);
    }}>{on ? '⏹' : '🔊'}<span>{on ? 'Arrêter' : 'Écouter'}</span></button>;
}

// Dictée vocale : transforme la voix en texte dans un champ (reconnaissance vocale du navigateur Chrome/Android).
// Attention : sur Chrome, l'audio est traité par le service de reconnaissance du navigateur (Google), pas par DulyAgrivia.
const SR: any = typeof window !== 'undefined' ? ((window as any).SpeechRecognition || (window as any).webkitSpeechRecognition) : null;

export function DictateButton({ onText, current = '', max = 300 }: { onText: (t: string) => void; current?: string; max?: number }) {
  const [on, setOn] = useState(false);
  const [err, setErr] = useState('');
  const rec = useRef<any>(null);
  useEffect(() => () => { try { rec.current?.abort(); } catch { /* rien */ } }, []);
  if (!SR) return null;
  const HELP_MIC = 'Micro bloqué pour ce site. Touchez le cadenas (ou ⋮ > Infos du site) à côté de l’adresse > Autorisations > Micro > Autoriser, puis actualisez la page.';
  function listen() {
    try {
      const r = new SR();
      r.lang = 'fr-FR'; r.interimResults = false; r.maxAlternatives = 1; r.continuous = false;
      r.onresult = (e: any) => {
        const said = String(e.results?.[0]?.[0]?.transcript || '').trim();
        if (said) onText(((current ? current + ' ' : '') + said).slice(0, max));
      };
      r.onerror = (e: any) => {
        setOn(false);
        const c = e?.error;
        setErr(c === 'not-allowed' ? HELP_MIC
          : c === 'service-not-allowed' ? 'Le service vocal du téléphone est désactivé ou indisponible. Vérifiez que l’appli « Google » est activée et à jour, puis réessayez.'
          : c === 'audio-capture' ? 'Aucun micro détecté sur ce téléphone.'
          : c === 'network' ? 'Pas de connexion Internet : la dictée en a besoin.'
          : c === 'no-speech' ? 'Rien entendu, réessayez.'
          : c === 'aborted' ? ''
          : 'Dictée indisponible (' + String(c || 'inconnue') + ').');
      };
      r.onend = () => setOn(false);
      rec.current = r; r.start(); setOn(true);
    } catch { setOn(false); setErr('Dictée indisponible.'); }
  }
  async function start() {
    setErr('');
    // Demande d'abord l'autorisation du micro : c'est ce qui fait apparaître la fenêtre « Autoriser le micro ».
    try {
      if (navigator.mediaDevices?.getUserMedia) {
        const st = await navigator.mediaDevices.getUserMedia({ audio: true });
        st.getTracks().forEach(t => t.stop());
      }
    } catch (e: any) {
      const n = e?.name;
      if (n === 'NotFoundError' || n === 'DevicesNotFoundError') { setErr('Aucun micro détecté sur ce téléphone.'); return; }
      if (n === 'NotReadableError') { setErr('Le micro est utilisé par une autre application. Fermez-la et réessayez.'); return; }
      setErr(HELP_MIC); return;
    }
    listen();
  }
  return <span>
    <button type="button" className="ghost dictate" aria-label={on ? 'Arrêter la dictée' : 'Dicter à la voix'}
      onClick={() => { if (on) { try { rec.current?.stop(); } catch { /* rien */ } setOn(false); } else start(); }}>
      {on ? '⏹ J’écoute… (toucher pour arrêter)' : '🎤 Dicter'}</button>
    {err && <small> {err}</small>}
  </span>;
}
