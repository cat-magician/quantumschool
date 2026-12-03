import { useEffect, useId, useMemo, useRef, type CSSProperties, type ReactNode } from 'react';
import { Medal, X } from 'lucide-react';
import { useTouchScrollLock } from '../../hooks/useTouchScrollLock';
import { metricLabels, metricValue, summarizeGroup, type JournalEntry, type Metric, type SortKey } from '../../lib/gradebookView';
import type { GradebookGroup, GradebookPage, GradebookRow } from '../../lib/homeworkGradebook';
import { formatDueDate, isOverdue } from '../../lib/homeworkUtils';
import { formatLastSeen } from '../../lib/profileUtils';
import type { HomeworkPageProgress } from '../../lib/progressUtils';
import { SCHOOL_TIME_ZONE } from '../../lib/schoolTime';

const numbers = new Intl.NumberFormat('ru-RU', { maximumFractionDigits: 2 });
const deadline = new Intl.DateTimeFormat('ru-RU', {
  timeZone: SCHOOL_TIME_ZONE, day: 'numeric', month: 'short',
});

function score(value: number | null) {
  return value == null ? <span title="Нет оценки">—</span> : numbers.format(value);
}

function HomeworkResult({ entry }: { entry: HomeworkPageProgress | undefined }) {
  if (!entry) return <span className="gradebook-muted">Не задано</span>;
  if (entry.status === 'graded') {
    if (entry.score === null) return <span className="gradebook-mark checked">Проверено</span>;
    return <span className="gradebook-score">{numbers.format(entry.score)}<span>/{numbers.format(entry.maxScore)}</span></span>;
  }
  if (entry.status === 'submitted') return <span className="gradebook-mark pending">На проверке</span>;
  if (isOverdue(entry.dueAt)) return <span className="gradebook-mark late" title={entry.status === 'draft' ? 'Черновик, срок сдачи прошёл' : undefined}>Просрочено</span>;
  return <span className="gradebook-muted">{entry.status === 'draft' ? 'Черновик' : 'Не сдано'}</span>;
}

type Sorting = { sortKey: SortKey; descending: boolean; onSort: (key: SortKey) => void };

function AwardsLabel() {
  return <><Medal size={18} aria-hidden="true" className="inline-block align-middle text-amber-300" />
    <span className="sr-only">{metricLabels.awardCopies}</span></>;
}

function SortHeader({ column, sorting }: { column: SortKey; sorting: Sorting }) {
  const active = column === sorting.sortKey;
  const label = column === 'name' ? 'Ученик' : metricLabels[column];
  return <th scope="col" className="gradebook-sort-head" aria-sort={active ? (sorting.descending ? 'descending' : 'ascending') : undefined}>
    <button type="button" onClick={() => sorting.onSort(column)} aria-description="Сортировка строк" title={`Сортировать по столбцу «${label}»`}>
      <span>{column === 'awardCopies' ? <AwardsLabel /> : label}</span>
      {column === 'average' && <small className="gradebook-subhead">из 10</small>}
    </button>
  </th>;
}

function StudentName({ student, onOpen, place, children }: {
  student: GradebookRow; onOpen: (id: string) => void; place?: number | null; children: ReactNode;
}) {
  return <button type="button" className="gradebook-student" aria-haspopup="dialog"
    title="Открыть статистику и награды ученика" onClick={() => onOpen(student.id)}>
    <span className="gradebook-student-name">
      {place != null && <span className="gradebook-place" aria-label={`Место ${place}`}>{place}.</span>}
      {student.name}
    </span>
    {children}
  </button>;
}

