// Texte saisi par un utilisateur placé dans du HTML (bulles de la carte Leaflet) : on neutralise les balises.
export function escapeHtml(value: unknown): string {
  return String(value ?? '').replace(/[&<>"']/g, c => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' }[c] as string));
}

// Affichage à la française (virgule décimale). Ne pas utiliser pour une valeur de champ de saisie ou d'enregistrement.
export function frNum(value: unknown, decimals = 2): string {
  return Number(value || 0).toLocaleString('fr-FR', { minimumFractionDigits: decimals, maximumFractionDigits: decimals });
}
