import { useRef, useState } from 'react';
import { useAppDialog } from '../../lib/AppDialogContext';
import { Loader2, Minus, Plus } from 'lucide-react';
import { supabase } from '../../lib/supabase';

type Props = {
  code: string;
  awardId: string;
  recipientName: string;
  copies: number;
  onSaved: (remaining: number, earnedAt?: string) => void;
};

type Action = 'add' | 'revoke';

export default function AchievementCopyControls({ code, awardId, recipientName, copies, onSaved }: Props) {
  const { toast } = useAppDialog();
  const [busy, setBusy] = useState<Action | null>(null);
  const sending = useRef(false);
  const request = useRef<{ action: Action; expected: number; id: string } | null>(null);

  async function change(action: Action) {
    if (sending.current) return;
    if (request.current?.expected !== copies || request.current.action !== action) {
      request.current = { action, expected: copies, id: crypto.randomUUID() };
    }
    sending.current = true;
    setBusy(action);
    try {
      const args = { p_code: code, p_award_id: awardId, p_request_id: request.current.id };
      const { data, error } = action === 'add'
        ? await supabase.rpc('grant_one_achievement_copy', args)
        : await supabase.rpc('revoke_repeatable_copies', { ...args, p_expected: copies, p_quantity: 1 });
      if (error || !data?.ok) throw new Error(error?.message ?? 'Не удалось изменить число копий');
      request.current = null;
      if (data.remaining === 0) toast('Последняя копия отозвана', 'success');
      onSaved(data.remaining, data.earned_at);
    } catch (error) {
      toast(error instanceof Error ? error.message : 'Не удалось изменить число копий', 'error');
    } finally {
      sending.current = false;
      setBusy(null);
    }
  }

  return (
    <div role="group" aria-label={`Копии награды · ${recipientName}`} className="inline-flex">
      {(['revoke', 'add'] as const).map((action) => {
        const add = action === 'add';
        const label = `${add ? 'Выдать одну копию' : 'Отозвать одну копию'} · ${recipientName}`;
        const Icon = add ? Plus : Minus;
        return (
          <button key={action} type="button" aria-label={label} title={label} disabled={busy !== null}
            onClick={(event) => { if (event.detail <= 1) void change(action); }}
            className="group inline-grid h-11 w-11 shrink-0 place-items-center rounded-lg focus-visible:outline-violet-300 disabled:opacity-50">
            <span className={`grid h-7 w-7 place-items-center rounded-lg border border-white/15 bg-white/5 text-slate-300 ${add ? 'group-hover:border-violet-400/40 group-hover:text-violet-300' : 'group-hover:border-rose-400/40 group-hover:text-rose-300'}`}>
              {busy === action ? <Loader2 className="h-4 w-4 animate-spin" aria-hidden /> : <Icon className="h-4 w-4" aria-hidden />}
            </span>
          </button>
        );
      })}
    </div>
  );
}
