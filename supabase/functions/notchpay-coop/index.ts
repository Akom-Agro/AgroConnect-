// Edge Function DulyAgrivia — notchpay-coop : FERMÉE (lot 113).
// Le paiement des ventes groupées passe par notchpay-order (avance puis solde). Cette ancienne adresse ne crée plus de paiement.
const CORS = { 'Access-Control-Allow-Origin': '*', 'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type', 'Access-Control-Allow-Methods': 'POST, OPTIONS' };

Deno.serve((req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS });
  return new Response(JSON.stringify({ error: 'Cette version de l’application est ancienne. Actualisez la page.' }), { status: 410, headers: { ...CORS, 'Content-Type': 'application/json' } });
});
