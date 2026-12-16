import { useEffect, useMemo, useState } from 'react';
import ListSearchBar from '../../components/ListSearchBar';
import { textMatches } from '../../lib/listFilters';
import {
  ArrowDown, ArrowLeft, ArrowUp, Eye, Loader2, Plus, Trash2,
} from 'lucide-react';
import { supabase } from '../../lib/supabase';
import { useAuth } from '../../lib/AuthContext';
import { useAppDialog } from '../../lib/AppDialogContext';
import type { Group, HomeworkBlockContent, HomeworkBlockType, HomeworkPage, HomeworkPageBlock } from '../../lib/types';
import GroupMultiSelect from '../../components/GroupMultiSelect';
import {
  HOMEWORK_BLOCK_LABELS,
  HOMEWORK_CONTENT_BLOCK_TYPES,
  HOMEWORK_SUBMISSION_BLOCK_TYPES,
  createDefaultHomeworkBlocks,
  defaultHomeworkBlockContent,
  homeworkDueInputValue,
  normalizeHomeworkMarkdown,
} from '../../lib/homeworkPageUtils';
import {
  DEFAULT_HOMEWORK_MAX_SCORE,
  formatHomeworkScoreValue,
  parseHomeworkMaxScore,
} from '../../lib/homeworkUtils';
import {
  parseYandexFormId, isContestLink, normalizeContestUrl, YANDEX_FORM_INPUT_PLACEHOLDER,
} from '../../lib/selectionConfig';
import { homeworkPageLoadError, homeworkPageSaveError } from '../../lib/homeworkPageLoadError';
import VideoEmbed from '../../components/VideoEmbed';
import MarkdownEditor from '../../components/MarkdownEditor';
import YandexFormEmbed from '../../components/YandexFormEmbed';
import ContestLinkCard from '../../components/ContestLinkCard';
import HomeworkPageCard from '../../components/HomeworkPageCard';
import HomeworkPageStudentPreview from '../../components/HomeworkPageStudentPreview';
import AdminPageViewBar from '../../components/AdminPageViewBar';
import BlockPlaceholder from '../../components/BlockPlaceholder';
import ImageSourceInput from '../../components/ImageSourceInput';
import DocumentFilesEditor from '../../components/DocumentFilesEditor';
import { HomeworkChatCard } from '../../components/HomeworkPageBlocks';
import { FormDatetime, type DatetimePreset } from '../../components/DateTimeControls';
import { schoolInputToIso } from '../../lib/schoolTime';

/** Срок сдачи — обычно конец дня; 23:59 есть в списке времени отдельно. */
const DUE_TIME = '23:59';
const DUE_TIME_SUGGESTIONS = [DUE_TIME] as const;
const DUE_PRESETS: readonly DatetimePreset[] = [
  { label: 'Завтра', days: 1 },
  { label: 'Через 3 дня', days: 3 },
  { label: 'Через неделю', days: 7 },
  { label: 'Через 2 недели', days: 14 },
];
type EditorBlock = {
  id: string;
  block_type: HomeworkBlockType;
  sort_order: number;
  content: HomeworkBlockContent;
  isNew?: boolean;
};

type EditorState = {
  id: string | null;
  title: string;
  due_at: string;
  max_score: string;
  is_published: boolean;
  /** Каким группам задано; пусто — всем зачисленным. */
  group_ids: string[];
  blocks: EditorBlock[];
};

function emptyEditor(): EditorState {
  return {
    id: null,
    title: '',
    due_at: '',
    max_score: String(DEFAULT_HOMEWORK_MAX_SCORE),
    is_published: false,
    group_ids: [],
    blocks: createDefaultHomeworkBlocks().map((b, i) => ({
      id: crypto.randomUUID(),
      block_type: b.block_type,
      sort_order: i,
      content: { ...b.content },
      isNew: true,
    })),
  };
}

/**
 * Слепок редактора для сравнения с сохранённым. Публикация не в счёт: её
 * переключают отдельными кнопками, и она сразу пишется в базу.
 */
