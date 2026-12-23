// Zone de production et filtres du Marché (lot 138, cahier des charges §7 et §14).
// La zone est saisie par le vendeur : aucune position GPS n'est utilisée ni publiée.
import React, { useState } from 'react';

export const REGIONS = ['Adamaoua', 'Centre', 'Est', 'Extrême-Nord', 'Littoral', 'Nord', 'Nord-Ouest', 'Ouest', 'Sud', 'Sud-Ouest', 'Hors du Cameroun'];
export const LOCALITY_MAX = 60;

export type MarketFilter = { region: string; minKg: string; before: string; status: string };
export const NO_FILTER: MarketFilter = { region: '', minKg: '', before: '', status: '' };

type Zoned = { region?: string | null; locality?: string | null };
type Filterable = Zoned & {
  volume_kg: number; status: string; available_from: string | null; product_name?: string | null;
  crops?: { name: string } | null; livestock_types?: { name: string } | null;
};

export const zoneText = (l: Zoned): string => [l.region, l.locality].filter(Boolean).join(' • ');

// Minuscules sans accents : « mais » trouve « Maïs ».
const plain = (s: string): string => s.normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase().trim();

// « 1 500 » ou « 2,5 » saisis sur un clavier français. Saisie illisible ou négative = pas de filtre.
export function parseKg(v: string): number | null {
  const s = v.replace(/\s/g, '').replace(',', '.');
  if (!s) return null;
  const n = Number(s);
  return Number.isFinite(n) && n > 0 ? n : null;
}

export function filterListings<T extends Filterable>(rows: T[], q: string, f: MarketFilter): T[] {
  const words = plain(q).split(/\s+/).filter(Boolean);
  const min = parseKg(f.minKg);
  return rows.filter(l => {
    const text = plain([l.crops?.name, l.livestock_types?.name, l.product_name, l.region, l.locality].filter(Boolean).join(' '));
    if (!words.every(w => text.includes(w))) return false;
    if (f.region && l.region !== f.region) return false;
    if (f.status && l.status !== f.status) return false;
    if (min !== null && !(Number(l.volume_kg) >= min)) return false;
    // « Disponible au plus tard le » : une offre sans date n'est gardée que si elle est disponible maintenant.
    if (f.before && !(l.available_from ? l.available_from.slice(0, 10) <= f.before : l.status === 'disponible_maintenant')) return false;
    return true;
  });
}

export function MarketFilters({ q, setQ, filter, setFilter, statusLabels, shown, total }: {
  q: string; setQ: (v: string) => void; filter: MarketFilter; setFilter: (f: MarketFilter) => void;
  statusLabels: Record<string, string>; shown: number; total: number;
}) {
  const [open, setOpen] = useState(false);
  const count = [filter.region, parseKg(filter.minKg), filter.before, filter.status].filter(Boolean).length;
  const set = (k: keyof MarketFilter, v: string) => setFilter({ ...filter, [k]: v });
  const clear = () => { setQ(''); setFilter(NO_FILTER); };
  return <div className="mfilters">
    <div className="searchrow"><div className="search">⌕<input type="search" aria-label="Rechercher une offre" value={q} onChange={e => setQ(e.target.value)} placeholder="Produit ou ville…" maxLength={80} /></div></div>
    <button type="button" className="secondary wide" aria-expanded={open} onClick={() => setOpen(!open)}>{open ? 'Masquer les filtres' : 'Filtrer les offres'}{count > 0 ? ` (${count})` : ''}</button>
    {open && <div className="mfilters-panel">
      <label>Zone de production<select value={filter.region} onChange={e => set('region', e.target.value)}><option value="">Toutes les zones</option>{REGIONS.map(r => <option key={r} value={r}>{r}</option>)}</select></label>
      <label>Quantité annoncée au moins (kg)<input inputMode="decimal" value={filter.minKg} onChange={e => set('minKg', e.target.value)} placeholder="Ex. : 500" maxLength={12} /></label>
      <label>Disponible au plus tard le<input type="date" value={filter.before} onChange={e => set('before', e.target.value)} /></label>
      <label>Statut<select value={filter.status} onChange={e => set('status', e.target.value)}><option value="">Tous les statuts</option>{Object.entries(statusLabels).map(([k, v]) => <option key={k} value={k}>{v}</option>)}</select></label>
    </div>}
    {(count > 0 || q.trim() !== '') && <div className="mfilters-result"><span className="muted" role="status">{shown} offre{shown > 1 ? 's' : ''} sur {total}</span><button type="button" className="linkbtn" onClick={clear}>Tout effacer</button></div>}
  </div>;
}
