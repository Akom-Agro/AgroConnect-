// Messages d'erreur du serveur (en anglais technique) remplacés par des phrases claires en français.
// Seul le texte change : le code d'erreur et le statut HTTP restent ceux du serveur.
const RULES: [RegExp, string][] = [
  [/len_v449_|value too long/i, 'Texte trop long : raccourcissez-le.'],
  [/violates check constraint/i, 'Valeur refusée (nombre négatif, trop grand ou hors limite). Vérifiez votre saisie.'],
  [/row-level security|permission denied/i, 'Action non autorisée pour votre compte.'],
  [/duplicate key|resource already exists/i, 'Cet élément existe déjà.'],
  [/violates foreign key constraint/i, 'Impossible : cet élément est encore utilisé ailleurs.'],
  [/violates not-null constraint/i, 'Un champ obligatoire est vide.'],
  [/invalid input syntax|out of range/i, 'Valeur saisie invalide.'],
  [/JSON object requested/i, 'Élément introuvable.'],
  [/invalid login credentials/i, 'Identifiant ou mot de passe incorrect.'],
  [/email not confirmed/i, 'Adresse e-mail pas encore confirmée : ouvrez le lien reçu par e-mail.'],
  [/already (been )?registered/i, 'Cette adresse a déjà un compte. Connectez-vous ou utilisez « Mot de passe oublié ».'],
  [/different from the old password/i, 'Choisissez un mot de passe différent de l’ancien.'],
  [/password should|weak password/i, 'Mot de passe trop faible : au moins 8 caractères, avec une minuscule, une majuscule, un chiffre et un symbole (ex. ! ? @).'],
  [/rate limit|only request this after|too many requests/i, 'Trop d’essais rapprochés. Patientez une minute puis réessayez.'],
  [/unable to validate email|email address .* is invalid/i, 'Adresse e-mail invalide.'],
  [/database error saving new user/i, 'Inscription impossible pour le moment. Réessayez ou contactez l’équipe.'],
  [/session missing|jwt expired/i, 'Session expirée : reconnectez-vous.'],
  [/maximum allowed size/i, 'Fichier trop lourd.'],
  [/mime type/i, 'Type de fichier non accepté.'],
];

export function frMessage(message: string): string {
  const rule = RULES.find(([re]) => re.test(message));
  return rule ? rule[1] : message;
}

// Signal émis quand une lecture de données échoue (voir neterror.tsx).
export const LOAD_ERROR = 'duly:load-error';

export const frFetch: typeof fetch = async (input, init) => {
  const url = typeof input === 'string' ? input : input instanceof URL ? input.href : input.url;
  const method = (init?.method || (typeof input === 'object' && 'method' in input ? input.method : 'GET')).toUpperCase();
  const isRead = (method === 'GET' || method === 'HEAD') && url.includes('/rest/v1/');
  let res: Response;
  try { res = await fetch(input, init); }
  catch (e: any) {
    if (e?.name === 'AbortError') throw e;
    if (isRead) window.dispatchEvent(new CustomEvent(LOAD_ERROR, { detail: 'network' }));
    const err = new Error('vérifiez votre connexion Internet puis réessayez.'); err.name = 'Connexion impossible';
    throw err;
  }
  // 406 = « aucune ligne » pour une lecture d'un seul élément : ce n'est pas une panne.
  if (isRead && !res.ok && res.status !== 406) window.dispatchEvent(new Event(LOAD_ERROR));
  if (res.ok || !/\/(rest|auth|storage)\/v1\//.test(url)) return res;
  try {
    const body = await res.clone().json();
    let changed = false;
    for (const key of ['message', 'msg', 'error_description']) {
      if (typeof body?.[key] !== 'string') continue;
      const next = frMessage(body[key]);
      if (next !== body[key]) { body[key] = next; changed = true; }
    }
    if (!changed) return res;
    const headers = new Headers(res.headers); headers.delete('content-length'); headers.delete('content-encoding');
    return new Response(JSON.stringify(body), { status: res.status, statusText: res.statusText, headers });
  } catch { return res; }
};