function editorSnapshot(editor: EditorState): string {
  return JSON.stringify({ ...editor, is_published: null });
}

/** Наверх к началу страницы при смене вида (без анимации, если её отключили). */
function scrollToTop() {
  const smooth = !window.matchMedia('(prefers-reduced-motion: reduce)').matches;
  window.scrollTo({ top: 0, behavior: smooth ? 'smooth' : 'auto' });
}

function blocksFromRows(rows: HomeworkPageBlock[]): EditorBlock[] {
  return [...rows]
    .sort((a, b) => a.sort_order - b.sort_order)
    .map((b) => ({
      id: b.id,
      block_type: b.block_type,
      sort_order: b.sort_order,
      content:
        b.block_type === 'text' && b.content.body
          ? { body: normalizeHomeworkMarkdown(b.content.body) }
          : { ...b.content },
    }));
}

export default function HomeworkPagesTab({
  openPageId,
  onPageOpened,
  backLabel = 'К списку',
  onBack,
}: {
  /** Открыть это ДЗ сразу — например, по карточке дедлайна в расписании. */
  openPageId?: string;
  onPageOpened?: () => void;
  /** Куда ведёт «назад» из редактора, если пришли не из списка (из расписания). */
  backLabel?: string;
  onBack?: () => void;
} = {}) {
  const { user } = useAuth();
  const { confirm } = useAppDialog();
  const [groups, setGroups] = useState<Group[]>([]);
  const [pages, setPages] = useState<HomeworkPage[]>([]);
  const [loading, setLoading] = useState(true);
  const [loadError, setLoadError] = useState<string | null>(null);
  const [editor, setEditor] = useState<EditorState | null>(null);
  // Открытое задание сотрудник сначала видит как ученик; редактор — по кнопке.
  const [pageView, setPageView] = useState(false);
  const [savedSnapshot, setSavedSnapshot] = useState('');
  const [saving, setSaving] = useState(false);
  const [message, setMessage] = useState('');
  const [listActionId, setListActionId] = useState<string | null>(null);
  const [query, setQuery] = useState('');

  const visiblePages = useMemo(
    () => pages.filter((p) => textMatches(query, [p.title])),
    [pages, query],
  );

  const loadList = async () => {
    setLoading(true);
    setLoadError(null);
    const { data, error } = await supabase
      .from('homework_pages')
      .select('*')
      // Черновики сверху, затем ближайший срок; без срока — в конце группы
      .order('is_published', { ascending: true })
      .order('due_at', { ascending: true, nullsFirst: false })
      .order('updated_at', { ascending: false });
    if (error) setLoadError(homeworkPageLoadError(error.message));
    else setPages((data ?? []) as HomeworkPage[]);
    setLoading(false);
  };

  const fromLink = Boolean(openPageId && onBack);
  useEffect(() => {
    if (!fromLink) void loadList();
  }, [fromLink]);

  useEffect(() => {
    supabase
      .from('groups')
      .select('*')
      .eq('group_type', 'teacher')
      .order('name')
      .then(({ data }) => setGroups((data ?? []) as Group[]));
  }, []);

  useEffect(() => {
    if (!openPageId) return;
    void openEdit(openPageId);
    onPageOpened?.();
  }, [openPageId, onPageOpened]);

  const openCreate = () => {
    setEditor(emptyEditor());
    setSavedSnapshot('');
    setPageView(false);
    setMessage('');
  };

  const openEdit = async (pageId: string) => {
    setLoading(true);
    setLoadError(null);
    const [pageRes, blocksRes] = await Promise.all([
      supabase.from('homework_pages').select('*').eq('id', pageId).single(),
      supabase.from('homework_page_blocks').select('*').eq('page_id', pageId),
    ]);
    setLoading(false);
    if (pageRes.error || !pageRes.data || blocksRes.error) {
      setLoadError(pageRes.error?.code === 'PGRST116'
        ? 'Задание не найдено или недоступно'
        : homeworkPageLoadError(pageRes.error?.message ?? blocksRes.error?.message) ?? 'Не удалось открыть задание');
      return;
    }
    const page = pageRes.data;
    const opened: EditorState = {
      id: page.id,
      title: page.title,
      due_at: homeworkDueInputValue(page.due_at),
      max_score: formatHomeworkScoreValue(page.max_score ?? DEFAULT_HOMEWORK_MAX_SCORE),
      is_published: page.is_published,
      group_ids: (page as HomeworkPage).group_ids ?? [],
      blocks: blocksFromRows((blocksRes.data ?? []) as HomeworkPageBlock[]),
    };
    setEditor(opened);
    setSavedSnapshot(editorSnapshot(opened));
    setPageView(true);
    setMessage('');
  };

  const closeEditor = () => {
    if (onBack) {
      onBack();
      return;
    }
    setEditor(null);
    setPageView(false);
    loadList();
  };

  const persist = async (publish: boolean) => {
    if (!editor || !user) return;
    if (!editor.title.trim()) {
      setMessage('Укажите название задания');
      return;
    }
    const maxScore = parseHomeworkMaxScore(editor.max_score);
    if (maxScore === null) {
      setMessage('Укажите максимальный балл (например, 10 или 20)');
      return;
    }

    setSaving(true);
    setMessage('');
    const now = new Date().toISOString();
    const isPublished = publish ? true : editor.is_published;
    let pageId = editor.id;

    if (!pageId) {
      const { data: created, error } = await supabase
        .from('homework_pages')
        .insert({
          title: editor.title.trim(),
          due_at: editor.due_at ? schoolInputToIso(editor.due_at) : null,
          max_score: maxScore,
          is_published: isPublished,
          group_ids: editor.group_ids,
          created_by: user.id,
          updated_at: now,
        })
        .select('id')
        .single();
      if (error || !created) {
        setSaving(false);
        setMessage(homeworkPageSaveError(error, 'Не удалось создать страницу'));
        return;
      }
      pageId = created.id;
    } else {
      const { error } = await supabase
        .from('homework_pages')
        .update({
          title: editor.title.trim(),
          due_at: editor.due_at ? schoolInputToIso(editor.due_at) : null,
          max_score: maxScore,
          is_published: isPublished,
          group_ids: editor.group_ids,
          updated_at: now,
        })
        .eq('id', pageId);
      if (error) {
        setSaving(false);
        setMessage(homeworkPageSaveError(error, 'Не удалось сохранить'));
        return;
      }
    }

    await supabase.from('homework_page_blocks').delete().eq('page_id', pageId);

    const blockRows = editor.blocks.map((b, index) => {
      let content = b.content;
      if (b.block_type === 'yandex_form') {
        const formId = parseYandexFormId(b.content.form_id ?? '');
        content = { form_id: formId ?? b.content.form_id?.trim() ?? '' };
      } else if (b.block_type === 'contest') {
        const url = normalizeContestUrl(b.content.url ?? '');
        content = { url: url ?? b.content.url?.trim() ?? '' };
      } else if (b.block_type === 'text') {
        content = { body: normalizeHomeworkMarkdown(b.content.body ?? '') };
      }
      return {
        page_id: pageId,
        block_type: b.block_type,
        sort_order: index,
        content,
      };
    });

    if (blockRows.length > 0) {
      const { error: blockError } = await supabase.from('homework_page_blocks').insert(blockRows);
      if (blockError) {
        setSaving(false);
        setMessage(homeworkPageSaveError(blockError, 'Страница сохранена, но блоки не записались'));
        return;
      }
    }

    setSaving(false);
    const saved: EditorState = { ...editor, id: pageId, is_published: isPublished };
    setEditor(saved);
    setSavedSnapshot(editorSnapshot(saved));
    setMessage(isPublished ? 'Сохранено и опубликовано' : 'Сохранено');
    loadList();
  };

  const unpublish = async () => {
    if (!editor?.id) return;
    setSaving(true);
    const { error } = await supabase
      .from('homework_pages')
      .update({ is_published: false, updated_at: new Date().toISOString() })
      .eq('id', editor.id);
    setSaving(false);
    if (error) {
      setMessage(homeworkPageSaveError(error, 'Не удалось снять с публикации'));
      return;
    }
    setEditor({ ...editor, is_published: false });
    setMessage('Снято с публикации');
    loadList();
  };

  const deletePage = async () => {
    if (!editor?.id) return;
    const ok = await confirm({
      title: 'Удалить задание?',
      message: 'Страница и все блоки будут удалены без возможности восстановления.',
      confirmLabel: 'Удалить',
      danger: true,
    });
    if (!ok) return;
    setSaving(true);
    const { error } = await supabase.from('homework_pages').delete().eq('id', editor.id);
    setSaving(false);
    if (error) {
      setMessage(homeworkPageSaveError(error, 'Не удалось удалить'));
      return;
    }
    closeEditor();
  };

  const togglePublishFromList = async (page: HomeworkPage) => {
    setListActionId(page.id);
    setLoadError(null);
    const nextPublished = !page.is_published;
    const { error } = await supabase
      .from('homework_pages')
      .update({ is_published: nextPublished, updated_at: new Date().toISOString() })
      .eq('id', page.id);
    setListActionId(null);
    if (error) {
      setLoadError(homeworkPageSaveError(error, nextPublished ? 'Не удалось опубликовать' : 'Не удалось снять с публикации'));
      return;
    }
    setPages((prev) => prev.map((p) => (
      p.id === page.id ? { ...p, is_published: nextPublished } : p
    )));
  };

  const deleteFromList = async (page: HomeworkPage) => {
    const ok = await confirm({
      title: 'Удалить задание?',
      message: `«${page.title}» и все блоки будут удалены без возможности восстановления.`,
      confirmLabel: 'Удалить',
      danger: true,
    });
    if (!ok) return;
    setListActionId(page.id);
    setLoadError(null);
    const { error } = await supabase.from('homework_pages').delete().eq('id', page.id);
    setListActionId(null);
    if (error) {
      setLoadError(homeworkPageSaveError(error, 'Не удалось удалить'));
      return;
    }
    setPages((prev) => prev.filter((p) => p.id !== page.id));
  };

  // От текущего состояния, а не от снимка рендера: файлы догружаются после
  // await, и правки, сделанные за это время, не должны пропасть.
  const updateBlockContent = (id: string, patch: Partial<HomeworkBlockContent>) => {
    setEditor((prev) => prev && {
      ...prev,
      blocks: prev.blocks.map((b) => (
        b.id === id ? { ...b, content: { ...b.content, ...patch } } : b
      )),
    });
  };

  const moveBlock = (index: number, dir: -1 | 1) => {
    if (!editor) return;
    const next = index + dir;
    if (next < 0 || next >= editor.blocks.length) return;
    const blocks = [...editor.blocks];
    [blocks[index], blocks[next]] = [blocks[next], blocks[index]];
    setEditor({ ...editor, blocks });
  };

  const removeBlock = async (id: string) => {
    if (!editor) return;
    // Как в редакторе занятия: блок с содержимым удаляем только после вопроса.
    const block = editor.blocks.find((b) => b.id === id);
    const content = block?.content ?? {};
    const hasContent = Boolean(
      content.body?.trim() || content.url?.trim() || content.caption?.trim() || content.form_id?.trim()
      || content.files?.length,
    );
    if (hasContent) {
      const ok = await confirm({
        title: 'Удалить блок?',
        message: 'Его содержимое пропадёт со страницы после сохранения.',
        confirmLabel: 'Удалить',
        danger: true,
      });
      if (!ok) return;
    }
    setEditor((prev) => (prev ? { ...prev, blocks: prev.blocks.filter((b) => b.id !== id) } : prev));
  };

  const addBlock = (type: HomeworkBlockType) => {
    if (!editor) return;
    setEditor({
      ...editor,
      blocks: [
        ...editor.blocks,
        {
          id: crypto.randomUUID(),
          block_type: type,
          sort_order: editor.blocks.length,
          content: defaultHomeworkBlockContent(type),
          isNew: true,
        },
      ],
    });
  };

  const backButton = (
    <button
      type="button"
      onClick={closeEditor}
      className="inline-flex items-center gap-2 min-h-11 -my-3 pr-3 text-sm text-slate-400 hover:text-white transition-colors"
    >
      <ArrowLeft className="w-4 h-4" />
      {backLabel}
    </button>
  );

  if (fromLink && !editor) {
    return (
      <div className="space-y-6 max-w-3xl">
        {backButton}
        {loadError
          ? <p role="alert" className="text-sm text-rose-400">{loadError}</p>
          : <Loader2 aria-label="Загружаем задание" className="mx-auto w-8 h-8 text-blue-400 animate-spin" />}
      </div>
    );
  }

  if (editor) {
    const previewBlocks: HomeworkPageBlock[] = editor.blocks.map((b, i) => ({
      id: b.id,
      page_id: editor.id ?? '',
      block_type: b.block_type,
      sort_order: i,
      content: b.content,
      created_at: '',
    }));

    const messageLine = message && (
      <p className={`text-sm ${message.includes('Не') || message.includes('не настроены') ? 'text-rose-400' : 'text-emerald-400'}`}>
        {message}
      </p>
    );

    if (pageView) {
      return (
        <div className="space-y-6 max-w-3xl">
          {backButton}
          <AdminPageViewBar
            published={editor.is_published}
            dirty={editorSnapshot(editor) !== savedSnapshot}
            saving={saving}
            onEdit={() => {
              setPageView(false);
              scrollToTop();
            }}
            onPublish={() => { void persist(true); }}
            onSave={() => { void persist(false); }}
          />
          {messageLine}
          <HomeworkPageStudentPreview
            title={editor.title}
            dueAt={editor.due_at ? schoolInputToIso(editor.due_at) : null}
            blocks={previewBlocks}
            preview
          />
        </div>
      );
    }

    return (
      <div className="space-y-6 max-w-3xl">
        {backButton}

        <div className="flex flex-wrap items-start justify-between gap-3">
          <div>
            <h2 className="text-xl font-bold text-white mb-1">
              {editor.id ? 'Редактирование' : 'Новое задание'}
            </h2>
            <p className="text-slate-400 text-sm">
              {editor.is_published ? 'Опубликовано — сохранение сразу видно ученикам' : 'Черновик — ученики не видят'}
            </p>
          </div>
          <button
            type="button"
            onClick={() => {
              setPageView(true);
              scrollToTop();
            }}
            className="inline-flex items-center gap-2 px-3 py-2 rounded-xl text-sm font-medium border transition-colors bg-white/5 text-slate-300 border-white/10 hover:text-white"
          >
            <Eye className="w-4 h-4" />
            Как видят ученики
          </button>
        </div>

            <div className="space-y-4 bg-slate-900/60 border border-white/5 rounded-2xl p-4 sm:p-5">
              <label className="block space-y-1.5">
                <span className="text-xs text-slate-500">Название</span>
                <input
                  value={editor.title}
                  onChange={(e) => setEditor({ ...editor, title: e.target.value })}
                  className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm"
                  placeholder="Например: ДЗ 1 — Базовые кубиты"
                />
              </label>
              <div className="space-y-1.5">
                <span className="block text-xs text-slate-500">Срок сдачи (необязательно)</span>
                <FormDatetime
                  value={editor.due_at}
                  onChange={(due_at) => setEditor({ ...editor, due_at })}
                  defaultTime={DUE_TIME}
                  timeSuggestions={DUE_TIME_SUGGESTIONS}
                  presets={DUE_PRESETS}
                  clearLabel="Без срока"
                  warnPast={!editor.id}
                  className="max-w-xl"
                />
                <p className="text-[11px] text-slate-600">
                  Со сроком задание само появится в расписании — у учеников после публикации.
                </p>
              </div>
              <div className="block space-y-1.5">
                <span className="text-xs text-slate-500">Кому задано</span>
                <GroupMultiSelect
                  groups={groups}
                  value={editor.group_ids}
                  onChange={(group_ids) => setEditor({ ...editor, group_ids })}
                />
                <p className="text-[11px] text-slate-600">Задание, его срок и проверка — только для этих групп</p>
              </div>
              <label className="block space-y-1.5">
                <span className="block text-xs text-slate-500">Максимальный балл</span>
                <input
                  type="text"
                  inputMode="decimal"
                  value={editor.max_score}
                  onChange={(e) => {
                    const next = e.target.value.replace(',', '.');
                    if (next === '' || /^\d{0,4}(\.\d{0,2})?$/.test(next)) {
                      setEditor({ ...editor, max_score: next });
                    }
                  }}
                  className="w-full max-w-xs px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm"
                  placeholder="10"
                />
                <p className="text-[11px] text-slate-600">Можно дробное значение, например 10 или 25. Средний балл считается по сумме.</p>
              </label>
            </div>

            <div className="space-y-4">
              <div className="flex flex-wrap items-center justify-between gap-3">
                <h3 className="text-sm font-semibold text-white">Блоки задания</h3>
                <div className="flex flex-wrap gap-2">
                  {HOMEWORK_CONTENT_BLOCK_TYPES.map((type) => (
                    <button
                      key={type}
                      type="button"
                      onClick={() => addBlock(type)}
                      className="text-xs px-2.5 py-1.5 rounded-lg bg-white/5 hover:bg-white/10 text-slate-300 border border-white/10"
                    >
                      + {HOMEWORK_BLOCK_LABELS[type]}
                    </button>
                  ))}
                </div>
              </div>

              <div className="flex flex-wrap items-center justify-between gap-3">
                <h3 className="text-sm font-semibold text-white">Сдача ответов</h3>
                <div className="flex flex-wrap gap-2">
                  {HOMEWORK_SUBMISSION_BLOCK_TYPES.map((type) => (
                    <button
                      key={type}
                      type="button"
                      onClick={() => addBlock(type)}
                      className="text-xs px-2.5 py-1.5 rounded-lg bg-violet-500/10 hover:bg-violet-500/20 text-violet-200 border border-violet-500/20"
                    >
                      + {HOMEWORK_BLOCK_LABELS[type]}
                    </button>
                  ))}
                </div>
              </div>

              {editor.blocks.length === 0 ? (
                <p className="text-sm text-slate-500 py-8 text-center border border-dashed border-white/10 rounded-xl">
                  Пусто — добавьте файлы задания или текст кнопками выше
                </p>
              ) : (
                editor.blocks.map((block, index) => (
                  <BlockEditor
                    key={block.id}
                    block={block}
                    index={index}
                    total={editor.blocks.length}
                    onMove={moveBlock}
                    onRemove={() => { void removeBlock(block.id); }}
                    onContentChange={(patch) => updateBlockContent(block.id, patch)}
                  />
                ))
              )}
            </div>

        {messageLine}

        <div className="flex flex-wrap gap-2 pt-2">
          <button
            type="button"
            disabled={saving}
            onClick={() => persist(false)}
            className="px-4 py-2.5 rounded-xl bg-white/5 hover:bg-white/10 text-white text-sm font-medium disabled:opacity-50"
          >
            {saving ? <Loader2 className="w-4 h-4 animate-spin" /> : 'Сохранить'}
          </button>
          <button
            type="button"
            disabled={saving}
            onClick={() => persist(true)}
            className="px-4 py-2.5 rounded-xl bg-blue-600 hover:bg-blue-500 text-white text-sm font-medium disabled:opacity-50"
          >
            Сохранить и опубликовать
          </button>
          {editor.is_published && editor.id && (
            <button
              type="button"
              disabled={saving}
              onClick={unpublish}
              className="px-4 py-2.5 rounded-xl bg-amber-500/10 hover:bg-amber-500/20 text-amber-300 text-sm font-medium border border-amber-500/20 disabled:opacity-50"
            >
              Снять с публикации
            </button>
          )}
          {editor.id && (
            <button
              type="button"
              disabled={saving}
              onClick={deletePage}
              className="px-4 py-2.5 rounded-xl bg-rose-500/10 hover:bg-rose-500/20 text-rose-300 text-sm font-medium border border-rose-500/20 disabled:opacity-50 ml-auto"
            >
              <Trash2 className="w-4 h-4 inline mr-1.5 -mt-0.5" />
              Удалить
            </button>
          )}
        </div>
      </div>
    );
  }

  return (
    <div className="space-y-6 max-w-4xl">
      <p className="text-slate-400 text-sm">
        Файлы с задачами, срок и, если нужно, сдача через форму, контест или чат группы. Оценки — во вкладке «Проверка».
      </p>

      {loadError && (
        <p className="text-sm text-rose-400 bg-rose-500/10 border border-rose-500/20 rounded-xl px-4 py-3">
          {loadError}
        </p>
      )}

      <button
        type="button"
        onClick={openCreate}
        className="w-full sm:w-auto inline-flex items-center justify-center gap-2 px-4 py-2.5 rounded-xl bg-blue-600 hover:bg-blue-500 text-white text-sm font-medium"
      >
        <Plus className="w-4 h-4" />
        Создать задание
      </button>

      {loading ? (
        <div className="flex justify-center py-16">
          <Loader2 className="w-8 h-8 text-blue-400 animate-spin" />
        </div>
      ) : loadError ? null : pages.length === 0 ? (
        <p className="text-center py-12 text-slate-500 border border-white/5 rounded-2xl">
          Заданий пока нет
        </p>
      ) : (
        <div className="space-y-3">
          {pages.length > 5 && (
            <ListSearchBar
              value={query}
              onChange={setQuery}
              placeholder="Поиск по названию…"
              shownCount={visiblePages.length}
              totalCount={pages.length}
            />
          )}
          {visiblePages.length === 0 && (
            <p className="text-center py-12 text-slate-500 border border-white/5 rounded-2xl">
              Ничего не найдено по запросу
            </p>
          )}
          {visiblePages.map((page) => (
            <HomeworkPageCard
              key={page.id}
              page={page}
              onClick={() => openEdit(page.id)}
              onTogglePublish={() => { void togglePublishFromList(page); }}
              onDelete={() => { void deleteFromList(page); }}
              actionBusy={listActionId === page.id}
            />
          ))}
        </div>
      )}
    </div>
  );
}

