import { useEffect, useMemo, useState, type ReactNode } from 'react';
import { useSearchParams } from 'react-router-dom';
import { ChevronDown, Loader2, Search } from 'lucide-react';
import { pluralRu } from '../../lib/dateTimeInput';
import { loadHomeworkGradebook, type GradebookData, type GradebookPage, type GradebookRow } from '../../lib/homeworkGradebook';
import { metricLabels, metricValue, rankings, studentJournal, summarizeGroup, type JournalEntry, type Metric, type SortKey } from '../../lib/gradebookView';
import { formatDueDate, isOverdue } from '../../lib/homeworkUtils';
import { textMatches } from '../../lib/listFilters';
import { formatLastSeen } from '../../lib/profileUtils';
import { sortGradeLabels, type HomeworkPageProgress } from '../../lib/progressUtils';
import { SCHOOL_TIME_ZONE } from '../../lib/schoolTime';
import './StatisticsTab.css';

const REFRESH_MS = 60_000;
const scoreFormat = new Intl.NumberFormat('ru-RU', { maximumFractionDigits: 2 });
const deadlineFormat = new Intl.DateTimeFormat('ru-RU', {
  timeZone: SCHOOL_TIME_ZONE, day: 'numeric', month: 'short',
});
const fieldClass = 'h-11 w-full rounded-xl border border-slate-700 bg-slate-900 text-sm text-slate-100 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-400';
const actionClass = 'min-h-11 rounded-lg px-2 text-sm font-medium text-blue-300 hover:text-blue-200 focus-visible:outline focus-visible:outline-2 focus-visible:outline-blue-400';
const journalMetrics: Metric[] = ['handedIn', 'missing', 'average', 'awaitingReview', 'awardCount'];
const secondaryMetrics: Metric[] = ['progress', 'selection'];
const workRankingMetrics: Metric[] = ['average', 'handedIn', 'gradedCount', 'progress'];
const awardRankingMetrics: Metric[] = ['awardCount', 'awardCopies'];
const selectionMetrics: Metric[] = ['selection', 'stage1', 'stage2'];

function HomeworkResult({ entry }: { entry: HomeworkPageProgress }) {
  if (entry.status === 'graded') {
    if (entry.score === null) return <span className="text-slate-300">Проверено</span>;
    return (
      <span className="font-semibold text-slate-100">
        {scoreFormat.format(entry.score)}<span className="font-normal text-slate-400">/{scoreFormat.format(entry.maxScore)}</span>
      </span>
    );
  }
  if (entry.status === 'submitted') return <span className="text-amber-300">На проверке</span>;
  if (isOverdue(entry.dueAt)) {
    return (
      <span className="text-rose-300">
        Просрочено{entry.status === 'draft' && <small className="block text-xs text-slate-400">черновик</small>}
      </span>
    );
  }
  return <span className="text-slate-400">{entry.status === 'draft' ? 'Черновик' : 'Не сдано'}</span>;
}

function renderScore(value: number | null) {
  return value == null ? <><span aria-hidden="true">—</span><span className="sr-only">Нет данных</span></> : scoreFormat.format(value);
}

function MetricCell({ student, metric, award, full }: { student: GradebookRow; metric: Metric; award: string; full: boolean }) {
  const value = metricValue(student, metric, award);
  let detail = '';
  if (full && metric === 'handedIn') detail = `Проверено ${student.gradedCount}`;
  if (full && metric === 'missing') detail = [student.overdue && `Просрочено ${student.overdue}`, student.draftCount && `Черновиков ${student.draftCount}`].filter(Boolean).join(' · ');
  if (full && metric === 'awardCount' && student.awardCopies) detail = `Выдано ${student.awardCopies}`;
  if (full && metric === 'selection' && value !== null) detail = `Этап 1 · ${student.stage1 ?? '—'} / Этап 2 · ${student.stage2 ?? '—'}`;
  return (
    <td className={metric === 'average' ? 'font-semibold text-blue-200' : undefined}>
      {renderScore(value)}{metric === 'progress' && '%'}
      {detail && <span className="gradebook-subhead">{detail}</span>}
    </td>
  );
}

