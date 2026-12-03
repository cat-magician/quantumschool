import { ImagePlus } from 'lucide-react';
import { CONTENT_IMAGE_ACCEPT, validateContentImageInput } from '../../lib/contentImageUtils';

type Props = {
  label: string;
  imageSrc: string | null;
  file?: File | null;
  onPick: (file: File) => void;
  onError: (message: string | null) => void;
};

export default function AchievementImagePicker({ label, imageSrc, file, onPick, onError }: Props) {
  return (
    <div className="space-y-2">
      <span className="block text-sm text-slate-300">{label}</span>
      <div className="flex flex-wrap items-center gap-3">
        {imageSrc && <img src={imageSrc} alt="" className="h-16 w-16 shrink-0 rounded-lg bg-slate-950/60 object-contain p-1" />}
        <label className="relative inline-flex min-h-11 cursor-pointer items-center justify-center gap-2 rounded-xl border border-violet-400/40 bg-violet-500/10 px-4 py-2 text-sm font-medium text-violet-100 hover:bg-violet-500/20 focus-within:ring-2 focus-within:ring-violet-300">
          <ImagePlus className="h-4 w-4" aria-hidden />
          {imageSrc || file ? 'Заменить изображение' : 'Выбрать изображение'}
          <input type="file" accept={CONTENT_IMAGE_ACCEPT} aria-label={label} className="sr-only"
            onChange={(event) => {
              const selected = event.target.files?.[0];
              event.target.value = '';
              if (!selected) return;
              const error = validateContentImageInput(selected);
              onError(error);
              if (!error) onPick(selected);
            }} />
        </label>
      </div>
      {file && <span className="block break-all text-xs text-slate-300">{file.name}</span>}
      <p className="text-xs text-slate-400">PNG, JPG, WebP или GIF · до 5 МБ</p>
    </div>
  );
}
