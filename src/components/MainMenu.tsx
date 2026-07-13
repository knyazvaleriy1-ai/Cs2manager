import { useEffect, useState } from 'react';
import { listSaves, quitGame } from '../save/saves';

interface Props {
  onContinue: (saveName: string) => void;
  onNewGame: () => void;
  onLoad: () => void;
  onQuickMatch: () => void;
}

export default function MainMenu({ onContinue, onNewGame, onLoad, onQuickMatch }: Props) {
  const [lastSave, setLastSave] = useState<string | null>(null);
  const [saveCount, setSaveCount] = useState(0);

  useEffect(() => {
    void listSaves().then((s) => {
      setSaveCount(s.length);
      setLastSave(s[0]?.name ?? null);
    });
  }, []);

  return (
    <div className="menu">
      <div className="menu-left">
        <div>
          <div className="menu-title">CS2 <span className="y">MANAGER</span><br />2026</div>
          <div className="menu-studio">TARHUN STUDIO</div>
        </div>
        <div className="menu-buttons">
          <button className="btn" disabled={!lastSave} onClick={() => lastSave && onContinue(lastSave)}>
            ⏵ Загрузить последнее сохранение
            {lastSave && <div className="muted" style={{ marginTop: 3 }}>{lastSave}</div>}
          </button>
          <button className="btn primary" onClick={onNewGame}>★ Начать новую игру</button>
          <button className="btn" disabled={saveCount === 0} onClick={onLoad}>📂 Загрузить игру</button>
          <button className="btn" onClick={onQuickMatch}>⚡ Быстрый матч</button>
          <button className="btn danger" onClick={quitGame}>✕ Выйти из игры</button>
        </div>
        <div className="grow" />
        <div className="muted">Сохранения хранятся файлами в папке игры (saves/)</div>
      </div>
      <div className="menu-right">
        <div className="menu-decor"><span className="big-tag">CS2M</span></div>
        <div className="menu-cards">
          <div className="menu-card">
            <h4>СЕЗОН 2026</h4>
            <p>BEAST Bounty S1 стартует 13 января. 32 лучшие команды мира. Кого выберут соперником — решает посев.</p>
          </div>
          <div className="menu-card">
            <h4>МАППУЛ</h4>
            <p>7 активных карт, ротация после каждого мейджора. Cache ждёт своего часа в запасе.</p>
          </div>
          <div className="menu-card">
            <h4>FLTV RATING 3.0</h4>
            <p>Энтрифраги, клатчи и экономический контекст — каждый фраг оценён по-честному.</p>
          </div>
        </div>
        <div className="menu-version">CS2 Manager 2026 · v0.1.0 · TARHUN STUDIO</div>
      </div>
    </div>
  );
}
