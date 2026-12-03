export interface Instructor {
  id: string;
  name: string;
  title: string;
  bio: string;
  image_url: string;
  specialization: string;
  specializations: string[];
  role: 'lecturer' | 'seminar';
  sort_order: number;
  created_at: string;
}

export interface Course {
  id: string;
  title: string;
  description: string;
  duration: string;
  level: 'Beginner' | 'Intermediate' | 'Advanced';
  price: number;
  image_url: string;
  instructor_id: string;
  features: string[];
  created_at: string;
  is_active: boolean;
  instructor?: Instructor;
}

export interface Testimonial {
  id: string;
  name: string;
  role: string;
  content: string;
  avatar_url: string;
  rating: number;
  created_at: string;
}

export interface Enrollment {
  id: string;
  name: string;
  email: string;
  phone?: string;
  city?: string;
  grade?: string;
  course_id?: string;
  message?: string;
  status: 'pending' | 'approved' | 'rejected';
  privacy_consent: boolean;
  privacy_consent_at?: string;
  privacy_policy_version?: string;
  parental_confirm: boolean;
  created_at: string;
}

export type UserRole = 'superadmin' | 'admin' | 'student';
export type StageStatus = 'pending' | 'submitted' | 'passed' | 'failed';

export interface UserProfile {
  id: string;
  display_name: string;
  avatar_url: string;
  enrolled_course_id: string | null;
  bio: string;
  role: UserRole;
  is_enrolled: boolean;
  stage1_status: StageStatus;
  stage2_status: StageStatus;
  stage1_score: number | null;
  stage2_score: number | null;
  email: string | null;
  /** Придуманный логин; у аккаунтов Яндекс ID — null. */
  login?: string | null;
  /** Логин Яндекс ID; им же участник подписан в мониторе Контеста. */
  yandex_login?: string | null;
  /** Необязательная настоящая почта, только для восстановления доступа. */
  recovery_email?: string | null;
  /** Почта для связи из анкеты; заполняется сопоставлением, не участником. */
  contact_email?: string | null;
  privacy_consent_at: string | null;
  privacy_policy_version: string | null;
  teacher_application?: boolean;
  teacher_application_rejected?: boolean;
  stage1_submitted_at?: string | null;
  stage2_submitted_at?: string | null;
  stage1_viewed_at?: string | null;
  stage2_viewed_at?: string | null;
  questionnaire_submitted_at?: string | null;
  selection_rejected?: boolean;
  selection_waitlisted?: boolean;
  /** Когда человек последний раз был на сайте; отмечает touch_last_seen. */
  last_seen_at?: string | null;
  city?: string | null;
  school?: string | null;
  grade?: string | null;
  created_at: string;
  updated_at: string;
}

export interface GroupTeacher {
  id: string;
  group_id: string;
  user_id: string;
  created_at: string;
}

export interface Group {
  id: string;
  name: string;
  group_type: 'enrolled' | 'teacher';
  teacher_id: string | null;
  created_at: string;
}

export interface GroupMember {
  id: string;
  group_id: string;
  user_id: string;
  created_at: string;
}

export interface ScheduleItem {
  id: string;
  user_id: string;
  title: string;
  description: string;
  event_type: 'lesson' | 'webinar' | 'homework' | 'exam' | 'consultation';
  status: 'upcoming' | 'completed' | 'missed' | 'cancelled';
  scheduled_at: string;
  duration_minutes: number;
  meeting_url: string;
  created_at: string;
}

export type ScheduleEventType = 'lecture' | 'seminar' | 'webinar' | 'homework' | 'exam' | 'consultation';

export interface ScheduleEvent {
  id: string;
  title: string;
  description: string;
  event_type: ScheduleEventType;
  scheduled_at: string;
  duration_minutes: number;
  meeting_url: string;
  /** Устарело: одна группа. Держится равной единственной из group_ids или null. */
  group_id: string | null;
  /** Группы-адресаты; пусто — все зачисленные. */
  group_ids?: string[];
  /** Страница материалов лекции или семинара — то же занятие. */
  lesson_page_id?: string | null;
  created_by: string | null;
  created_at: string;
  updated_at: string;
  group?: Pick<Group, 'id' | 'name'> | null;
  /**
   * Страница занятия: карточка в расписании показывает её обложку и статус.
   * Ученику приходит, только если страница опубликована и ему видна.
   */
  lesson_page?: Pick<LessonPage, 'id' | 'lesson_type' | 'is_published' | 'title' | 'cover_url'> | null;
}

