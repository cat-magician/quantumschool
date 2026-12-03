import type { GradebookGroup, GradebookPage, GradebookRow } from './homeworkGradebook';
import { computeWeightedHomeworkAvg } from './homeworkUtils';

export const metricLabels = {
  handedIn: 'Сдано', missing: 'Не сдано', average: 'Ср. балл', awaitingReview: 'На проверке',
  gradedCount: 'Проверено', progress: 'Прогресс ДЗ', awardCount: 'Виды наград',
  awardCopies: 'Выдано наград', singleAward: 'Выдачи награды', selection: 'Баллы отбора',
  stage1: 'Этап 1', stage2: 'Этап 2',
} as const;
export type Metric = keyof typeof metricLabels;
export type SortKey = 'name' | Metric;
export const rankings = [
  { key: 'average', label: 'По средней оценке' },
  { key: 'handedIn', label: 'По сданным домашкам' },
  { key: 'gradedCount', label: 'По проверенным домашкам' },
  { key: 'progress', label: 'По прогрессу ДЗ' },
  { key: 'awardCount', label: 'По числу видов наград' },
  { key: 'awardCopies', label: 'По числу выданных наград' },
  { key: 'selection', label: 'По баллам отбора' },
  { key: 'stage1', label: 'По баллам первого этапа' },
  { key: 'stage2', label: 'По баллам второго этапа' },
] as const;
export type Ranking = (typeof rankings)[number]['key'];
export type JournalEntry = { student: GradebookRow; place: number | null };
const byName = new Intl.Collator('ru', { numeric: true, sensitivity: 'base' });

export function defaultJournalGroup(groups: GradebookGroup[]) {
  const teachingGroups = groups.filter((group) => group.groupType === 'teacher');
  return teachingGroups.find((group) => group.rows.length > 0)
    ?? (groups.some((group) => group.rows.length > 0) ? undefined : teachingGroups[0]);
}

export function metricValue(row: GradebookRow, metric: Metric, award: string): number | null {
  if (metric === 'singleAward') return row.awards.find((item) => item.code === award)?.copies ?? 0;
  return row[metric];
}

// Ученики без учебной группы могут храниться в служебной группе или напрямую в списке зачисленных.
export function groupsForJournal(groups: GradebookGroup[]): GradebookGroup[] {
  const unassigned = groups.filter((group) => group.groupType !== 'teacher' && group.rows.length > 0);
  if (!unassigned.length) return groups;
  const name = 'Без учебной группы';
  const pages = new Map(unassigned.flatMap((group) => group.pages.map((page) => [page.id, page] as const)));
  return [...groups.filter((group) => group.groupType === 'teacher'), {
    id: 'none', groupType: null, name, pages: [...pages.values()],
    rows: unassigned.flatMap((group) => group.rows.map((row) => ({ ...row, groupName: name }))),
  }];
}

export function summarizeGroup(group: GradebookGroup) {
  const scores = group.rows.flatMap((row) => [...row.workByPage.values()].flatMap((work) =>
    work.status === 'graded' && work.score !== null ? [{ score: work.score, maxScore: work.maxScore }] : [],
  ));
  return {
    handedIn: group.rows.reduce((n, row) => n + row.handedIn, 0),
    missing: group.rows.reduce((n, row) => n + row.missing, 0),
    awaitingReview: group.rows.reduce((n, row) => n + row.awaitingReview, 0),
    awardCopies: group.rows.reduce((n, row) => n + row.awardCopies, 0),
    average: computeWeightedHomeworkAvg(scores),
  };
}

export function studentJournal(
  groups: GradebookGroup[], groupId: string, grade: string,
  sortKey: SortKey, descending: boolean, ranking: Metric | null, award: string,
): { entries: JournalEntry[]; pages: GradebookPage[] } {
  const students: GradebookRow[] = [];
  const pages = new Map<string, GradebookPage>();
  for (const group of groups) {
    if (groupId && group.id !== groupId) continue;
    const members = group.rows.filter((row) => !grade || row.grade === grade);
    students.push(...members);
    if (!ranking && (members.length || (groupId && !grade))) {
      for (const page of group.pages) {
        if (!grade || members.some((row) => row.workByPage.has(page.id))) pages.set(page.id, page);
      }
    }
  }
  const dateOrder = (page: GradebookPage) => page.due_at ? Date.parse(page.due_at) : Infinity;
  const orderedPages = [...pages.values()].sort((a, b) => dateOrder(a) - dateOrder(b) || byName.compare(a.title, b.title) || a.id.localeCompare(b.id));
  const key = ranking ?? sortKey;
  const numeric = (student: GradebookRow) => key === 'name' ? null : metricValue(student, key, award);
  const gradedMetric = ranking === 'average' || ranking === 'selection' || ranking === 'stage1' || ranking === 'stage2';
  const values = students.map((student) => ({ student, value: numeric(student) })).filter(({ value }) =>
    !ranking || (value !== null && (gradedMetric || value > 0)),
  );
  values.sort((a, b) => {
    const nameOrder = byName.compare(a.student.name, b.student.name) || a.student.id.localeCompare(b.student.id);
    if (key === 'name') return descending ? -nameOrder : nameOrder;
    if (a.value === b.value) return nameOrder;
    if (a.value === null) return 1;
    if (b.value === null) return -1;
    return ranking || descending ? b.value - a.value : a.value - b.value;
  });
  let place = 0;
  const entries = values.map(({ student, value }, i) => {
    if (!i || value !== values[i - 1].value) place = i + 1;
    return { student, place: ranking ? place : null };
  });
  return { entries, pages: orderedPages };
}