export function HomeworkRegister({ title, entries, pages, showGroup, sorting, onOpen }: {
  title: string; entries: JournalEntry[]; pages: GradebookPage[]; showGroup: boolean; sorting: Sorting; onOpen: (id: string) => void;
}) {
  return <table className="gradebook-table gradebook-register" style={{ '--assignments': pages.length } as CSSProperties}>
    <caption className="sr-only">{title}. Домашние задания учеников</caption>
    <colgroup>
      <col className="gradebook-name-col" />
      <col className="gradebook-average-col" />
      <col className="gradebook-awards-col" />
      {pages.length > 0 && <col span={pages.length} />}
      <col className="gradebook-total-col" />
    </colgroup>
    <thead><tr>
      <SortHeader column="name" sorting={sorting} />
      <SortHeader column="average" sorting={sorting} />
      <SortHeader column="awardCopies" sorting={sorting} />
      {pages.map((page) => <th scope="col" className="gradebook-work" key={page.id}>
        {page.title || 'Без названия'}
        {page.due_at && <small className="gradebook-subhead">до <time dateTime={page.due_at} title={formatDueDate(page.due_at, 'school')}>{deadline.format(new Date(page.due_at))}</time></small>}
      </th>)}
      <SortHeader column="missing" sorting={sorting} />
    </tr></thead>
    <tbody>{entries.map(({ student }) => <tr key={student.id}>
      <th scope="row">
        <StudentName student={student} onOpen={onOpen}>
          {showGroup && <span className="gradebook-subhead">{student.groupName}</span>}
          <span className="gradebook-subhead">Сдано {student.handedIn}/{student.workByPage.size}</span>
        </StudentName>
      </th>
      <td className="gradebook-total">{score(student.average)}</td>
      <td className="gradebook-total">{student.awardCopies}</td>
      {pages.map((page) => <td key={page.id} className="gradebook-work"><HomeworkResult entry={student.workByPage.get(page.id)} /></td>)}
      <td className="gradebook-total">{student.missing}</td>
    </tr>)}</tbody>
  </table>;
}

const workMetrics: Metric[] = ['average', 'handedIn', 'gradedCount', 'progress'];
const awardMetrics: Metric[] = ['awardCount', 'awardCopies'];
const selectionMetrics: Metric[] = ['selection', 'stage1', 'stage2'];

export function StudentRanking({ title, entries, ranking, award, onOpen }: {
  title: string; entries: JournalEntry[]; ranking: Metric; award: string; onOpen: (id: string) => void;
}) {
  const awards = ranking === 'singleAward' || awardMetrics.includes(ranking);
  const related = awards ? awardMetrics : selectionMetrics.includes(ranking) ? selectionMetrics : workMetrics;
  const metrics = [ranking, ...related.filter((key) => key !== ranking)];
  return <table className={`gradebook-table gradebook-ranking${awards ? ' with-awards' : ''}`}>
    <caption className="sr-only">{title}</caption>
    <thead><tr><th scope="col">Ученик</th>
      {metrics.map((key) => <th scope="col" key={key} aria-sort={key === ranking ? 'descending' : undefined}>
        {metricLabels[key]}{key === 'average' && <small className="gradebook-subhead">из 10</small>}
      </th>)}
      {awards && <th scope="col">Полученные награды</th>}
    </tr></thead>
    <tbody>{entries.map(({ student, place }) => <tr key={student.id}>
      <th scope="row">
        <StudentName student={student} place={place} onOpen={onOpen}>
          <span className="gradebook-subhead">{[student.groupName, student.grade !== 'Класс не указан' && student.grade].filter(Boolean).join(' · ')}</span>
        </StudentName>
      </th>
      {metrics.map((key) => <td key={key} className={key === ranking ? 'gradebook-leading' : undefined}>
        {score(metricValue(student, key, award))}{key === 'progress' && '%'}
      </td>)}
      {awards && <td className="gradebook-award-summary">
        <span>{student.awards.slice(0, 2).map((item) => item.copies > 1 ? `${item.title} ×${item.copies}` : item.title).join(', ') || 'Пока нет'}</span>
        {student.awards.length > 2 && <small className="gradebook-subhead">Ещё {student.awards.length - 2}</small>}
      </td>}
    </tr>)}</tbody>
  </table>;
}