/**
 * Запись календаря: событие расписания или дедлайн ДЗ. Дедлайн — не строка
 * schedule_events, а срок со страницы задания, приведённый к виду события,
 * чтобы календарь, сортировки и списки работали с ним одинаково.
 */
export type CalendarEntry = ScheduleEvent & {
  /** Есть только у дедлайна ДЗ. */
  homeworkPageId?: string;
  /** Для дедлайна: опубликовано ли задание (сотрудники видят и черновики). */
  homeworkPublished?: boolean;
  /** Для дедлайна: максимальный балл — чтобы показать ученику оценку. */
  homeworkMaxScore?: number;
};

export type HomeworkSubmissionStatus = 'draft' | 'submitted' | 'graded';

export interface HomeworkAssignment {
  id: string;
  title: string;
  lesson_summary: string;
  materials: string;
  tasks: string;
  external_url: string;
  due_at: string | null;
  schedule_event_id: string | null;
  group_id: string | null;
  created_by: string | null;
  is_published: boolean;
  created_at: string;
  updated_at: string;
  schedule_event?: Pick<ScheduleEvent, 'id' | 'title' | 'scheduled_at'> | null;
  group?: Pick<Group, 'id' | 'name'> | null;
}

export interface HomeworkSubmission {
  id: string;
  assignment_id: string;
  user_id: string;
  answer_text: string;
  status: HomeworkSubmissionStatus;
  score: number | null;
  feedback: string;
  graded_by: string | null;
  submitted_at: string | null;
  graded_at: string | null;
  created_at: string;
  updated_at: string;
  assignment?: HomeworkAssignment;
  student?: Pick<UserProfile, 'id' | 'display_name' | 'email' | 'avatar_url'>;
}

export interface CourseProgress {
  id: string;
  user_id: string;
  course_id: string;
  module_title: string;
  module_index: number;
  completed: boolean;
  score: number | null;
  completed_at: string | null;
  created_at: string;
}

export interface Achievement {
  id: string;
  user_id: string;
  copies?: number;
  /** Код из каталога; у выданных до каталога — null, их узнают по названию. */
  code?: string | null;
  title: string;
  description: string;
  icon: string;
  earned_at: string;
  /** Ученик закрыл окно «новое достижение»; null — окно ещё покажут. */
  seen_at?: string | null;
}

/** Достижение из каталога: что показать в окне получения и в «Прогрессе». */
export interface AchievementLevel {
  title: string;
  description?: string;
  threshold: number;
  image_url: string;
}

export interface AchievementDefinition {
  repeatable?: boolean;
  levels?: AchievementLevel[];
  code: string;
  is_system?: boolean;
  staff_ok?: boolean;
  title: string;
  description: string;
  /** Как получить — видно, пока достижение не получено. */
  hint: string;
  /** Путь от корня сайта (/achievements/…) или полный адрес; '' — картинки нет. */
  image_url: string;
  sort_order: number;
}

export interface SelectionStageConfig {
  id: number;
  essay_form_id: string;
  essay_published: boolean;
  questionnaire_form_id: string;
  questionnaire_published: boolean;
  contest_url: string;
  contest_published: boolean;
  /** Инструкция к контесту (Markdown) над кнопкой перехода; '' — без инструкции. */
  contest_instructions: string;
  /** Подписи служебных аккаунтов Контеста: проверка честности их не учитывает. */
  contest_staff: string[];
  /** Параметр адреса, которым в форму подставляется код участника; '' — выключено. */
  questionnaire_prefill_param: string;
  essay_prefill_param: string;
  updated_at: string | null;
  updated_by: string | null;
}

export type SelectionFormKind = 'questionnaire' | 'essay' | 'contest';

