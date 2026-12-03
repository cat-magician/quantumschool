import { useRef, useState } from 'react';
import { useAppDialog } from '../../lib/AppDialogContext';
import { achievementStacks } from '../../lib/achievementUtils';
import { supabase } from '../../lib/supabase';
import type { AchievementDefinition } from '../../lib/types';

type Props = {
  definition: AchievementDefinition;
  awardId: string;
  recipientName: string;
  copies: number;
  onSaved: () => void;
};

export default function RevokeAchievementCopies({ definition, awardId, recipientName, copies, onSaved }: Props) {
  const { toast } = useAppDialog();
  const [open, setOpen] = useState(false);
  const [amount, setAmount] = useState('1');
  const [busy, setBusy] = useState(false);
  const sending = useRef(false);
  const requestId = useRef('');
  const quantity = Number(amount);
  const valid = Number.isInteger(quantity) && quantity > 0 && quantity <= copies;
  const remaining = copies - quantity;
  const stacks = valid ? achievementStacks(definition, remaining) : [];

  async function revoke() {
    if (!valid || sending.current) return;
    sending.current = true;
    setBusy(true);
    try {
      const { data, error } = await supabase.rpc('revoke_repeatable_copies', {
        p_code: definition.code, p_award_id: awardId, p_expected: copies,
        p_quantity: quantity, p_request_id: requestId.current,
      });
      if (error || !data?.ok) throw new Error(error?.message ?? 'Не удалось отозвать копии');
      toast(`Отозвано копий: ${quantity}. Осталось: ${data.remaining}.`, 'success');
      setOpen(false);
      onSaved();
    } catch (error) {
      toast(error instanceof Error ? error.message : 'Не удалось отозвать копии', 'error');
    } finally {
      sending.current = false;
      setBusy(false);
    }
  }

  if (!open) return <button type="button" className="mt-1 min-h-11 text-sm text-rose-300 hover:text-rose-200"
    onClick={() => { requestId.current = crypto.randomUUID(); setAmount('1'); setOpen(true); }}>Отозвать копии</button>;

  return <form className="mt-2 space-y-3 rounded-xl border border-rose-400/20 p-3" onSubmit={(e) => { e.preventDefault(); void revoke(); }}>
    <label className="block text-sm text-slate-200">Сколько копий первого уровня отозвать у {recipientName}?
      <input type="number" min={1} max={copies} step={1} required disabled={busy} value={amount}
        onChange={(e) => { setAmount(e.target.value); requestId.current = crypto.randomUUID(); }}
        className="mt-2 block w-28 rounded-lg border border-white/15 bg-slate-950 px-3 py-2 text-white" />
    </label>
    <p aria-live="polite" className="text-sm text-slate-300">{!valid ? `Введите число от 1 до ${copies}.`
      : remaining === 0 ? 'После отзыва эта награда исчезнет из коллекции.'
      : `После отзыва в коллекции: ${stacks.map((s) => `«${s.title}» — ${s.quantity} шт.`).join(', ')}.`}</p>
    <div className="flex flex-wrap gap-2">
      <button type="submit" disabled={!valid || busy} className="min-h-11 rounded-xl bg-rose-700 px-3 text-sm text-white disabled:opacity-50">Подтвердить отзыв</button>
      <button type="button" disabled={busy} onClick={() => setOpen(false)} className="min-h-11 rounded-xl px-3 text-sm text-slate-300">Оставить как есть</button>
    </div>
  </form>;
}