function Awards({ student }: { student: GradebookRow }) {
  if (!student.awards.length) return <span className="text-slate-400">Пока нет</span>;
  return <ul className="space-y-1 text-left">{student.awards.map((award) => (
    <li key={award.code}>
      {award.title}{award.copies > 1 && <span className="text-violet-300"> ×{award.copies}</span>}
      {award.levels.length > 0 && <span className="gradebook-subhead">{award.levels.join(', ')}</span>}
    </li>
  ))}</ul>;
}

function GradebookSelect({ label, value, onChange, children }: {
  label: string; value: string; onChange: (value: string) => void; children: ReactNode;
}) {
  return (
    <label className="gradebook-select min-w-0">
      <span className="mb-1 block text-xs text-slate-400">{label}</span>
      <span className="relative block">
        <select aria-label={label} value={value} onChange={(event) => onChange(event.target.value)} className={`${fieldClass} appearance-none truncate pl-3 pr-9`}>
          {children}
        </select>
        <ChevronDown aria-hidden="true" className="pointer-events-none absolute right-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
      </span>
    </label>
  );
}

function Overview({ groups, onOpen }: { groups: GradebookData['groups']; onOpen: (id: string) => void }) {
  const summary = useMemo(() => groups.map((group) => ({ group, ...summarizeGroup(group) })), [groups]);
  return (
    <table className="gradebook-table gradebook-overview">
      <caption className="sr-only">Сводка по группам</caption>
      <thead><tr>
        <th scope="col">Группа</th><th scope="col">Учеников</th><th scope="col">Сдано</th><th scope="col">Не сдано</th>
        <th scope="col">На проверке</th><th scope="col">Ср. балл<span className="gradebook-subhead">из 10</span></th><th scope="col">Выдано наград</th>
      </tr></thead>
      <tbody>{summary.map(({ group, handedIn, missing, awaitingReview, average, awardCopies }) => (
        <tr key={group.id}>
          <th scope="row"><button type="button" className="gradebook-group-link" onClick={() => onOpen(group.id)}>{group.name}</button></th>
          <td>{group.rows.length}</td><td>{handedIn}</td><td>{missing}</td><td>{awaitingReview}</td>
          <td className="font-semibold text-blue-200">{renderScore(average)}</td><td>{awardCopies}</td>
        </tr>
      ))}</tbody>
    </table>
  );
}

