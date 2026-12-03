import { useEffect, useId, useRef } from 'react';
import { X } from 'lucide-react';
import type { UserAchievement } from '../../hooks/useUserAchievements';
import { useTouchScrollLock } from '../../hooks/useTouchScrollLock';
import { achievementDate } from '../../lib/achievementUtils';
import AchievementImage from './AchievementImage';

export type AchievementDetail = Omit<UserAchievement, 'id' | 'earnedAt'> & {
  earnedAt?: string | null;
  earned?: boolean;
};

export default function AchievementDetailDialog({ item, onClose }: { item: AchievementDetail; onClose: () => void }) {
  const ref = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  const date = achievementDate(item.earnedAt);
  useTouchScrollLock(true);

  useEffect(() => {
    const dialog = ref.current;
    dialog?.showModal();
    return () => dialog?.close();
  }, []);

  return (
    <dialog ref={ref} aria-labelledby={titleId}
      onClose={() => { if (!ref.current?.open) onClose(); }}
      onClick={(event) => { if (event.target === event.currentTarget) ref.current?.close(); }}
      className="m-auto max-h-[90dvh] w-[calc(100%-2rem)] max-w-md overflow-y-auto rounded-3xl border border-white/15 bg-slate-900 p-0 text-white shadow-2xl backdrop:bg-slate-950/80">
      <div className="relative space-y-3 px-5 pb-7 pt-8 text-center sm:px-8">
        <button type="button" aria-label="Закрыть" onClick={() => ref.current?.close()}
          className="absolute right-2 top-2 grid h-11 w-11 place-items-center rounded-full text-slate-300 hover:bg-white/10 focus-visible:ring-2 focus-visible:ring-violet-300">
          <X className="h-5 w-5" aria-hidden />
        </button>
        <AchievementImage code={item.code} imageSrc={item.imageSrc} earned={item.earned} className="mx-auto h-40 w-40 sm:h-52 sm:w-52" />
        <h2 id={titleId} className="break-words text-xl font-bold">{item.title}</h2>
        {item.level && <p className="text-sm text-violet-200">Получено достижение {item.level}-го уровня</p>}
        {item.description && <p className="whitespace-pre-wrap break-words leading-relaxed text-slate-200">{item.description}</p>}
        {item.earned === false ? <p className="text-sm text-slate-400">Ещё не получено</p> :
          date && <time dateTime={item.earnedAt ?? undefined} className="block text-sm text-slate-400">Получено {date}</time>}
      </div>
    </dialog>
  );
}
