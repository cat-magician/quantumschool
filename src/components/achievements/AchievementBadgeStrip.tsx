import { useState } from 'react';
import type { Achievement, AchievementDefinition } from '../../lib/types';
import {
  achievementImageSrc,
  achievementStacks,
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
        const stacks = row ? achievementStacks(base, row.copies) : [undefined];
        return stacks.map((stack) => {
          const item: AchievementDetail = {
            code: base.code, earned: isEarned, earnedAt: dates?.get(base.code),
            title: stack?.title ?? base.title,
            description: stack ? stack.description : isEarned ? base.description : base.hint || base.description,
            imageSrc: stack ? stack.imageSrc : achievementImageSrc(base.image_url),
            level: stack?.level, quantity: stack?.quantity,
          };
          return <AchievementBadgeWithHint key={`${base.code}-${stack?.level ?? 1}`}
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
