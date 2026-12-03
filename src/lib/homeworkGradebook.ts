import { loadAchievementCatalog } from './achievementApi';
import { achievementCode, achievementStacks } from './achievementUtils';
import { groupsForTeacher, type GroupTeacherRow } from './groupUtils';
import { visibleToGroup } from './groupTargeting';
import { computeWeightedHomeworkAvg } from './homeworkUtils';
import { profileDisplayName } from './profileUtils';
import {
  buildHomeworkPageProgress, computeProgressPercent, HOMEWORK_SUBMISSION_STATUS_COLUMNS,
  type HomeworkPageProgress, type HomeworkSubmissionStatus,
} from './progressUtils';
import { supabase } from './supabase';
import type { Achievement, AchievementDefinition, Group, GroupMember, HomeworkPage, UserProfile } from './types';

export type GradebookPage = Pick<HomeworkPage, 'id' | 'title' | 'due_at' | 'max_score' | 'group_ids'>;
type Student = Pick<UserProfile, 'id' | 'display_name' | 'grade' | 'email' | 'stage1_score' | 'stage2_score' | 'last_seen_at'>;
type Membership = Pick<GroupMember, 'group_id' | 'user_id'>;
type GroupInfo = Pick<Group, 'id' | 'name' | 'group_type'>;
type JournalGroup = GroupInfo & { is_mine: boolean };
type JournalStudent = Student & {
  group_id: string | null;
  homework: Omit<HomeworkSubmissionStatus, 'user_id'>[];
  awards: Omit<Grant, 'user_id'>[];
};
type Grant = Pick<Achievement, 'user_id' | 'code' | 'title' | 'copies'>;
type EarnedAward = { code: string; title: string; copies: number; levels: string[] };

export type GradebookRow = {
  id: string;
  name: string;
  email: string | null;
  grade: string;
  groupName: string;
  workByPage: Map<string, HomeworkPageProgress>;
  handedIn: number;
  missing: number;
  awaitingReview: number;
  average: number | null;
  gradedCount: number;
  draftCount: number;
  overdue: number;
  progress: number;
  stage1: number | null;
  stage2: number | null;
  selection: number | null;
  lastSeen: string | null;
  awards: EarnedAward[];
  awardCount: number;
  awardCopies: number;
};

export type GradebookGroup = {
  id: string;
  name: string;
  groupType: Group['group_type'] | null;
  pages: GradebookPage[];
  rows: GradebookRow[];
};

export type GradebookData = {
  groups: GradebookGroup[];
  catalog: AchievementDefinition[];
  ownGroupIds: string[] | null;
  fullCohort: boolean;
};

function makeRow(student: Student, group: GradebookGroup, submissions: HomeworkSubmissionStatus[], awards: EarnedAward[]): GradebookRow {
  const work = buildHomeworkPageProgress(group.pages, submissions, student.id);
  const graded = work.filter((entry) => entry.status === 'graded');
  const awaitingReview = work.filter((entry) => entry.status === 'submitted').length;
  const handedIn = graded.length + awaitingReview;
  const grade = student.grade?.trim();
  return {
    id: student.id,
    name: profileDisplayName(student),
    email: student.email,
    grade: grade && /^\d{1,2}[а-яёa-z]?$/i.test(grade) ? `${grade} класс` : grade || 'Класс не указан',
    groupName: group.name,
    workByPage: new Map(work.map((entry) => [entry.pageId, entry])),
    handedIn,
    missing: work.length - handedIn,
    awaitingReview,
    gradedCount: graded.length,
    draftCount: work.filter((entry) => entry.status === 'draft').length,
    overdue: work.filter((entry) => (entry.status === 'none' || entry.status === 'draft') && entry.dueAt && Date.parse(entry.dueAt) < Date.now()).length,
    progress: computeProgressPercent(work),
    stage1: student.stage1_score,
    stage2: student.stage2_score,
    selection: student.stage1_score == null && student.stage2_score == null ? null : (student.stage1_score ?? 0) + (student.stage2_score ?? 0),
    lastSeen: student.last_seen_at ?? null,
    awards,
    awardCount: awards.length,
    awardCopies: awards.reduce((total, award) => total + award.copies, 0),
    average: computeWeightedHomeworkAvg(graded.flatMap((entry) =>
      entry.score === null ? [] : [{ score: entry.score, maxScore: entry.maxScore }],
    )),
  };
}

