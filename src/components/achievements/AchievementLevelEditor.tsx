import { useEffect, useState } from 'react';
import { CONTENT_IMAGE_ACCEPT, validateContentImageInput } from '../../lib/contentImageUtils';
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

function LevelRow({ level, number, previous, baseImage, locked, removable, update, remove, preview }: {
  level: LevelDraft; number: number; previous?: LevelDraft; baseImage: string | null;
  locked: boolean; removable: boolean; update: (level: LevelDraft) => void; remove: () => void;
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
    <label className="block text-xs text-slate-300">Сколько копий уровня {number - 1} объединить в одну
      <input className={inputClass} type="number" min={2} max={999999} disabled={locked} value={level.threshold || ''} onChange={(e) => update({ ...level, threshold: Number(e.target.value) })} />
    </label>
    <label className="block text-xs text-slate-300">Картинка уровня {number}
      <input className="block mt-1 max-w-full" type="file" accept={CONTENT_IMAGE_ACCEPT} onChange={(e) => {
        const file = e.target.files?.[0];
        e.target.value = '';
        if (!file) return;
        const message = validateContentImageInput(file);
        setError(message ?? '');
        if (!message) update({ ...level, file });
      }} />
    </label>
    {error && <p role="alert" className="text-xs text-rose-300">{error}</p>}
    {image && <div className="flex items-center gap-3"><img src={image} alt={level.title} className="w-16 h-16 object-contain" />
      <button type="button" className="text-xs text-violet-200" disabled={level.threshold < 2}
        onClick={() => preview({ id: crypto.randomUUID(), code: null, level: number, title: level.title,
          description: '', imageSrc: image, merge: { threshold: level.threshold, sourceImage: previous ? previousImage : baseImage } })}>
        Посмотреть объединение
      </button></div>}
  </section>;
}

export default function AchievementLevelEditor({ levels, lockedCount, baseImage, change, preview }: {
  levels: LevelDraft[]; lockedCount: number; baseImage: string | null;
  change: (levels: LevelDraft[]) => void; preview: (item: AchievementUnlock) => void;
}) {
  return <div className="space-y-3">
    <p className="text-xs text-slate-400">Каждая выдача добавляет копии первого уровня. Собранные копии обмениваются автоматически.</p>
    {levels.map((level, index) => <LevelRow key={index} level={level} number={index + 2}
      previous={levels[index - 1]} baseImage={baseImage} locked={index < lockedCount}
      removable={index === levels.length - 1 && index >= lockedCount} preview={preview}
      update={(next) => change(levels.map((entry, i) => i === index ? next : entry))}
      remove={() => change(levels.slice(0, -1))} />)}
    <button className="text-sm text-violet-300" type="button" onClick={() => change([...levels,
      { title: `Уровень ${levels.length + 2}`, threshold: 3, image_url: '' }])}>+ Добавить уровень</button>
  </div>;
}
