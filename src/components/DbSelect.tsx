import { useEffect, useRef, useState } from 'react';
import type { Database } from '../types';
import { buildDatabase } from '../data/db';
import { isOnline } from '../save/saves';
import CreateDb from './CreateDb';

interface Props {
  onReady: (db: Database) => void;
  onBack: () => void;
}

export default function DbSelect({ onReady, onBack }: Props) {
  const [online, setOnline] = useState<boolean | null>(null);
  const [downloading, setDownloading] = useState(false);
  const [progress, setProgress] = useState(0);
  const [creating, setCreating] = useState(false);
  const fileRef = useRef<HTMLInputElement>(null);

  useEffect(() => {
    void isOnline().then(setOnline);
  }, []);

  const chooseClassic = () => onReady(buildDatabase('classic'));

  const chooseRealistic = () => {
    if (!online || downloading) return;
    // Анимация загрузки "38 МБ" мода Realistic 2026
    setDownloading(true);
    setProgress(0);
    const started = Date.now();
    const timer = setInterval(() => {
      const p = Math.min(100, ((Date.now() - started) / 3500) * 100);
      setProgress(p);
      if (p >= 100) {
        clearInterval(timer);
        setTimeout(() => onReady(buildDatabase('realistic')), 350);
      }
    }, 60);
  };

  const loadCustom = (file: File) => {
    const reader = new FileReader();
    reader.onload = () => {
      try {
        const db = JSON.parse(String(reader.result)) as Database;
        if (!db.teams?.length) throw new Error('no teams');
        db.id = 'custom';
        onReady(db);
      } catch {
        alert('Не удалось прочитать базу данных. Ожидается JSON-файл, экспортированный из CS2 Manager 2026.');
      }
    };
    reader.readAsText(file);
  };

  if (creating) {
    return <CreateDb onDone={onReady} onBack={() => setCreating(false)} />;
  }

  return (
    <div className="screen">
      <div className="page fade-in">
        <div className="page-title">Выбор базы данных <small>новая карьера · старт 1 января 2026</small></div>
        <div className="db-cards">
          <div className="db-card" onClick={chooseClassic}>
            <span className="pill">ВСТРОЕННАЯ</span>
            <h3 style={{ marginTop: 12 }}>Classic</h3>
            <p className="muted">
              Переименованные команды, другие логотипы и никнеймы. Yellow Bees вместо жёлто-чёрных
              легенд, Zewo на снайперке. Юридически безупречно, играется так же.
            </p>
            <div className="meta"><span>Оффлайн</span><span>встроена в игру</span></div>
          </div>
          <div className={`db-card ${online === false ? 'disabled' : ''}`} onClick={chooseRealistic}>
            <span className="pill gold">МОД</span>
            <h3 style={{ marginTop: 12 }}>Realistic 2026</h3>
            <p className="muted">
              Все команды и игроки — настоящие. Vitality, ZywOo, ropz. Загружается как мод
              с серверов сообщества, нужно подключение к интернету.
            </p>
            <div className="meta">
              <span>{online === null ? 'проверка сети…' : online ? '✓ интернет доступен' : '✕ нет подключения'}</span>
              <span>38 МБ · by knyazvitaliy37</span>
            </div>
          </div>
        </div>
        <div className="row">
          <div className="panel grow">
            <h4 style={{ marginBottom: 8 }}>Своя база данных</h4>
            <p className="muted" style={{ marginBottom: 14 }}>
              Загрузите ранее созданную базу из файла или создайте новую: команда, игроки, бюджет, репутация — всё настраивается.
            </p>
            <div className="row">
              <button className="btn small" onClick={() => fileRef.current?.click()}>📁 Загрузить свою БД (JSON)</button>
              <button className="btn small" onClick={() => setCreating(true)}>✚ Создать свою БД</button>
              <input
                ref={fileRef} type="file" accept=".json,.cs2db" style={{ display: 'none' }}
                onChange={(e) => e.target.files?.[0] && loadCustom(e.target.files[0])}
              />
            </div>
          </div>
          <button className="btn" onClick={onBack}>← Назад</button>
        </div>
      </div>

      {downloading && (
        <div className="loading-overlay">
          <div className="spinner" />
          <h3>Загрузка Realistic 2026…</h3>
          <div className="dl-bar"><div style={{ width: `${progress}%` }} /></div>
          <div className="muted">{Math.round((progress / 100) * 38)} / 38 МБ · by knyazvitaliy37</div>
        </div>
      )}
    </div>
  );
}