function buildGradebook(
  groups: GroupInfo[], members: Membership[], students: Student[], pages: GradebookPage[],
  submissions: HomeworkSubmissionStatus[], grants: Grant[], catalog: AchievementDefinition[], includeUnassigned: boolean,
): GradebookGroup[] {
  const catalogByCode = new Map(catalog.map((definition) => [definition.code, definition]));
  const awardsByStudent = new Map<string, EarnedAward[]>();
  for (const grant of grants) {
    const definition = catalogByCode.get(achievementCode(grant) ?? '');
    if (!definition) continue;
    const copies = definition.repeatable ? grant.copies ?? 1 : 1;
    const levels = definition.repeatable ? achievementStacks(definition, copies)
      .filter((stack) => stack.level > 1)
      .map((stack) => stack.quantity > 1 ? `${stack.title} ×${stack.quantity}` : stack.title) : [];
    const award = { code: definition.code, title: definition.title, copies, levels };
    const awards = awardsByStudent.get(grant.user_id);
    if (awards) awards.push(award);
    else awardsByStudent.set(grant.user_id, [award]);
  }
  const submissionsByStudent = new Map<string, HomeworkSubmissionStatus[]>();
  for (const submission of submissions) {
    const list = submissionsByStudent.get(submission.user_id);
    if (list) list.push(submission);
    else submissionsByStudent.set(submission.user_id, [submission]);
  }
  const sections = groups.map((group) => ({
    id: group.id,
    name: group.name,
    groupType: group.group_type,
    pages: pages.filter((page) => visibleToGroup(page.group_ids, group.id)),
    rows: [] as GradebookRow[],
  }));
  const byGroup = new Map(sections.map((section) => [section.id, section]));
  const unassigned: GradebookGroup = {
    id: 'none', name: 'Без группы', groupType: null, rows: [],
    pages: pages.filter((page) => visibleToGroup(page.group_ids, null)),
  };
  const groupOf = new Map(members.map((member) => [member.user_id, member.group_id]));
  for (const student of students) {
    const groupId = groupOf.get(student.id);
    const section = groupId ? byGroup.get(groupId) : (includeUnassigned ? unassigned : undefined);
    if (includeUnassigned && !section) throw new Error('Состав групп изменился во время загрузки.');
    if (section) section.rows.push(makeRow(student, section, submissionsByStudent.get(student.id) ?? [], awardsByStudent.get(student.id) ?? []));
  }
  // Служебная группа зачисленных нужна в журнале, только если в ней есть ученики.
  const visible: GradebookGroup[] = sections.filter((section) => section.groupType === 'teacher' || section.rows.length > 0);
  if (unassigned.rows.length) visible.push(unassigned);
  for (const section of visible) {
    section.rows.sort((a, b) => a.name.localeCompare(b.name, 'ru') || a.id.localeCompare(b.id));
  }
  return visible;
}

// Одна выборка PostgREST ограничена по числу строк. Потерянная при этом сдача
// выглядела бы как долг, поэтому читаем все страницы в стабильном порядке.
async function readAll<T>(query: {
  range(from: number, to: number): PromiseLike<{ data: T[] | null; error: { message: string } | null }>;
}): Promise<T[]> {
  const rows: T[] = [];
  const size = 500;
  for (let from = 0; ; from += size) {
    const { data, error } = await query.range(from, from + size - 1);
    if (error) throw error;
    rows.push(...(data ?? []));
    if (!data || data.length < size) return rows;
  }
}

async function forStudentBatches<T>(ids: string[], load: (batch: string[]) => Promise<T[]>): Promise<T[]> {
  const requests: Promise<T[]>[] = [];
  for (let i = 0; i < ids.length; i += 80) requests.push(load(ids.slice(i, i + 80)));
  return (await Promise.all(requests)).flat();
}

