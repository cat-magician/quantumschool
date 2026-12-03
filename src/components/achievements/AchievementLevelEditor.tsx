import { useEffect, useState } from 'react';
import AchievementImagePicker from './AchievementImagePicker';
import { achievementImageSrc, type AchievementUnlock } from '../../lib/achievementUtils';
import type { AchievementLevel } from '../../lib/types';

export type LevelDraft = AchievementLevel & { file?: File };
const inputClass = 'w-full rounded-lg border border-white/10 bg-slate-950 px-3 py-2 text-sm text-white';

function usePreview(level?: LevelDraft) {
  const file = level?.file;
  const [url, setUrl] = useState('');
  useEffect(() => {
    if (!file) return;
    const src = URL.createObjectURL(file);
    setUrl(src);
    return () => URL.revokeObjectURL(src);
  }, [file]);
  return file ? url : achievementImageSrc(level?.image_url);
}

function LevelRow({ level, number, previous, baseImage, removable, update, remove, preview }: {
  level: LevelDraft; number: number; previous?: LevelDraft; baseImage: string | null;
  removable: boolean; update: (level: LevelDraft) => void; remove: () => void;
  preview: (item: AchievementUnlock) => void;
}) {
  const image = usePreview(level);
  const previousImage = usePreview(previous);
  const [error, setError] = useState('');
  return <section className="space-y-3 rounded-xl border border-violet-400/20 bg-violet-500/5 p-3">
    <div className="flex items-center justify-between"><h4 className="font-semibold text-violet-200">Уровень {number}</h4>
      {removable && <button type="button" className="text-xs text-slate-400" onClick={remove}>Убрать уровень</button>}
    </div>
    <label className="block text-xs text-slate-300">Название уровня
      <input className={inputClass} value={level.title} maxLength={120} onChange={(e) => update({ ...level, title: e.target.value })} />
    </label>
    <label className="block space-y-1 text-sm text-slate-300"><span>Описание уровня {number}</span>
      <textarea className={inputClass} rows={3} maxLength={600} value={level.description ?? ''} onChange={(e) => update({ ...level, description: e.target.value })} />
    </label>
    <label className="block text-xs text-slate-300">Сколько копий уровня {number - 1} объединить в одну
      <input className={inputClass} type="number" min={2} max={999999} step={1} inputMode="numeric" value={level.threshold || ''} onChange={(e) => update({ ...level, threshold: Number(e.target.value) })} />
    </label>
    <AchievementImagePicker label={`Картинка уровня ${number}`} imageSrc={image} file={level.file}
      onPick={(file) => update({ ...level, file })} onError={(message) => setError(message ?? '')} />
    {error && <p role="alert" className="text-xs text-rose-300">{error}</p>}
    {image && <button type="button" className="inline-flex min-h-11 items-center rounded-xl border border-white/10 px-4 text-sm text-violet-200 hover:bg-white/5" disabled={level.threshold < 2}
        onClick={() => preview({ id: crypto.randomUUID(), code: null, level: number, title: level.title,
          description: level.description ?? '', imageSrc: image, merge: { threshold: level.threshold, sourceImage: previous ? previousImage : baseImage } })}>
        Посмотреть объединение
      </button>}
  </section>;
}

export default function AchievementLevelEditor({ levels, minimumLevelCount, baseImage, change, preview }: {
  levels: LevelDraft[]; minimumLevelCount: number; baseImage: string | null;
  change: (levels: LevelDraft[]) => void; preview: (item: AchievementUnlock) => void;
}) {
  return <div className="space-y-3">
    <p className="text-xs text-slate-400">Каждая выдача добавляет копии первого уровня. Собранные копии обмениваются автоматически.</p>
    {minimumLevelCount > 0 && <p className="text-xs text-slate-400">После сохранения нового порога уровни пересчитаются у всех получателей этой награды.</p>}
    {levels.map((level, index) => <LevelRow key={index} level={level} number={index + 2}
      previous={levels[index - 1]} baseImage={baseImage}
      removable={index === levels.length - 1 && index >= minimumLevelCount} preview={preview}
      update={(next) => change(levels.map((entry, i) => i === index ? next : entry))}
      remove={() => change(levels.slice(0, -1))} />)}
    <button className="text-sm text-violet-300" type="button" onClick={() => change([...levels,
      { title: `Уровень ${levels.length + 2}`, threshold: 3, image_url: '', description: '' }])}>+ Добавить уровень</button>
  </div>;
}
