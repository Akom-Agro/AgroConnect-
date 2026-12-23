// Empêche qu'un double toucher (réseau lent) enregistre deux fois le même formulaire.
// Un renvoi est bloqué seulement s'il porte exactement les mêmes valeurs, moins de 1,5 s après le précédent.
const recent = new WeakMap<HTMLFormElement, { sig: string; at: number }>();

export function formSignature(form: HTMLFormElement): string {
  return Array.from(form.elements).map(el => {
    const input = el as HTMLInputElement;
    if (input.type === 'checkbox' || input.type === 'radio') return input.checked ? '1' : '0';
    if (input.type === 'file') return Array.from(input.files || []).map(f => `${f.name}:${f.size}`).join(',');
    return typeof input.value === 'string' ? input.value : '';
  }).join('\u0001');
}

export function installAntiDoubleSubmit(windowMs = 1500): void {
  document.addEventListener('submit', event => {
    const form = event.target;
    if (!(form instanceof HTMLFormElement)) return;
    const sig = formSignature(form);
    const now = Date.now();
    const last = recent.get(form);
    if (last && last.sig === sig && now - last.at < windowMs) {
      event.preventDefault();
      event.stopPropagation();
      return;
    }
    recent.set(form, { sig, at: now });
  }, true);
}