// Во время поэтапного обновления старой базы используем прежний журнал в пределах действующих прав.
async function loadLegacySource(userId: string, isSuperAdmin: boolean, signal: AbortSignal) {
  const [allGroups, teachers, members, submissions] = await Promise.all([
    readAll<Group>(supabase.from('groups').select('*').order('name').order('id').abortSignal(signal)),
    isSuperAdmin ? [] : readAll<GroupTeacherRow>(supabase.from('group_teachers').select('*')
      .eq('user_id', userId).order('id').abortSignal(signal)),
    readAll<Membership>(supabase.from('group_members').select('group_id, user_id').order('id').abortSignal(signal)),
    readAll<HomeworkSubmissionStatus>(supabase.from('homework_page_submissions')
      .select(HOMEWORK_SUBMISSION_STATUS_COLUMNS).order('id').abortSignal(signal)),
  ]);
  const groups = isSuperAdmin ? allGroups : groupsForTeacher(allGroups, teachers, userId);
  const profiles = (ids?: string[]) => {
    const query = supabase.from('user_profiles').select('id, display_name, grade, email, stage1_score, stage2_score, last_seen_at')
      .eq('role', 'student').eq('is_enrolled', true).order('id').abortSignal(signal);
    return readAll<Student>(ids ? query.in('id', ids) : query);
  };
  let students: Student[];
  if (isSuperAdmin) {
    students = await profiles();
  } else {
    const groupIds = new Set(groups.map((group) => group.id));
    const ids = members.filter((member) => groupIds.has(member.group_id)).map((member) => member.user_id);
    // Ограничиваем и состав учеников, и длину адреса каждого запроса.
    students = await forStudentBatches(ids, profiles);
  }
  const grants = await forStudentBatches(students.map((student) => student.id), (ids) =>
    readAll<Grant>(supabase.from('achievements').select('user_id, code, title, copies').in('user_id', ids).order('id').abortSignal(signal)),
  );
  return { groups, members, students, submissions, grants, fullCohort: isSuperAdmin, ownGroupIds: isSuperAdmin ? null : groups.map((group) => group.id) };
}

async function loadJournalSource(userId: string, isSuperAdmin: boolean, signal: AbortSignal) {
  let groups: JournalGroup[];
  try {
    groups = await readAll<JournalGroup>(supabase.rpc('cohort_gradebook_groups').order('name').order('id').abortSignal(signal));
  } catch (error) {
    if (error && typeof error === 'object' && 'code' in error && error.code === 'PGRST202') {
      return loadLegacySource(userId, isSuperAdmin, signal);
    }
    throw error;
  }

  const students: Student[] = [];
  const members: Membership[] = [];
  const submissions: HomeworkSubmissionStatus[] = [];
  const grants: Grant[] = [];
  let after: string | null = null;
  for (;;) {
    const { data, error } = await supabase.rpc('cohort_gradebook_students', { p_after: after })
      .order('id').abortSignal(signal);
    if (error) throw error;
    const batch = (data ?? []) as JournalStudent[];
    if (!batch.length) break;
    for (const { group_id, homework, awards, ...student } of batch) {
      students.push(student);
      if (group_id) members.push({ group_id, user_id: student.id });
      for (const item of homework) submissions.push({ ...item, user_id: student.id });
      for (const award of awards) grants.push({ ...award, user_id: student.id });
    }
    after = batch[batch.length - 1].id;
  }
  const ownGroupIds = isSuperAdmin ? null : groups.filter((group) => group.is_mine).map((group) => group.id);
  return { groups, members, students, submissions, grants, fullCohort: true, ownGroupIds };
}

export async function loadHomeworkGradebook(userId: string, isSuperAdmin: boolean, signal: AbortSignal): Promise<GradebookData> {
  const [source, pages, catalog] = await Promise.all([
    loadJournalSource(userId, isSuperAdmin, signal),
    readAll<GradebookPage>(supabase.from('homework_pages').select('id, title, due_at, max_score, group_ids')
      .eq('is_published', true).order('due_at', { nullsFirst: false }).order('id').abortSignal(signal)),
    loadAchievementCatalog({ strict: true }),
  ]);
  const { groups, members, students, submissions, grants, fullCohort, ownGroupIds } = source;
  return { groups: buildGradebook(groups, members, students, pages, submissions, grants, catalog, fullCohort), catalog, fullCohort, ownGroupIds };
}
