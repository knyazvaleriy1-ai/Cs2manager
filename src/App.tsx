import { useState } from 'react';
import type { Database, GameState } from './types';
import Splash from './components/Splash';
import MainMenu from './components/MainMenu';
import DbSelect from './components/DbSelect';
import QuickMatch from './components/QuickMatch';
import LoadGame from './components/LoadGame';
import Hub from './components/Hub';
import TournamentView from './components/TournamentView';
import { newGameState, readSave, writeSave } from './save/saves';
import { sortByFmp } from './data/db';

type Screen = 'splash' | 'menu' | 'dbselect' | 'teamselect' | 'load' | 'quick' | 'hub' | 'tournaments';

export default function App() {
  const [screen, setScreen] = useState<Screen>('splash');
  const [pendingDb, setPendingDb] = useState<Database | null>(null);
  const [game, setGame] = useState<GameState | null>(null);
  const [, forceRender] = useState(0);
  const rerender = () => forceRender((x) => x + 1);

  const startGame = async (db: Database, teamId: string | null, saveName: string) => {
    const g = newGameState(db, saveName, teamId);
    if (teamId) {
      const t = g.db.teams.find((x) => x.id === teamId);
      if (t) t.isUserTeam = true;
    }
    await writeSave(saveName, g);
    setGame(g);
    setScreen('hub');
  };

  const loadByName = async (name: string) => {
    setGame(await readSave(name));
    setScreen('hub');
  };

  switch (screen) {
    case 'splash':
      return <Splash onDone={() => setScreen('menu')} />;
    case 'menu':
      return (
        <MainMenu
          onContinue={(name) => void loadByName(name)}
          onNewGame={() => setScreen('dbselect')}
          onLoad={() => setScreen('load')}
          onQuickMatch={() => setScreen('quick')}
        />
      );
    case 'dbselect':
      return (
        <DbSelect
          onReady={(db) => { setPendingDb(db); setScreen('teamselect'); }}
          onBack={() => setScreen('menu')}
        />
      );
    case 'teamselect':
      return pendingDb ? (
        <TeamSelect
          db={pendingDb}
          onStart={(teamId, saveName) => void startGame(pendingDb, teamId, saveName)}
          onBack={() => setScreen('dbselect')}
        />
      ) : null;
    case 'load':
      return <LoadGame onLoaded={(g) => { setGame(g); setScreen('hub'); }} onBack={() => setScreen('menu')} />;
    case 'quick':
      return <QuickMatch onBack={() => setScreen('menu')} />;
    case 'hub':
      return game ? (
        <Hub
          game={game}
          onOpenTournaments={() => setScreen('tournaments')}
          onExitToMenu={() => setScreen('menu')}
          onGameChanged={rerender}
        />
      ) : null;
    case 'tournaments':
      return game ? (
        <TournamentView game={game} onGameChanged={rerender} onBack={() => setScreen('hub')} />
      ) : null;
  }
}

function TeamSelect({ db, onStart, onBack }: {
  db: Database;
  onStart: (teamId: string | null, saveName: string) => void;
  onBack: () => void;
}) {
  const teams = sortByFmp(db.teams);
  const preselect = db.teams.find((t) => t.isUserTeam)?.id ?? teams[0].id;
  const [teamId, setTeamId] = useState<string>(preselect);
  const [saveName, setSaveName] = useState('Карьера ' + new Date().toLocaleDateString('ru-RU'));

  return (
    <div className="screen">
      <div className="page fade-in">
        <div className="page-title">Выбор команды <small>{db.label}{db.author ? ` · ${db.author}` : ''}</small></div>
        <div className="panel">
          <div className="row">
            <label className="fld grow">Название сохранения
              <input value={saveName} onChange={(e) => setSaveName(e.target.value)} />
            </label>
          </div>
        </div>
        <div className="panel scroll">
          <table className="tbl">
            <thead><tr><th></th><th>#</th><th>Команда</th><th>FMP</th><th>Бюджет</th><th>Репутация</th><th>Ср. рейтинг</th></tr></thead>
            <tbody>
              {teams.map((t, i) => (
                <tr key={t.id} onClick={() => setTeamId(t.id)} style={{ cursor: 'pointer', background: t.id === teamId ? 'rgba(139,92,246,0.15)' : undefined }}>
                  <td>{t.id === teamId ? '●' : '○'}</td>
                  <td>{i + 1}</td>
                  <td style={{ color: t.color, fontWeight: 600 }}>{t.name} [{t.tag}]{t.isGenerated ? <span className="muted"> · авто</span> : ''}</td>
                  <td>{t.fmpPoints}</td>
                  <td>${(t.budget / 1000).toFixed(0)}K</td>
                  <td>{t.reputation}/200</td>
                  <td>{Math.round(t.players.reduce((s, p) => s + p.rating, 0) / t.players.length)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
        <div className="row">
          <button className="btn" onClick={onBack}>← Назад</button>
          <div className="grow" />
          <button className="btn" onClick={() => onStart(null, saveName)}>Наблюдатель (без команды)</button>
          <button className="btn primary" onClick={() => onStart(teamId, saveName)}>Начать карьеру →</button>
        </div>
      </div>
    </div>
  );
}
