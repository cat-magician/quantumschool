import type { Achievement, AchievementDefinition } from './types';
import { publicAsset } from './appPaths';

/** Рисунки первых трёх достижений — показываются, пока у них нет своей картинки. */
export type AchievementIconKey = 'send' | 'check' | 'star';

export const LEGACY_ACHIEVEMENT_ART: Record<string, AchievementIconKey> = {
  homework_first_submit: 'send',
  homework_first_graded: 'check',
  homework_excellent: 'star',
};

/** Снятые награды скрываем и до применения обновлённой SQL-схемы. */
export function isLegacyAchievementCode(code: string): boolean {
  return Object.prototype.hasOwnProperty.call(LEGACY_ACHIEVEMENT_ART, code);
}

/** Выданные до каталога достижения хранят только название. */
const LEGACY_TITLE_CODES: Record<string, string> = {
  'Первое ДЗ': 'homework_first_submit',
  'ДЗ проверено': 'homework_first_graded',
  'Отличная работа': 'homework_excellent',
};

/** Пока в базе нет каталога (schema.sql не прогнан), «Прогресс» показывает эти три. */
export const FALLBACK_ACHIEVEMENT_CATALOG: AchievementDefinition[] = [
  {
    code: 'homework_first_submit',
    title: 'Первое ДЗ',
    description: 'Вы отправили работу на проверку',
    hint: 'Отправьте любое домашнее задание на проверку — кнопка «Отправить на проверку» на странице задания.',
    image_url: '',
    sort_order: 10,
  },
  {
    code: 'homework_first_graded',
    title: 'ДЗ проверено',
    description: 'Преподаватель проверил вашу работу и поставил оценку',
    hint: 'Получите первую оценку от преподавателя за домашнее задание.',
    image_url: '',
    sort_order: 20,
  },
  {
    code: 'homework_excellent',
    title: 'Отличная работа',
    description: 'Оценка за домашнее задание — не меньше 80% от максимума',
    hint: 'Получите за домашнее задание не меньше 80% от максимального балла.',
    image_url: '',
    sort_order: 30,
  },
];

export function achievementCode(a: Pick<Achievement, 'code' | 'title'>): string | null {
  return a.code?.trim() || LEGACY_TITLE_CODES[a.title?.trim() ?? ''] || null;
}

/** Код достижения → когда ученик его получил. */
export function earnedAchievementDates(achievements: Achievement[], userId: string): Map<string, string> {
  const dates = new Map<string, string>();
  for (const a of achievements) {
    if (a.user_id !== userId) continue;
    const code = achievementCode(a);
    if (code && !dates.has(code)) dates.set(code, a.earned_at);
  }
  return dates;
}

/** Полученные достижения из каталога, в порядке каталога. */
export function collectEarnedCodes(
  achievements: Achievement[],
  userId: string,
  catalog: AchievementDefinition[],
): string[] {
  const dates = earnedAchievementDates(achievements, userId);
  return catalog.filter((d) => dates.has(d.code)).map((d) => d.code);
}

export function formatAchievementsProgress(count: number, total: number) {
  return `${count}/${total}`;
}

/** Путь от корня сайта превращается в адрес с учётом base path сборки. */
export function achievementImageSrc(imageUrl: string | null | undefined): string | null {
  const url = imageUrl?.trim();
  if (!url) return null;
  if (/^(https?:|data:|blob:)/i.test(url)) return url;
  return publicAsset(url);
}

const dateFormat = new Intl.DateTimeFormat('ru-RU', { day: 'numeric', month: 'long', year: 'numeric' });

export function achievementDate(iso?: string | null) {
  if (!iso) return null;
  const date = new Date(iso);
  return Number.isNaN(date.getTime()) ? null : dateFormat.format(date);
}

/** Остатки после обмена копий каждого уровня на следующий. */
export function achievementStacks(definition: AchievementDefinition, total = 1) {
  const levels = definition.repeatable ? definition.levels ?? [] : [];
  const stacks: { level: number; title: string; description: string; imageSrc: string | null; quantity: number }[] = [];
  let remaining = total;
  let title = definition.title;
  let description = definition.description;
  let imageSrc = achievementImageSrc(definition.image_url);
  for (let index = 0; remaining > 0; index++) {
    const next = levels[index];
    const quantity = next ? remaining % next.threshold : remaining;
    if (quantity > 0) stacks.push({ level: index + 1, title, description, imageSrc, quantity });
    if (!next) break;
    remaining = Math.floor(remaining / next.threshold);
    title = next.title;
    description = next.description ?? '';
    imageSrc = achievementImageSrc(next.image_url);
  }
  return stacks.reverse();
}

/** Каждая оставшаяся после объединений копия занимает отдельное место в коллекции. */
export function* achievementCopies(definition: AchievementDefinition, total = 1) {
  for (const { quantity, ...level } of achievementStacks(definition, total)) {
    for (let index = 0; index < quantity; index++) {
      yield { ...level, copyIndex: index };
    }
  }
}

/** Что показать в окне «Вы получили новое достижение!». */
export type AchievementUnlock = {
  level?: number;
  quantity?: number;
  merge?: { threshold: number; sourceImage: string | null };
  /** Строка в achievements — по ней окно отмечается просмотренным. */
  id: string;
  code: string | null;
  title: string;
  description: string;
  imageSrc: string | null;
};

/** null — достижения нет в каталоге (выключено): окно по нему не показываем. */
export function toAchievementUnlock(
  row: Achievement,
  catalog: AchievementDefinition[],
): AchievementUnlock | null {
  const code = achievementCode(row);
  const definition = code ? catalog.find((d) => d.code === code) : undefined;
  if (!definition) return null;
  return {
    id: row.id,
    code,
    title: definition.title,
    description: definition.description,
    imageSrc: achievementImageSrc(definition.image_url),
  };
}