function StudentTable({ title, entries, pages, ranking, award, sortKey, descending, onSort }: {
  title: string; entries: JournalEntry[]; pages: GradebookPage[]; ranking: Metric | null; award: string;
  sortKey: SortKey; descending: boolean; onSort: (key: SortKey) => void;
}) {
  const isAwardRanking = ranking === 'singleAward' || (ranking !== null && awardRankingMetrics.includes(ranking));
  const related = isAwardRanking ? awardRankingMetrics : ranking && selectionMetrics.includes(ranking) ? selectionMetrics : workRankingMetrics;
  const metrics = ranking ? [ranking, ...related.filter((key) => key !== ranking)] : journalMetrics;
  const extra = ranking ? [] : secondaryMetrics;
  const showAwards = !ranking || isAwardRanking;
  const width = (key: Metric) => {
    if (key === 'missing' || key === 'handedIn') return 'var(--count-width)';
    if (key === 'average') return 'var(--average-width)';
    return 'var(--review-width)';
  };
  const widths = [...metrics, ...extra].map(width);
  const minWidth = `calc(var(--name-width) + ${widths.join(' + ')} + ${pages.length} * var(--work-width) + ${showAwards ? 'var(--award-width)' : '0px'} + ${ranking ? '0px' : '7rem'})`;
  const header = (key: SortKey) => {
    const label = key === 'name' ? 'Ученик' : metricLabels[key];
    const unit = key === 'average' && <span className="gradebook-subhead">из 10</span>;
    if (ranking) return <th scope="col" key={key} aria-sort={key === ranking ? 'descending' : undefined}>{label}{unit}</th>;
    return <th key={key} scope="col" className="gradebook-sort-head" aria-sort={sortKey === key ? (descending ? 'descending' : 'ascending') : undefined}>
      <button type="button" onClick={() => onSort(key)} title={`Сортировать по столбцу «${label}»`}>{label}{unit}</button>
    </th>;
  };
  return (
    <table className="gradebook-table" style={{ minWidth }}>
      <caption className="sr-only">{title}</caption>
      <colgroup>
        <col className="gradebook-name-col" />
        {metrics.map((key) => <col key={key} style={{ width: width(key) }} />)}
        {pages.map((page) => <col key={page.id} />)}
        {extra.map((key) => <col key={key} style={{ width: width(key) }} />)}
        {showAwards && <col style={{ width: 'var(--award-width)' }} />}
        {!ranking && <col style={{ width: '7rem' }} />}
      </colgroup>
      <thead><tr>
        {header('name')}{metrics.map(header)}
        {pages.map((page) => <th scope="col" className="gradebook-work" key={page.id}>
          {page.title || 'Без названия'}
          {page.due_at && <span className="gradebook-subhead">до <time dateTime={page.due_at} title={formatDueDate(page.due_at, 'school')}>{deadlineFormat.format(new Date(page.due_at))}</time></span>}
        </th>)}
        {extra.map(header)}
        {showAwards && <th scope="col" className="gradebook-work">Полученные награды</th>}
        {!ranking && <th scope="col">Последний визит</th>}
      </tr></thead>
      <tbody>{entries.map(({ student, place }) => (
        <tr key={student.id}>
          <th scope="row"><span className="block font-medium text-slate-100">
            {place !== null && <span className="mr-1.5 font-semibold text-blue-300" aria-label={`Место ${place}`}>{place}.</span>}{student.name}
          </span><span className="gradebook-subhead">{[student.groupName, student.grade !== 'Класс не указан' && student.grade].filter(Boolean).join(' · ')}</span></th>
          {metrics.map((key) => <MetricCell key={key} student={student} metric={key} award={award} full={!ranking} />)}
          {pages.map((page) => {
            const entry = student.workByPage.get(page.id);
            return <td key={page.id} className="gradebook-work">{entry ? <HomeworkResult entry={entry} /> : <span className="text-slate-400">Не задано</span>}</td>;
          })}
          {extra.map((key) => <MetricCell key={key} student={student} metric={key} award={award} full />)}
          {showAwards && <td className="gradebook-work"><Awards student={student} /></td>}
          {!ranking && <td className="text-slate-400">{formatLastSeen(student.lastSeen)}</td>}
        </tr>
      ))}</tbody>
    </table>
  );
}

