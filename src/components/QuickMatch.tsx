import { useMemo, useState } from 'react';
import type { Database, MatchResult, MapName } from '../types';
import { buildDatabase, sortByFmp } from '../data/db';
import { simulateMatch } from '../engine/match';
import { START_POOL_WEIGHTS } from '../engine/maps';
import MatchViewer from './MatchViewer';

export default function QuickMatch({ onBack }: { onBack: () => void }) {
  const db: Database = useMemo(() => buildDatabase('classic', 24), []);
  const teams = useMemo(() => sortByFmp(db.teams), [db]);
  const [aId, setAId] = useState(teams[0].id);
  const [bId, setBId] = useState(teams[1].id);
  const [format, setFormat] = useState<'BO1' | 'BO3' | 'BO5'>('BO3');
  const [result, setResult] = useState<MatchResult | null>(null);

  const pool = Object.keys(START_POOL_WEIGHTS) as MapName[];
  const teamA = teams.find((t) => t.id === aId)!;
  const teamB = teams.find((t) => t.id === bId)!;

  const play = () => {
    if (aId === bId) return;
    setResult(simulateMatch(teamA, teamB, format, pool));
  };

  return (
    <div className="screen">
      <div className="page fade-in">
        <div className="page-title">Быстрый матч <small>Classic DB · без сохранения</small></div>
        <div className="panel">
          <div className="row" style={{ flexWrap: 'wrap' }}>
            <label className="fld">Команда 1
              <select value={aId} onChange={(e) => setAId(e.target.value)}>
                {teams.map((t) => <option key={t.id} value={t.id}>{t.name} ({t.fmpPoints} FMP)</option>)}
              </select>
            </label>
            <label className="fld">Команда 2
              <select value={bId} onChange={(e) => setBId(e.target.value)}>
                {teams.map((t) => <option key={t.id} value={t.id}>{t.name} ({t.fmpPoints} FMP)</option>)}
              </select>
            </label>
            <label className="fld">Формат
              <select value={format} onChange={(e) => setFormat(e.target.value as 'BO1' | 'BO3' | 'BO5')}>
                <option>BO1</option><option>BO3</option><option>BO5</option>
              </select>
            </label>
            <div className="grow" />
            <button className="btn primary" disabled={aId === bId} onClick={play}>▶ Сыграть матч</button>
          </div>
        </div>

        <div className="grid2">
          {[teamA, teamB].map((t) => (
            <div className="panel" key={t.id}>
              <div className="row" style={{ justifyContent: 'space-between', marginBottom: 8 }}>
                <h3 style={{ color: t.color }}>{t.name} <span className="muted">[{t.tag}]</span></h3>
                <span className="pill">{t.fmpPoints} FMP</span>
              </div>
              <table className="tbl">
                <thead><tr><th>Игрок</th><th>Роль</th><th>Возраст</th><th>Рейтинг</th></tr></thead>
                <tbody>
                  {t.players.map((p) => (
                    <tr key={p.id}>
                      <td>{p.nick} <span className="muted">({p.country})</span></td>
                      <td>{p.role}{p.leadership ? ` · L${p.leadership}` : ''}</td>
                      <td>{p.age}</td>
                      <td style={{ fontWeight: 700, color: 'var(--accent2)' }}>{p.rating}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
              <div className="muted" style={{ marginTop: 8 }}>
                Best map: {t.bestMap.replace('de_', '')} · Permban: {t.permban.replace('de_', '')} · Тренер: {t.coach?.nick ?? '—'} ({t.coach?.rating ?? '—'})
              </div>
            </div>
          ))}
        </div>

        <div className="row">
          <button className="btn" onClick={onBack}>← В меню</button>
        </div>
      </div>

      {result && <MatchViewer result={result} teamA={teamA} teamB={teamB} onClose={() => setResult(null)} />}
    </div>
  );
}
