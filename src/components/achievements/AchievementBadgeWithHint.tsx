import { achievementDate } from '../../lib/achievementUtils';
import type { AchievementDetail } from './AchievementDetailDialog';
import AchievementImage from './AchievementImage';

export default function AchievementBadgeWithHint({ item, showHints, sizeClass, onOpen }: {
  item: AchievementDetail;
  showHints: boolean;
  sizeClass: string;
  onOpen: () => void;
}) {
  const date = achievementDate(item.earnedAt);
  return (
    <div className="relative group/badge flex-shrink-0">
      <button
        type="button"
        className="block rounded-full focus:outline-none focus-visible:ring-2 focus-visible:ring-violet-500/50"
        onClick={onOpen}
        aria-haspopup="dialog"
        aria-label={item.level ? `${item.title}, уровень ${item.level}, копий: ${item.quantity}` : item.title}
        title={showHints ? undefined : item.title}
      >
        <AchievementImage
          code={item.code}
          imageSrc={item.imageSrc}
          earned={item.earned}
          className={`block ${sizeClass}`}
        />
      </button>

      {showHints && <div
        role="tooltip"
        className="pointer-events-none absolute bottom-[calc(100%+0.5rem)] left-0 sm:left-1/2 z-30 w-48 sm:w-56 sm:-translate-x-1/2 opacity-0 invisible translate-y-1 group-hover/badge:opacity-100 group-hover/badge:visible group-hover/badge:translate-y-0 group-focus-within/badge:opacity-100 group-focus-within/badge:visible group-focus-within/badge:translate-y-0 transition-all duration-200"
      >
        <div className="rounded-xl border border-white/10 bg-slate-900/95 px-3 py-2.5 shadow-xl shadow-black/40 backdrop-blur-sm text-left">
          <div className="text-xs font-semibold text-white">{item.title}</div>
          {item.description && <p className="mt-1 text-[11px] leading-relaxed text-slate-400">{item.description}</p>}
          {item.earned && date ? (
            <p className="mt-1.5 text-[10px] text-emerald-400/90">Получено {date}</p>
          ) : !item.earned && (
            <p className="mt-1.5 text-[10px] text-slate-500">Ещё не получено</p>
          )}
        </div>
        <div className="ml-5 sm:mx-auto h-2 w-2 rotate-45 border-b border-r border-white/10 bg-slate-900/95 -mt-1" />
      </div>}
    </div>
  );
}
