import { useEffect, useRef, useState } from 'react';
import { ArrowRight, ChevronLeft, ChevronRight, Loader2, Medal, RefreshCw } from 'lucide-react';
import { Link } from 'react-router-dom';
import { useUserAchievements, type UserAchievement } from '../../hooks/useUserAchievements';
import AchievementImage from './AchievementImage';

import AchievementDetailDialog from './AchievementDetailDialog';

/** На главной — последние награды, в профиле — полная личная коллекция. */
export default function UserAchievementsPanel({
  userId,
  compact = false,
}: {
  userId: string | undefined;
  compact?: boolean;
}) {
  const { items, loading, error, refresh } = useUserAchievements(userId);
  return <UserAchievementsContent items={items} loading={loading} error={error} refresh={refresh} compact={compact} />;
}

/** Общий вид коллекции: также используется в стенде без входа и базы. */
export function UserAchievementsContent({
  items,
  loading = false,
  error = false,
  refresh,
  compact = false,
}: {
  items: UserAchievement[];
  loading?: boolean;
  error?: boolean;
  refresh?: () => void;
  compact?: boolean;
}) {
  const [selected, setSelected] = useState<UserAchievement | null>(null);
  const visible = compact ? items.slice(0, 3) : items;

  const track = useRef<HTMLUListElement>(null);
  const [edges, setEdges] = useState({ previous: false, next: false });
  useEffect(() => {
    const list = track.current;
    if (!list) return;
    const measure = () => setEdges({
      previous: list.scrollLeft > 1,
      next: list.scrollLeft + list.clientWidth < list.scrollWidth - 1,
    });
    const observer = new ResizeObserver(measure);
    observer.observe(list);
    list.addEventListener('scroll', measure, { passive: true });
    measure();
    return () => { observer.disconnect(); list.removeEventListener('scroll', measure); };
  }, [visible.length]);
  const slide = (direction: number) => {
    const list = track.current;
    const card = list?.firstElementChild;
    if (!list || !card) return;
    const step = card.getBoundingClientRect().width + parseFloat(getComputedStyle(list).columnGap);
    list.scrollBy({ left: direction * step, behavior: matchMedia('(prefers-reduced-motion: reduce)').matches ? 'instant' : 'smooth' });
  };

  return (
    <section id={compact ? undefined : 'achievements'} className="min-w-0 rounded-2xl border border-white/10 bg-slate-900/60 p-4 sm:p-5">
      <div className="mb-4 flex flex-wrap items-center justify-between gap-3">
        <h2 className="flex items-center gap-2 text-sm font-semibold text-white">
          <Medal className="h-4 w-4 text-violet-300" aria-hidden />
          Мои достижения
          {items.length > 0 && <span className="rounded-full bg-violet-500/15 px-2 py-0.5 text-xs tabular-nums text-violet-200">{items.length}</span>}
        </h2>
        {visible.length > 1 && (edges.previous || edges.next) && (
          <div className="ml-auto flex gap-1">
            <button type="button" aria-label="Предыдущая награда" disabled={!edges.previous} onClick={() => slide(-1)} className="grid h-11 w-11 place-items-center rounded-xl border border-white/10 text-violet-200 hover:bg-white/5 disabled:opacity-30"><ChevronLeft size={18} /></button>
            <button type="button" aria-label="Следующая награда" disabled={!edges.next} onClick={() => slide(1)} className="grid h-11 w-11 place-items-center rounded-xl border border-white/10 text-violet-200 hover:bg-white/5 disabled:opacity-30"><ChevronRight size={18} /></button>
          </div>
        )}
        {compact && (
          <Link to="/profile" className="inline-flex min-h-9 items-center gap-1 text-xs text-blue-300 transition-colors hover:text-blue-200">
            Все в профиле
            <ArrowRight className="h-3.5 w-3.5" aria-hidden />
          </Link>
        )}
      </div>

      {loading && items.length === 0 ? (
        <p role="status" className="flex items-center gap-2 py-3 text-sm text-slate-400">
          <Loader2 className="h-4 w-4 animate-spin" aria-hidden />
          Загружаем достижения…
        </p>
      ) : items.length === 0 && !error ? (
        <div className="rounded-xl border border-dashed border-white/10 px-4 py-5 text-center">
          <p className="text-sm text-slate-300">Пока нет достижений</p>
          <p className="mt-1 text-xs leading-relaxed text-slate-500">Здесь появятся ваши персональные награды.</p>
        </div>
      ) : visible.length > 0 ? (
        <ul ref={track} aria-label="Коллекция достижений" className="grid auto-cols-[min(13rem,85%)] grid-flow-col gap-3 overflow-x-auto overscroll-x-contain snap-x snap-mandatory py-1">
          {visible.map((item) => (
            <li key={item.id} className="min-w-0 snap-start">
              <button type="button" aria-haspopup="dialog" onClick={() => setSelected(item)}
                className="flex h-52 w-full flex-col items-center justify-center gap-2 rounded-2xl border border-white/10 bg-slate-950/40 p-3 text-center hover:border-violet-400/40 hover:bg-violet-500/5 focus-visible:outline-violet-300 focus-visible:-outline-offset-2">
                <AchievementImage code={item.code} imageSrc={item.imageSrc} className="h-24 w-24 shrink-0" />
                <span className="line-clamp-2 break-words font-semibold leading-snug text-white">{item.title}</span>
                {item.level && <span className="text-xs text-violet-300">Получено достижение {item.level}-го уровня</span>}
              </button>
            </li>
          ))}
        </ul>
      ) : null}

      {selected && <AchievementDetailDialog item={selected} onClose={() => setSelected(null)} />}
      {error && (
        <div role="status" className="mt-3 flex flex-wrap items-center gap-x-3 gap-y-1 text-xs text-slate-400">
          <p>{items.length > 0 ? 'Не удалось обновить достижения.' : 'Не удалось загрузить достижения.'}</p>
          {refresh && (
            <button type="button" onClick={refresh} className="inline-flex min-h-9 items-center gap-1.5 text-blue-300 transition-colors hover:text-blue-200">
              <RefreshCw className="h-3.5 w-3.5" aria-hidden />
              Повторить
            </button>
          )}
        </div>
      )}
    </section>
  );
}
