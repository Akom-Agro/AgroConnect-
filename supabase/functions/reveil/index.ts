// Edge Function « reveil » (lot 146) — déployée sur AgroConnect ET sur le CFE (verify_jwt désactivé).
// But : une petite lecture de la base, pour éviter la mise en pause d'un projet Supabase gratuit après 7 jours sans activité.
// Sécurité : aucune clé dans l'appel, aucune donnée renvoyée (seulement { ok }), aucune écriture.
import { createClient } from 'npm:@supabase/supabase-js@2';

const rep = (b: unknown, s = 200) => new Response(JSON.stringify(b), { status: s, headers: { 'Content-Type': 'application/json', 'Cache-Control': 'no-store' } });

Deno.serve(async (req) => {
  if (req.method !== 'GET' && req.method !== 'POST') return rep({ ok: false }, 405);
  const url = Deno.env.get('SUPABASE_URL')!;
  const table = url.includes('anpqemhipazuljpsayrn') ? 'evenements_recus' : 'profiles';
  const db = createClient(url, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!, { auth: { persistSession: false } });
  const { error } = await db.from(table).select('id', { count: 'exact', head: true });
  if (error) { console.error('reveil', table, error.message); return rep({ ok: false }, 500); }
  return rep({ ok: true });
});