export function GroupOverview({ groups, onOpen }: { groups: GradebookGroup[]; onOpen: (id: string) => void }) {
  const summary = useMemo(() => groups.map((group) => ({ group, ...summarizeGroup(group) })), [groups]);
  return <table className="gradebook-table gradebook-overview">
    <caption className="sr-only">Сводка по группам</caption>
    <thead><tr>
      <th scope="col">Группа</th><th scope="col">Учеников</th><th scope="col">Сдано</th><th scope="col">Не сдано</th>
      <th scope="col">На проверке</th><th scope="col">Ср. балл<small className="gradebook-subhead">из 10</small></th>
      <th scope="col" title={metricLabels.awardCopies}><AwardsLabel /></th>
    </tr></thead>
    <tbody>{summary.map(({ group, handedIn, missing, awaitingReview, average, awardCopies }) => <tr key={group.id}>
      <th scope="row"><button type="button" className="gradebook-student" onClick={() => onOpen(group.id)}><span className="gradebook-student-name">{group.name}</span></button></th>
      <td>{group.rows.length}</td><td>{handedIn}</td><td>{missing}</td><td>{awaitingReview}</td>
      <td>{score(average)}</td><td>{awardCopies}</td>
    </tr>)}</tbody>
  </table>;
}

export function StudentStatisticsDialog({ student, onClose }: { student: GradebookRow; onClose: () => void }) {
  const ref = useRef<HTMLDialogElement>(null);
  const titleId = useId();
  useTouchScrollLock(true);
  useEffect(() => {
    const dialog = ref.current;
    dialog?.showModal();
    return () => dialog?.close();
  }, []);
  const metrics = [
    ['Сдано', `${student.handedIn} из ${student.workByPage.size}`], ['Не сдано', student.missing],
    ['На проверке', student.awaitingReview], ['Проверено', student.gradedCount],
    ['Просрочено', student.overdue], ['Черновики', student.draftCount],
    ['Средний балл из 10', score(student.average)], ['Прогресс ДЗ', `${student.progress}%`],
  ] as const;
  return <dialog ref={ref} aria-labelledby={titleId} className="gradebook-dialog"
    onClose={() => { if (!ref.current?.open) onClose(); }}
    onClick={(event) => { if (event.target === event.currentTarget) ref.current?.close(); }}>
    <div className="space-y-5 p-5 sm:p-6">
      <header className="flex items-start justify-between gap-3">
        <div><h2 id={titleId} className="break-words text-xl font-bold text-white">{student.name}</h2>
          <p className="mt-1 text-sm text-slate-400">{student.groupName} · {student.grade}</p>
        </div>
        <button type="button" aria-label="Закрыть" onClick={() => ref.current?.close()} className="grid h-11 w-11 shrink-0 place-items-center rounded-lg text-slate-300 hover:bg-slate-800 focus-visible:outline-blue-400"><X aria-hidden="true" size={20} /></button>
      </header>
      <dl className="grid grid-cols-2 gap-x-4 gap-y-3 border-y border-slate-700 py-4 sm:grid-cols-4">
        {metrics.map(([label, value]) => <div key={label}><dt className="text-sm text-slate-400">{label}</dt><dd className="mt-0.5 font-semibold tabular-nums text-slate-100">{value}</dd></div>)}
      </dl>
      <section><h3 className="font-semibold text-white">Полученные награды</h3>
        {student.awards.length ? <>
          <p className="mt-1 text-sm text-slate-400">Видов {student.awardCount} · Выдано {student.awardCopies}</p>
          <ul className="mt-2 space-y-1 text-sm">{student.awards.map((item) => <li key={item.code}>
            {item.title}{item.copies > 1 && <span className="text-violet-300"> ×{item.copies}</span>}
            {item.levels.length > 0 && <span className="gradebook-subhead">{item.levels.join(', ')}</span>}
          </li>)}</ul>
        </> : <p className="mt-1 text-sm text-slate-400">Пока нет наград</p>}
      </section>
      <section><h3 className="font-semibold text-white">Баллы отбора</h3>
        <p className="mt-1 flex flex-wrap gap-x-4 gap-y-1 text-sm text-slate-300">
          <span>Этап 1 · {student.stage1 ?? '—'}</span><span>Этап 2 · {student.stage2 ?? '—'}</span>
          <span>Всего · {student.selection ?? '—'}</span>
        </p>
      </section>
      <p className="text-sm text-slate-400">Последний визит · {formatLastSeen(student.lastSeen)}</p>
    </div>
  </dialog>;
}