export default function StatisticsTab({ userId, isSuperAdmin }: { userId: string; isSuperAdmin: boolean }) {
  const [data, setData] = useState<GradebookData | null>(null);
  const [failed, setFailed] = useState(false);
  const [attempt, setAttempt] = useState(0);
  const [query, setQuery] = useState('');
  const [params, setParams] = useSearchParams();

  useEffect(() => {
    const previous = document.title;
    document.title = 'Журнал успеваемости · Квантовый кружок';
    return () => { document.title = previous; };
  }, []);

  useEffect(() => {
    const controller = new AbortController();
    let pending = false;
    async function refresh() {
      if (pending) return;
      pending = true;
      try {
        const next = await loadHomeworkGradebook(userId, isSuperAdmin, controller.signal);
        if (!controller.signal.aborted) {
          setData(next);
          setFailed(false);
        }
      } catch {
        if (!controller.signal.aborted) setFailed(true);
      } finally {
        pending = false;
      }
    }
    const refreshVisible = () => { if (document.visibilityState === 'visible') void refresh(); };
    void refresh();
    const timer = window.setInterval(refreshVisible, REFRESH_MS);
    document.addEventListener('visibilitychange', refreshVisible);
    return () => {
      controller.abort();
      window.clearInterval(timer);
      document.removeEventListener('visibilitychange', refreshVisible);
    };
  }, [userId, isSuperAdmin, attempt]);

  const grades = useMemo(() => sortGradeLabels([...new Set(data?.groups.flatMap((group) => group.rows.map((row) => row.grade)))]), [data]);
  const group = data?.groups.find((item) => item.id === params.get('group'));
  const grade = grades.find((item) => item === params.get('grade')) ?? '';
  const rank = rankings.find((option) => option.key === params.get('rank'));
  const awardRanking = rank?.key === 'awardCount' || rank?.key === 'awardCopies';
  const award = awardRanking ? data?.catalog.find((item) => item.code === params.get('award')) : undefined;
  const ranking: Metric | null = award ? 'singleAward' : rank?.key ?? null;
  const overview = !group && !grade && !ranking;
  const sortParam = params.get('sort') ?? 'name';
  const rawSortKey = sortParam.replace(/^-/, '');
  const sortKey: SortKey = [...journalMetrics, ...secondaryMetrics].some((key) => key === rawSortKey) ? rawSortKey as Metric : 'name';
  const descending = sortParam === `-${sortKey}`;
  const journal = useMemo(() => data && !overview
    ? studentJournal(data.groups, group?.id ?? '', grade, sortKey, descending, ranking, award?.code ?? '')
    : { entries: [], pages: [] }, [data, overview, group, grade, sortKey, descending, ranking, award]);
  const entries = useMemo(() => journal.entries.filter(({ student }) => textMatches(query, [student.name, student.email])), [journal, query]);
  const scope = [group?.name, grade].filter(Boolean).join(' · ');
  const title = award ? `Рейтинг по награде «${award.title}»`
    : rank ? `Рейтинг ${rank.label.toLowerCase()}` : scope || 'Сводка по группам';
  const hasGroups = Boolean(data?.groups.length);
  const count = overview ? data?.groups.length ?? 0 : entries.length;

  function changeParam(key: 'group' | 'grade' | 'rank' | 'award' | 'sort', value: string) {
    const next = new URLSearchParams(params);
    if (value) next.set(key, value);
    else next.delete(key);
    if (key !== 'sort') setQuery('');
    if (key === 'rank' && value !== 'awardCount' && value !== 'awardCopies') next.delete('award');
    setParams(next);
  }
  function sortBy(key: SortKey) {
    const desc = key === sortKey ? !descending : key !== 'name';
    changeParam('sort', desc ? `-${key}` : key === 'name' ? '' : key);
  }
  function reset() {
    setQuery('');
    const next = new URLSearchParams(params);
    for (const key of ['group', 'grade', 'rank', 'award', 'sort']) next.delete(key);
    setParams(next);
  }

  return (
    <div className="min-w-0 space-y-4">
      <div>
        <h2 className="text-xl font-bold tracking-tight text-white sm:text-2xl">Журнал успеваемости</h2>
        <p className="mt-1 text-sm text-slate-400">{overview
          ? 'Выберите группу или класс, чтобы увидеть работы учеников. Для сравнения учеников выберите категорию рейтинга.'
          : rank ? 'Ученики с одинаковым результатом занимают одно место.'
          : 'Сдача засчитывается по отметке ученика или оценке преподавателя.'}</p>
      </div>
      {failed && <div role="alert" className="flex flex-wrap items-center gap-x-3 rounded-xl border border-amber-400/30 bg-slate-900 px-4 py-2 text-sm text-amber-200">
        {data ? 'Не удалось обновить журнал. Показаны последние загруженные данные.' : 'Не удалось загрузить журнал.'}
        <button type="button" className={actionClass} onClick={() => { setFailed(false); setAttempt((n) => n + 1); }}>Повторить</button>
      </div>}
      {!data && !failed && <p role="status" className="flex items-center gap-2 py-6 text-sm text-slate-400">
        <Loader2 aria-hidden="true" className="h-4 w-4 motion-safe:animate-spin" /> Загружаем журнал…
      </p>}
      {data && hasGroups && <>
        <div className="gradebook-filters">
          <GradebookSelect label="Группа" value={group?.id ?? ''} onChange={(v) => changeParam('group', v)}>
            <option value="">Все группы</option>{data.groups.map((g) => <option key={g.id} value={g.id}>{g.name}</option>)}
          </GradebookSelect>
          {grades.length > 0 && <GradebookSelect label="Класс" value={grade} onChange={(v) => changeParam('grade', v)}>
            <option value="">Все классы</option>{grades.map((g) => <option key={g} value={g}>{g}</option>)}
          </GradebookSelect>}
          <GradebookSelect label="Рейтинг учеников" value={rank?.key ?? ''} onChange={(v) => changeParam('rank', v)}>
            <option value="">Без рейтинга</option>{rankings.map(({ key, label }) => <option key={key} value={key}>{label}</option>)}
          </GradebookSelect>
          {awardRanking && <GradebookSelect label="Награда" value={award?.code ?? ''} onChange={(v) => changeParam('award', v)}>
            <option value="">Все награды</option>{data.catalog.map((item) => <option key={item.code} value={item.code}>{item.title}</option>)}
          </GradebookSelect>}
          {!overview && <>
            <label className="gradebook-search relative min-w-0">
              <span className="sr-only">Поиск ученика по имени или почте</span>
              <Search aria-hidden="true" className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
              <input type="search" name="student-search" value={query} onChange={(e) => setQuery(e.target.value)}
                placeholder="Найти ученика…" className={`${fieldClass} pl-9 pr-3 placeholder:text-slate-400`} />
            </label>
            <button type="button" className={actionClass} onClick={reset}>Сбросить фильтры</button>
          </>}
        </div>
        <section className="min-w-0 overflow-hidden rounded-xl border border-slate-700/70 bg-slate-900">
          <header className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 px-3 py-3 sm:px-4">
            <h3 id="gradebook-title" className="min-w-0 break-words text-base font-semibold text-white">{title}{rank && scope && ` · ${scope}`}</h3>
            <span className="text-sm text-slate-400 tabular-nums">{count} {pluralRu(count, overview ? ['группа','группы','групп'] : ['ученик','ученика','учеников'])}
              {!overview && !rank && ` · ${journal.pages.length} ${pluralRu(journal.pages.length, ['задание','задания','заданий'])}`}
            </span>
          </header>
          {overview || entries.length > 0 ? <div key={overview ? 'overview' : ranking ?? 'journal'} className="gradebook-scroll scrollbar-site" role="region" aria-labelledby="gradebook-title" tabIndex={0}>
            {overview ? <Overview groups={data.groups} onOpen={(id) => changeParam('group', id)} />
              : <StudentTable title={title} entries={entries} pages={journal.pages} ranking={ranking} award={award?.code ?? ''}
                sortKey={sortKey} descending={descending} onSort={sortBy} />}
          </div> : <p role="status" className="border-t border-slate-700/70 px-4 py-6 text-sm text-slate-300">
            {query.trim() ? 'Учеников по этому запросу не найдено.' : rank ? 'Пока нет результатов для этого рейтинга.' : 'В этой выборке пока нет зачисленных учеников.'}
          </p>}
        </section>
      </>}
      {data && !hasGroups && <p role="status" className="text-sm text-slate-300">
        {isSuperAdmin ? 'В журнале пока нет зачисленных учеников.' : 'Вам пока не назначены учебные группы.'}
      </p>}
    </div>
  );
}
