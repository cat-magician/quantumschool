import { useState } from 'react';
import type { Achievement, AchievementDefinition } from '../../lib/types';
import {
  achievementImageSrc,
  achievementCopies,
  earnedAchievementDates,
  formatAchievementsProgress,
} from '../../lib/achievementUtils';
import { useAchievementCatalog } from '../../hooks/useAchievementCatalog';
import AchievementBadgeWithHint from './AchievementBadgeWithHint';
import AchievementDetailDialog, { type AchievementDetail } from './AchievementDetailDialog';

type BadgeSize = 'sm' | 'md' | 'lg';

const BADGE_SIZE_CLASS: Record<BadgeSize, string> = {
  sm: 'w-11 h-11',
  md: 'w-14 h-14',
  lg: 'w-[4.5rem] h-[4.5rem]',
};

type Props = {
  /** Не передан — берётся общий каталог из кеша сессии. */
  catalog?: AchievementDefinition[];
  earnedCodes: string[];
  achievements?: Achievement[];
  userId?: string;
  size?: BadgeSize;
  showCounter?: boolean;
  showLocked?: boolean;
  showHints?: boolean;
  wrap?: boolean;
  className?: string;
};

export default function AchievementBadgeStrip({
  catalog,
  earnedCodes,
  achievements = [],
  userId,
  size = 'sm',
  showCounter = false,
  showLocked = true,
  showHints = false,
  wrap = false,
  className = '',
}: Props) {
  const [selected, setSelected] = useState<AchievementDetail | null>(null);
  const sharedCatalog = useAchievementCatalog();
  const definitions = catalog ?? sharedCatalog ?? [];
  const earned = new Set(earnedCodes);
  const shown = showLocked ? definitions : definitions.filter((d) => earned.has(d.code));

  if (shown.length === 0 && !showCounter) return null;

  const dates = userId ? earnedAchievementDates(achievements, userId) : null;

  return (
    <div className={`${wrap ? 'flex flex-wrap' : 'inline-flex'} items-center gap-2 ${className}`}>
      {shown.map((base) => {
        const isEarned = earned.has(base.code);
        const row = isEarned && base.repeatable
          ? achievements.find((a) => a.user_id === userId && a.code === base.code) : undefined;
        const copies = row ? Array.from(achievementCopies(base, row.copies)) : [undefined];
        return copies.map((copy) => {
          const item: AchievementDetail = {
            code: base.code, earned: isEarned, earnedAt: dates?.get(base.code),
            title: copy?.title ?? base.title,
            description: copy ? copy.description : isEarned ? base.description : base.hint || base.description,
            imageSrc: copy ? copy.imageSrc : achievementImageSrc(base.image_url),
            level: copy?.level,
          };
          return <AchievementBadgeWithHint key={`${base.code}-${copy?.level ?? 1}-${copy?.copyIndex ?? 0}`}
            item={item} sizeClass={BADGE_SIZE_CLASS[size]} showHints={showHints} onOpen={() => setSelected(item)} />;
        });
      })}
      {selected && <AchievementDetailDialog item={selected} onClose={() => setSelected(null)} />}
      {showCounter && (
        <span className="text-[11px] text-slate-500 tabular-nums ml-0.5">
          {formatAchievementsProgress(earned.size, definitions.length)}
        </span>
      )}
    </div>
  );
}
