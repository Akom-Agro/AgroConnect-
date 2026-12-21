// Edge Function DulyAgrivia — diagnose-image (v4 : erreurs explicites + modèle de repli)
// La clé ANTHROPIC_API_KEY ne vit JAMAIS dans le frontend : uniquement ici, en secret de cette fonction.
import "jsr:@supabase/functions-js/edge-runtime.d.ts";
import { createClient } from "jsr:@supabase/supabase-js@2";

const ANTHROPIC_API_KEY = Deno.env.get("ANTHROPIC_API_KEY");
const SUPABASE_URL = Deno.env.get("SUPABASE_URL")!;
const SUPABASE_ANON_KEY = Deno.env.get("SUPABASE_ANON_KEY")!;
const MODEL = "claude-sonnet-4-6";

// V4-3 : réponse CORS (requête OPTIONS du navigateur) — sans elle l'appel depuis le site est bloqué.
const CORS = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
function json(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), { status, headers: { ...CORS, "Content-Type": "application/json", "Connection": "keep-alive" } });
}

Deno.serve(async (req: Request) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: CORS });
  if (req.method !== "POST") return json({ error: "method_not_allowed" }, 405);

  const authHeader = req.headers.get("Authorization") ?? "";
  const supabase = createClient(SUPABASE_URL, SUPABASE_ANON_KEY, { global: { headers: { Authorization: authHeader } } });
  const { data: userData, error: userErr } = await supabase.auth.getUser();
  if (userErr || !userData?.user) return json({ error: "unauthorized" }, 401);
  const user = userData.user;

  if (!ANTHROPIC_API_KEY) {
    return json({ error: "not_configured", message: "Le service de diagnostic IA n'est pas encore activé sur ce serveur (clé API manquante)." }, 503);
  }

  let body: any;
  try { body = await req.json(); } catch { return json({ error: "invalid_body" }, 400); }
  const { imageBase64, mediaType, sector, note, field_id } = body ?? {};
  if (!imageBase64 || !mediaType || !sector) return json({ error: "missing_fields" }, 400);
  if (!["image/jpeg", "image/png", "image/webp"].includes(mediaType)) return json({ error: "unsupported_media_type" }, 400);
  if (!["agriculture", "elevage"].includes(sector)) return json({ error: "invalid_sector" }, 400);

  const schemaDesc = "Réponds UNIQUEMENT en JSON valide, sans texte autour, avec exactement ces clés : " +
    "condition_label (nom court du problème probable, ou \"Aucune anomalie visible\" si tout semble sain), " +
    "confidence (\"faible\", \"moyenne\" ou \"elevee\"), " +
    "recommendation (2-3 phrases d'explication générale et de conseils de prévention, concrètes et actionnables), " +
    "treatment (un OBJET, jamais une simple chaîne, avec les sous-clés : product_type = type de produit/traitement recommandé en langage courant ; ou null si aucune anomalie n'est visible. dosage = indication GÉNÉRALE de dosage/fréquence en langage courant, sans jamais inventer un dosage chiffré précis pour une marque spécifique que tu ne connais pas réellement ; si incertain, dis-le explicitement. precautions = précautions d'usage et signaux qui imposent de consulter un professionnel), " +
    "disclaimer (rappel bref que c'est une estimation indicative, jamais un diagnostic certifié).";

  const systemPrompt = sector === "agriculture"
    ? `Tu es un assistant agronomique pour des producteurs au Cameroun/Afrique centrale (AgroDoctor DulyAgrivia). On te montre une photo de plante/culture. ${schemaDesc}`
    : `Tu es un assistant vétérinaire pour des éleveurs au Cameroun/Afrique centrale (VétoDoctor DulyAgrivia). On te montre une photo d'un animal d'élevage. ${schemaDesc}`;

  const userText = note ? `Note du producteur : ${note}` : "Analyse cette photo.";

  let aiJson: any;
  let rawText = "";
  // Lot 79 : on essaie le modèle principal puis un modèle de repli si le premier n'existe pas (404).
  const MODELS = [MODEL, "claude-sonnet-5-5"];
  let usedModel = MODEL;
  try {
    let resp: Response | null = null;
    for (const m of MODELS) {
      usedModel = m;
      resp = await fetch("https://api.anthropic.com/v1/messages", {
        method: "POST",
        headers: { "content-type": "application/json", "x-api-key": ANTHROPIC_API_KEY, "anthropic-version": "2023-06-01" },
        body: JSON.stringify({
          model: m, max_tokens: 700, system: systemPrompt,
          messages: [{ role: "user", content: [
            { type: "image", source: { type: "base64", media_type: mediaType, data: imageBase64 } },
            { type: "text", text: userText },
          ] }],
        }),
      });
      if (resp.status !== 404) break;
    }
    if (!resp || !resp.ok) {
      const status = resp ? resp.status : 0;
      const errBody = resp ? await resp.text() : "";
      // Journal serveur seulement (jamais la clé) : permet de comprendre la cause réelle.
      console.error("diagnose-image upstream", status, usedModel, errBody.slice(0, 400));
      const low = errBody.toLowerCase();
      let code = "upstream_error";
      let message = "Le service d'analyse a refusé la demande. Réessayez plus tard.";
      if (low.includes("credit balance") || low.includes("billing")) { code = "credit_insufficient"; message = "Le crédit du compte d'analyse IA est épuisé ou pas encore activé. L'administrateur doit approvisionner le compte Anthropic."; }
      else if (status === 401 || status === 403) { code = "invalid_api_key"; message = "La clé du service d'analyse IA est refusée. L'administrateur doit vérifier la clé."; }
      else if (status === 404) { code = "model_unavailable"; message = "Le modèle d'analyse IA n'est pas disponible. L'administrateur doit le mettre à jour."; }
      else if (status === 429) { code = "rate_limited"; message = "Le service d'analyse est très sollicité. Réessayez dans une minute."; }
      else if (status === 413 || low.includes("too large") || low.includes("image")) { code = "image_rejected"; message = "L'image a été refusée par le service d'analyse. Essayez une autre photo, plus nette."; }
      return json({ error: code, upstream_status: status, message }, 502);
    }
    const data = await resp.json();
    rawText = (data.content || []).map((b: any) => b.text || "").join("\n");
    aiJson = JSON.parse(rawText.replace(/```json|```/g, "").trim());
  } catch (e) {
    console.error("diagnose-image analysis_failed", String(e).slice(0, 300));
    return json({ error: "analysis_failed", message: "La réponse du service d'analyse n'a pas pu être lue. Réessayez avec une autre photo.", raw: rawText.slice(0, 200) }, 502);
  }

  const confidence = ["faible", "moyenne", "elevee"].includes(aiJson.confidence) ? aiJson.confidence : "faible";
  const treatment = (aiJson.treatment && typeof aiJson.treatment === "object") ? aiJson.treatment : {};

  const { data: inserted, error: insertErr } = await supabase.from("ai_diagnoses").insert({
    user_id: user.id,
    sector,
    field_id: field_id ?? null,
    condition_label: aiJson.condition_label ?? null,
    confidence,
    recommendation: aiJson.recommendation ?? null,
    treatment_product: treatment.product_type ?? null,
    treatment_dosage: treatment.dosage ?? null,
    treatment_precautions: treatment.precautions ?? null,
    raw_response: aiJson,
    model: usedModel,
  }).select().single();

  if (insertErr) return json({ error: "save_failed", message: insertErr.message }, 500);
  return json({ result: inserted });
});
