// Retard d'une tâche, en jours. La date prévue ne se change pas (migration V4-52) :
// fini le jour prévu = à l'heure ; à partir du lendemain = en retard.
type Task = { status: string; due_date?: string | null; completed_at?: string | null };

// AAAA-MM-JJ selon l'heure du téléphone.
const dayOf = (v: string | number) => new Date(v).toLocaleDateString('sv-SE');
const daysBetween = (from: string, to: string) => Math.round((Date.parse(to + 'T00:00:00Z') - Date.parse(from + 'T00:00:00Z')) / 86400000);

export function lateText(t: Task): string {
  if (!t.due_date) return '';
  const open = t.status === 'pending' || t.status === 'in_progress';
  const end = open ? dayOf(Date.now()) : t.status === 'completed' && t.completed_at ? dayOf(t.completed_at) : '';
  if (!end) return '';
  const n = daysBetween(t.due_date, end);
  if (!(n >= 1)) return '';
  const days = `${n} jour${n > 1 ? 's' : ''}`;
  return open ? `En retard de ${days}` : `Faite avec ${days} de retard`;
}
