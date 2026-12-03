import { useRef, useState } from 'react';
import { useAppDialog } from '../../lib/AppDialogContext';
import { Loader2, Minus } from 'lucide-react';
import { supabase } from '../../lib/supabase';

type Props = {
  code: string;
  awardId: string;
  recipientName: string;
  copies: number;
  onSaved: (remaining: number) => void;
};

export default function RevokeAchievementCopies({ code, awardId, recipientName, copies, onSaved }: Props) {
  const { toast } = useAppDialog();
  const [busy, setBusy] = useState(false);
  const sending = useRef(false);
  const request = useRef<{ expected: number; id: string } | null>(null);

  async function revoke() {
    if (sending.current) return;
    if (request.current?.expected !== copies) {
      request.current = { expected: copies, id: crypto.randomUUID() };
    }
    sending.current = true;
    setBusy(true);
    try {
      const { data, error } = await supabase.rpc('revoke_repeatable_copies', {
        p_code: code, p_award_id: awardId, p_expected: copies,
        p_quantity: 1, p_request_id: request.current.id,
      });
      if (error || !data?.ok) throw new Error(error?.message ?? 'Не удалось отозвать копии');
      if (data.remaining === 0) toast('Последняя копия отозвана', 'success');
      onSaved(data.remaining);
    } catch (error) {
      toast(error instanceof Error ? error.message : 'Не удалось отозвать копии', 'error');
    } finally {
      sending.current = false;
      setBusy(false);
    }
  }

  const label = `Отозвать одну копию · ${recipientName}`;
  return (
    <button type="button" aria-label={label} title={label} disabled={busy}
      onClick={(event) => { if (event.detail <= 1) void revoke(); }}
      className="group inline-grid h-11 w-11 shrink-0 place-items-center rounded-lg focus-visible:outline-violet-300 disabled:opacity-50">
      <span className="grid h-7 w-7 place-items-center rounded-lg border border-white/15 bg-white/5 text-slate-300 group-hover:border-rose-400/40 group-hover:text-rose-300">
        {busy ? <Loader2 className="h-4 w-4 animate-spin" aria-hidden /> : <Minus className="h-4 w-4" aria-hidden />}
      </span>
    </button>
  );
}
