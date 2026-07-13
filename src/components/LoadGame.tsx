import { useEffect, useState } from 'react';
import { deleteSave, listSaves, readSave } from '../save/saves';
import type { GameState } from '../types';

interface Props {
  onLoaded: (game: GameState) => void;
  onBack: () => void;
}

export default function LoadGame({ onLoaded, onBack }: Props) {
  const [saves, setSaves] = useState<{ name: string; mtime: number; size: number }[]>([]);
  const refresh = () => void listSaves().then(setSaves);
  useEffect(refresh, []);

  return (
    <div className="screen">
      <div className="page fade-in">
        <div className="page-title">Загрузить игру <small>файлы .cs2save в папке игры</small></div>
        <div className="panel scroll">
          {saves.length === 0 && <p className="muted">Сохранений пока нет.</p>}
          <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
            {saves.map((s) => (
              <div className="row" key={s.name} style={{ background: 'var(--bg2)', borderRadius: 10, padding: '10px 16px' }}>
                <div className="grow">
                  <b>{s.name}</b>
                  <div className="muted">
                    {s.mtime ? new Date(s.mtime).toLocaleString('ru-RU') : ''} · {(s.size / 1024).toFixed(0)} КБ
                  </div>
                </div>
                <button className="btn small primary" onClick={async () => onLoaded(await readSave(s.name))}>Загрузить</button>
                <button className="btn small danger" onClick={async () => { await deleteSave(s.name); refresh(); }}>Удалить</button>
              </div>
            ))}
          </div>
        </div>
        <div className="row"><button className="btn" onClick={onBack}>← Назад</button></div>
      </div>
    </div>
  );
}