function BlockEditor({
  block,
  index,
  total,
  onMove,
  onRemove,
  onContentChange,
}: {
  block: EditorBlock;
  index: number;
  total: number;
  onMove: (index: number, dir: -1 | 1) => void;
  onRemove: () => void;
  onContentChange: (patch: Partial<HomeworkBlockContent>) => void;
}) {
  return (
    <div className="bg-slate-900/60 border border-white/5 rounded-2xl p-4 space-y-3">
      <div className="flex items-center justify-between gap-2">
        <span className="text-xs font-semibold text-slate-400 uppercase tracking-wider">
          {HOMEWORK_BLOCK_LABELS[block.block_type]}
        </span>
        <div className="flex items-center gap-1">
          <button type="button" onClick={() => onMove(index, -1)} disabled={index === 0} className="p-3 sm:p-1.5 rounded-lg hover:bg-white/5 text-slate-500 disabled:opacity-30" title="Выше" aria-label="Переместить блок выше">
            <ArrowUp className="w-3.5 h-3.5" />
          </button>
          <button type="button" onClick={() => onMove(index, 1)} disabled={index === total - 1} className="p-3 sm:p-1.5 rounded-lg hover:bg-white/5 text-slate-500 disabled:opacity-30" title="Ниже" aria-label="Переместить блок ниже">
            <ArrowDown className="w-3.5 h-3.5" />
          </button>
          <button type="button" onClick={onRemove} className="ml-3 sm:ml-0 p-3 sm:p-1.5 rounded-lg hover:bg-rose-500/10 text-slate-500 hover:text-rose-300" title="Удалить блок" aria-label="Удалить блок">
            <Trash2 className="w-3.5 h-3.5" />
          </button>
        </div>
      </div>

      {block.block_type === 'text' && (
        <MarkdownEditor
          value={block.content.body ?? ''}
          onChange={(body) => onContentChange({ body })}
          preparePreview={normalizeHomeworkMarkdown}
          placeholder={'## Задача 1\n\nДокажите, что $|0\\rangle$ и $|1\\rangle$ ортогональны.'}
        />
      )}

      {block.block_type === 'image' && (
        <div className="space-y-2">
          <ImageSourceInput
            value={block.content.url ?? ''}
            onChange={(url) => onContentChange({ url })}
            placeholder="URL или загрузите файл"
            previewClassName="max-w-full rounded-xl border border-white/10"
          />
          <input
            value={block.content.caption ?? ''}
            onChange={(e) => onContentChange({ caption: e.target.value })}
            placeholder="Подпись (необязательно)"
            className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm"
          />
          {!block.content.url?.trim() && <BlockPlaceholder variant="image" />}
        </div>
      )}

      {block.block_type === 'document' && (
        <DocumentFilesEditor
          files={block.content.files ?? []}
          onChange={(files) => onContentChange({ files })}
        />
      )}

      {block.block_type === 'video' && (
        <div className="space-y-3">
          <input
            value={block.content.url ?? ''}
            onChange={(e) => onContentChange({ url: e.target.value })}
            placeholder="Ссылка или код встраивания: YouTube, Rutube, VK Видео…"
            className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm"
          />
          {block.content.url?.trim() ? (
            <VideoEmbed url={block.content.url} />
          ) : (
            <BlockPlaceholder variant="video" />
          )}
        </div>
      )}

      {block.block_type === 'yandex_form' && (
        <div className="space-y-3">
          <input
            value={block.content.form_id ?? ''}
            onChange={(e) => onContentChange({ form_id: e.target.value })}
            placeholder={YANDEX_FORM_INPUT_PLACEHOLDER}
            className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm"
          />
          {parseYandexFormId(block.content.form_id ?? '') ? (
            <YandexFormEmbed formId={parseYandexFormId(block.content.form_id ?? '')!} />
          ) : (
            <BlockPlaceholder variant="yandex_form" />
          )}
        </div>
      )}

      {block.block_type === 'contest' && (
        <div className="space-y-3">
          <input
            value={block.content.url ?? ''}
            onChange={(e) => onContentChange({ url: e.target.value })}
            placeholder="https://contest.yandex.ru/…"
            className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm"
          />
          {(() => {
            const url = block.content.url ?? '';
            const hasContest = isContestLink(url);
            return hasContest ? (
              <ContestLinkCard url={url} title="Задачи в Яндекс.Контесте" />
            ) : (
              <BlockPlaceholder variant="contest" />
            );
          })()}
        </div>
      )}

      {block.block_type === 'chat' && (
        <div className="space-y-3">
          <p className="text-[11px] text-slate-500 leading-relaxed">
            Решения ученики присылают в чат группы, оценки вы ставите во вкладке «Проверка». Отмечаться
            на сайте ученику не обязательно — оценку можно поставить любому, кому задано.
          </p>
          <input
            value={block.content.url ?? ''}
            onChange={(e) => onContentChange({ url: e.target.value })}
            placeholder="Ссылка на чат (необязательно)"
            className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm"
          />
          <textarea
            value={block.content.body ?? ''}
            onChange={(e) => onContentChange({ body: e.target.value })}
            rows={2}
            placeholder="Подсказка ученикам (необязательно): например, «фото решения одним сообщением до пятницы»"
            className="w-full px-3 py-2 rounded-xl bg-slate-950 border border-white/10 text-white text-sm resize-y min-h-[3.5rem]"
          />
          <HomeworkChatCard body={block.content.body} url={block.content.url} />
        </div>
      )}
    </div>
  );
}