/** Подтверждённая связь ответа формы с аккаунтом. */
export interface SelectionFormLink {
  id: string;
  user_id: string;
  form_kind: SelectionFormKind;
  contact_email: string | null;
  form_name: string;
  form_submitted_at: string | null;
  /** Ссылка на присланную работу: доказательство, что этап действительно сдан. */
  work_url: string | null;
  /** Номер ответа в выгрузке; у связей, сохранённых до версий, — пусто. */
  answer_key: string | null;
  /** Итог быстрой проверки честности (контест): предположение с доводами. */
  review_note?: string | null;
  source_file: string;
  source_row: number | null;
  match_score: number | null;
  match_signals: string[];
  confirmed_by: string | null;
  created_at: string;
  updated_at: string;
}

/** Строка блока «Ключевые даты»: слева срок, справа что к нему приурочено. */
export interface KeyDate {
  date: string;
  label: string;
}

export interface LandingConfig {
  id: number;
  hero_badge_text: string;
  key_dates_published: boolean;
  key_dates_title: string;
  key_dates_note: string;
  key_dates: KeyDate[];
  updated_at: string | null;
  updated_by: string | null;
}

export interface CommunityConfig {
  id: number;
  telegram_invite_url: string;
  telegram_invite_message: string;
  updated_at: string | null;
  updated_by: string | null;
}

export type LessonPageType = 'lecture' | 'seminar';

export type LessonBlockType = 'recording' | 'text' | 'materials' | 'homework_link';

/** Файл в блоке «Файлы» занятия или ДЗ: загруженный на сайт или ссылка на Яндекс.Диск/PDF. */
export type DocumentFile = {
  url: string;
  title?: string;
  /** Размер в байтах — у загруженных файлов; ученик видит его до открытия. */
  size?: number;
};

export type LessonBlockContent = {
  url?: string;
  body?: string;
  label?: string;
  /** Файлы блока «Конспект и материалы». */
  files?: DocumentFile[];
  /** Один файл в старых блоках «Конспект и материалы» — до списка files. */
  pdf_url?: string;
  pdf_title?: string;
  /** ID страницы домашнего задания из homework_pages */
  homework_page_id?: string;
};

export interface LessonPageBlock {
  id: string;
  page_id: string;
  block_type: LessonBlockType;
  sort_order: number;
  content: LessonBlockContent;
  created_at: string;
}

export interface LessonPage {
  id: string;
  title: string;
  lesson_type: LessonPageType;
  lesson_date: string;
  cover_url: string | null;
  is_published: boolean;
  /** Группы-адресаты; у связанной с событием страницы — копия групп события. */
  group_ids?: string[];
  created_by: string | null;
  created_at: string;
  updated_at: string;
  blocks?: LessonPageBlock[];
}

export type HomeworkBlockType = 'text' | 'image' | 'video' | 'document' | 'yandex_form' | 'contest' | 'chat';

export type HomeworkBlockContent = {
  body?: string;
  url?: string;
  caption?: string;
  /** Файлы блока «Файлы задания». */
  files?: DocumentFile[];
  form_id?: string;
};

export interface HomeworkPageBlock {
  id: string;
  page_id: string;
  block_type: HomeworkBlockType;
  sort_order: number;
  content: HomeworkBlockContent;
  created_at: string;
}

export interface HomeworkPage {
  id: string;
  title: string;
  due_at: string | null;
  max_score: number;
  is_published: boolean;
  /** Группы-адресаты; пусто — все зачисленные. */
  group_ids?: string[];
  created_by: string | null;
  created_at: string;
  updated_at: string;
  blocks?: HomeworkPageBlock[];
}

export interface HomeworkPageSubmission {
  id: string;
  page_id: string;
  user_id: string;
  answer_text: string;
  status: HomeworkSubmissionStatus;
  score: number | null;
  feedback: string;
  graded_by: string | null;
  submitted_at: string | null;
  graded_at: string | null;
  created_at: string;
  updated_at: string;
  page?: Pick<HomeworkPage, 'id' | 'title' | 'max_score'>;
  student?: Pick<UserProfile, 'id' | 'display_name' | 'email' | 'avatar_url'>;
  /**
   * Только в очереди проверки: записи ещё нет, ученик не отмечал сдачу
   * (решение в чате группы). Оценка создаст запись.
   */
  unmarked?: boolean;
}
