import { useEffect, useMemo, useState, type ReactNode } from 'react';
import { useSearchParams } from 'react-router-dom';
import { ChevronDown, Loader2, Search } from 'lucide-react';
import { pluralRu } from '../../lib/dateTimeInput';
import { loadHomeworkGradebook, type GradebookData } from '../../lib/homeworkGradebook';
import { defaultJournalGroup, groupsForJournal, metricLabels, rankings, studentJournal, type Metric, type SortKey } from '../../lib/gradebookView';
import { textMatches } from '../../lib/listFilters';
import { sortGradeLabels } from '../../lib/progressUtils';
import { GroupOverview, HomeworkRegister, StudentRanking, StudentStatisticsDialog } from './GradebookTables';
import './StatisticsTab.css';

const REFRESH_MS = 60_000;
const ALL_GROUPS = 'all';
const fieldClass = 'h-11 w-full rounded-lg border border-slate-700 bg-slate-900 text-sm text-slate-100 focus-visible:outline focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-blue-400';
const actionClass = 'min-h-11 rounded-lg px-2 text-sm font-medium text-blue-300 hover:text-blue-200 focus-visible:outline focus-visible:outline-2 focus-visible:outline-blue-400';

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

export default function StatisticsTab({ userId, isSuperAdmin }: { userId: string; isSuperAdmin: boolean }) {
  const [data, setData] = useState<GradebookData | null>(null);
  const [failed, setFailed] = useState(false);
  const [attempt, setAttempt] = useState(0);
  const [query, setQuery] = useState('');
  const [studentId, setStudentId] = useState<string | null>(null);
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

  const groups = useMemo(() => groupsForJournal(data?.groups ?? []), [data]);
  const overview = params.get('view') === 'groups';
  const grades = useMemo(() => sortGradeLabels([...new Set(groups.flatMap((item) => item.rows.map((row) => row.grade)))]), [groups]);
  const grade = grades.find((item) => item === params.get('grade')) ?? '';
  const rank = rankings.find((option) => option.key === params.get('rank'));
  const requestedGroup = params.get('group');
  const myGroups = data?.ownGroupIds;
  const initialGroup = myGroups
    ? groups.find((item) => myGroups.includes(item.id) && item.rows.length > 0)
    : defaultJournalGroup(groups);
  const explicitGroup = groups.find((item) => item.id === requestedGroup);
  // Служебная группа «Зачисленные» хранит только часть потока. Её старые ссылки ведут на полный список.
  const wholeCohort = requestedGroup === ALL_GROUPS || data?.groups.some((item) => item.id === requestedGroup && item.groupType === 'enrolled');
  const group = wholeCohort ? undefined : explicitGroup ?? (!grade && !rank ? initialGroup : undefined);
  const groupId = group?.id;
  const scopeId = groupId ?? ALL_GROUPS;
  useEffect(() => {
    if (overview || !groups.length || requestedGroup === scopeId || params.get('tab') !== 'statistics') return;
    const next = new URLSearchParams(params);
    next.set('group', scopeId);
    setParams(next, { replace: true });
  }, [overview, groups.length, scopeId, requestedGroup, params, setParams]);

  const groupGrades = useMemo(() => new Set(group?.rows.map((row) => row.grade)), [group]);
  const canChooseWholeClass = group && groups.some((item) => item.id !== group.id && item.rows.length > 0);
  const awardRanking = rank?.key === 'awardCount' || rank?.key === 'awardCopies';
  const award = awardRanking ? data?.catalog.find((item) => item.code === params.get('award')) : undefined;
  const ranking: Metric | null = award ? 'singleAward' : rank?.key ?? null;
  const sortParam = params.get('sort') ?? 'name';
  const rawSortKey = sortParam.replace(/^-/, '');
  const sortKey: SortKey = Object.prototype.hasOwnProperty.call(metricLabels, rawSortKey) ? rawSortKey as Metric : 'name';
  const descending = sortParam === `-${sortKey}`;
  const journal = useMemo(() => overview ? { entries: [], pages: [] }
    : studentJournal(groups, groupId ?? '', grade, sortKey, descending, ranking, award?.code ?? ''),
  [overview, groups, groupId, grade, sortKey, descending, ranking, award]);
  const entries = useMemo(() => journal.entries.filter(({ student }) => textMatches(query, [student.name, student.email])), [journal, query]);
  const selectedStudent = studentId && entries.find(({ student }) => student.id === studentId)?.student;
  const cohortLabel = data?.fullCohort ? 'Весь поток' : 'Все мои ученики';
  const scope = [group?.name, grade].filter(Boolean).join(' · ') || cohortLabel;
  const title = overview ? 'Сводка по группам' : award ? `Рейтинг по награде «${award.title}»` : rank ? `Рейтинг ${rank.label.toLowerCase()}` : scope;
  const count = overview ? groups.length : entries.length;
  const canReset = Boolean(query.trim() || grade || rank || rawSortKey !== 'name' || descending || groupId !== initialGroup?.id);

  function changeParam(key: 'group' | 'grade' | 'rank' | 'award' | 'sort', value: string, nextScope = scopeId) {
    const next = new URLSearchParams(params);
    next.set('group', nextScope);
    if (value) next.set(key, value);
    else next.delete(key);
    if (key === 'group' && value === ALL_GROUPS) {
      for (const filter of ['grade', 'rank', 'award']) next.delete(filter);
    } else if (key === 'group' && grade) {
      const target = groups.find((item) => item.id === value);
      if (!target?.rows.some((row) => row.grade === grade)) next.delete('grade');
    }
    if (key === 'rank' && value !== 'awardCount' && value !== 'awardCopies') next.delete('award');
    if (key !== 'sort') setQuery('');
    setParams(next);
  }
  function chooseGrade(value: string) {
    const wholeClass = value.startsWith('all:');
    const label = value.slice(value.indexOf(':') + 1);
    changeParam('grade', label, wholeClass ? ALL_GROUPS : groupId);
  }
  function sortBy(key: SortKey) {
    const desc = key === sortKey ? !descending : key !== 'name';
    changeParam('sort', desc ? `-${key}` : key === 'name' ? '' : key);
  }
  function reset() {
    setQuery('');
    const next = new URLSearchParams(params);
    for (const key of ['group', 'grade', 'rank', 'award', 'sort']) next.delete(key);
    if (initialGroup) next.set('group', initialGroup.id);
    setParams(next);
  }
  function changeView(showOverview: boolean) {
    if (showOverview === overview) return;
    const next = new URLSearchParams(params);
    if (showOverview) next.set('view', 'groups');
    else next.delete('view');
    setParams(next);
  }
  function openGroupJournal(id: string) {
    const next = new URLSearchParams(params);
    for (const key of ['view', 'grade', 'rank', 'award', 'sort']) next.delete(key);
    next.set('group', id);
    setQuery('');
    setParams(next);
  }

  return (
    <div className="min-w-0 space-y-4">
      <div className="flex flex-wrap items-center justify-between gap-2">
        <h2 className="text-xl font-bold tracking-tight text-white sm:text-2xl">Успеваемость</h2>
        {groups.length > 0 && <div className="gradebook-views" role="group" aria-label="Представление статистики">
          <button type="button" aria-pressed={!overview} onClick={() => changeView(false)}>Журнал учеников</button>
          <button type="button" aria-pressed={overview} onClick={() => changeView(true)}>Сводка по группам</button>
        </div>}
      </div>
      {failed && <div role="alert" className="flex flex-wrap items-center gap-x-3 rounded-xl border border-amber-400/30 bg-slate-900 px-4 py-2 text-sm text-amber-200">
        {data ? 'Не удалось обновить журнал. Показаны последние загруженные данные.' : 'Не удалось загрузить журнал.'}
        <button type="button" className={actionClass} onClick={() => { setFailed(false); setAttempt((n) => n + 1); }}>Повторить</button>
      </div>}
      {!data && !failed && <p role="status" className="flex items-center gap-2 py-6 text-sm text-slate-400">
        <Loader2 aria-hidden="true" className="h-4 w-4 motion-safe:animate-spin" /> Загружаем журнал…
      </p>}
      {data && groups.length > 0 && <>
        {!overview && <div className="gradebook-filters">
          <GradebookSelect label="Группа" value={scopeId} onChange={(v) => changeParam('group', v)}>
            <option value={ALL_GROUPS}>{cohortLabel}</option>
            {groups.map((item) => <option key={item.id} value={item.id}>{item.name}</option>)}
          </GradebookSelect>
          {grades.length > 0 && <GradebookSelect label="Класс" value={grade && `${group ? 'group' : 'all'}:${grade}`} onChange={chooseGrade}>
            <option value="">Все классы</option>
            {canChooseWholeClass ? <>
              <optgroup label="Класс целиком">{grades.map((item) => <option key={item} value={`all:${item}`}>{item}</option>)}</optgroup>
              {groupGrades.size > 0 && <optgroup label="Только в выбранной группе">{grades.filter((item) => groupGrades.has(item)).map((item) => <option key={item} value={`group:${item}`}>{item}</option>)}</optgroup>}
            </> : grades.map((item) => <option key={item} value={`${group ? 'group' : 'all'}:${item}`}>{item}</option>)}
          </GradebookSelect>}
          <GradebookSelect label="Журнал и рейтинги" value={rank?.key ?? ''} onChange={(v) => changeParam('rank', v)}>
            <option value="">Журнал</option>
            <optgroup label="Рейтинги учеников">{rankings.map(({ key, label }) => <option key={key} value={key}>{label}</option>)}</optgroup>
          </GradebookSelect>
          {awardRanking && <GradebookSelect label="Награда" value={award?.code ?? ''} onChange={(v) => changeParam('award', v)}>
            <option value="">Все награды</option>{data.catalog.map((item) => <option key={item.code} value={item.code}>{item.title}</option>)}
          </GradebookSelect>}
          <label className="gradebook-search relative min-w-0">
            <span className="sr-only">Поиск ученика по имени или почте</span>
            <Search aria-hidden="true" className="pointer-events-none absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-slate-400" />
            <input type="search" name="student-search" value={query} onChange={(e) => setQuery(e.target.value)}
              placeholder="Поиск…" className={`${fieldClass} pl-9 pr-3 placeholder:text-slate-400`} />
          </label>
          {canReset && <button type="button" className={actionClass} onClick={reset}>Сбросить фильтры</button>}
        </div>}
        <section className="min-w-0 overflow-hidden rounded-xl border border-slate-700/70 bg-slate-900">
          <header className="flex flex-wrap items-baseline justify-between gap-x-4 gap-y-1 px-3 py-3 sm:px-4">
            <h3 id="gradebook-title" className="min-w-0 break-words text-base font-semibold text-white">{title}{!overview && rank && ` · ${scope}`}</h3>
            <span className="text-sm text-slate-400 tabular-nums">{count} {pluralRu(count, overview ? ['группа','группы','групп'] : ['ученик','ученика','учеников'])}
              {!overview && !rank && ` · ${journal.pages.length} ${pluralRu(journal.pages.length, ['задание','задания','заданий'])}`}
            </span>
          </header>
          {overview || entries.length > 0 ? <div key={JSON.stringify([overview, groupId, grade, ranking, award?.code])} className="gradebook-scroll scrollbar-site" role="region" aria-labelledby="gradebook-title" tabIndex={0}>
            {overview ? <GroupOverview groups={groups} onOpen={openGroupJournal} />
              : ranking ? <StudentRanking title={title} entries={entries} ranking={ranking} award={award?.code ?? ''} onOpen={setStudentId} />
              : <HomeworkRegister title={title} entries={entries} pages={journal.pages} showGroup={!group}
                  sorting={{ sortKey, descending, onSort: sortBy }} onOpen={setStudentId} />}
          </div> : <p role="status" className="border-t border-slate-700/70 px-4 py-6 text-sm text-slate-300">
            {query.trim() ? 'Учеников по этому запросу не найдено.' : rank ? 'Пока нет результатов для этого рейтинга.' : 'В этой выборке пока нет зачисленных учеников.'}
          </p>}
        </section>
        {selectedStudent && <StudentStatisticsDialog student={selectedStudent} onClose={() => setStudentId(null)} />}
      </>}
      {data && !data.groups.length && <p role="status" className="text-sm text-slate-300">
        {data.fullCohort ? 'В журнале пока нет зачисленных учеников.' : 'Вам пока не назначены учебные группы.'}
      </p>}
    </div>
  );
}
