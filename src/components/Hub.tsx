import { useState } from 'react';
import type { GameState } from '../types';
import { MONTH_NAMES_RU } from '../types';
import { worldRank } from '../data/db';
import { monthlyTick, newYearTick } from '../engine/progression';
import { writeSave } from '../save/saves';

interface Props {
  game: GameState;
  onOpenTournaments: () => void;
  onExitToMenu: () => void;
  onGameChanged: () => void;
}

/** Хаб карьеры (облегчённый — полная карьера будет позже): дата, команда, новости, сейвы. */
export default function Hub({ game, onOpenTournaments, onExitToMenu, onGameChanged }: Props) {
  const [saveMsg, setSaveMsg] = useState('');
  const team = game.db.teams.find((t) => t.id === game.userTeamId);

  const advanceMonth = () => {
    const d = game.date;
    d.month++;
    if (d.month > 12) {
      d.month = 1;
      d.year++;
      // 1 января: возраст +1, годовые лимиты прокачки обнуляются
      for (const t of game.db.teams) {
        for (const p of t.players) newYearTick(p);
        if (t.coach) newYearTick(t.coach);
      }
    }
    d.day = 1;
    // 1-го числа каждого месяца: 20% шанс изменения рейтинга по возрастной таблице
    for (const t of game.db.teams) {
      for (const p of t.players) monthlyTick(p, Math.random);
    }
    // Зарплаты
    for (const t of game.db.teams) {
      const payroll = t.players.reduce((s, p) => s + p.salaryMonthly, 0) + (t.coach?.salaryMonthly ?? 0);
      t.budget = Math.max(0, t.budget - payroll);
    }
    onGameChanged();
  };

  const save = async () => {
    await writeSave(game.saveName, game);
    setSaveMsg(`Сохранено: ${game.saveName}`);
    setTimeout(() => setSaveMsg(''), 2500);
  };

  return (
    <div className="screen">
      <div className="page fade-in">
        <div className="row">
          <div className="page-title">
            {game.date.day} {MONTH_NAMES_RU[game.date.month - 1]} {game.date.year}
            <small>{game.db.label}{game.db.author ? ` · ${game.db.author}` : ''}</small>
          </div>
          <div className="grow" />
          <button className="btn small" onClick={advanceMonth}>⏭ Следующий месяц</button>
          <button className="btn small" onClick={onOpenTournaments}>🏆 Турниры</button>
          <button className="btn small" onClick={save}>💾 Сохранить</button>
          <button className="btn small danger" onClick={onExitToMenu}>В меню</button>
        </div>
        {saveMsg && <span className="pill ok">{saveMsg}</span>}

        <div className="grid2 scroll">
          <div style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
            {team ? (
              <div className="panel">
                <div className="row" style={{ justifyContent: 'space-between', marginBottom: 8 }}>
                  <h3 style={{ color: team.color }}>{team.name} [{team.tag}]</h3>
                  <span className="pill gold">#{worldRank(game.db.teams, team.id)} в мире · {team.fmpPoints} FMP</span>
                </div>
                <div className="row" style={{ marginBottom: 10, flexWrap: 'wrap' }}>
                  <span className="pill">Бюджет ${team.budget.toLocaleString()}</span>
                  <span className="pill">Репутация {team.reputation}/200</span>
                  <span className="pill">Best: {team.bestMap.replace('de_', '')}</span>
                  <span className="pill red">Permban: {team.permban.replace('de_', '')}</span>
                </div>
                <table className="tbl">
                  <thead><tr><th>Игрок</th><th>Роль</th><th>Возраст</th><th>Рейтинг</th><th>POT</th><th>Контракт</th><th>Зарплата</th></tr></thead>
                  <tbody>
                    {[...team.players, ...(team.coach ? [team.coach] : [])].map((p) => (
                      <tr key={p.id}>
                        <td>{p.nick} <span className="muted">({p.country})</span></td>
                        <td>{p.role}{p.leadership ? ` · L${p.leadership}/10` : ''}</td>
                        <td>{p.age}</td>
                        <td style={{ fontWeight: 700, color: 'var(--accent2)' }}>{p.rating}</td>
                        <td className="muted">{p.potential}</td>
                        <td className="muted">до {String(p.contractUntil.month).padStart(2, '0')}.{p.contractUntil.year}</td>
                        <td className="muted">${(p.salaryMonthly / 1000).toFixed(0)}K/мес</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
            ) : (
              <div className="panel">
                <h3>Режим наблюдателя</h3>
                <p className="muted">Вы не управляете командой — симулируйте турниры и следите за миром.</p>
              </div>
            )}
            <div className="panel">
              <h3 style={{ marginBottom: 8 }}>Активный маппул</h3>
              <div className="row" style={{ flexWrap: 'wrap' }}>
                {game.mapPool.map((m) => (
                  <span key={m} className="pill">{m.replace('de_', '')} · снятие {game.mapPoolWeights[m]}%</span>
                ))}
              </div>
              <p className="muted" style={{ marginTop: 8 }}>
                Запас: {Object.entries(game.reserveWeights).map(([m, w]) => `${m.replace('de_', '')} (${w}%)`).join(', ')}.
                Ротация — через 2 недели после каждого мейджора (шанс 80%).
              </p>
            </div>
          </div>

          <div className="panel" style={{ overflowY: 'auto' }}>
            <h3 style={{ marginBottom: 10 }}>Входящие / Новости</h3>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 10 }}>
              {game.news.map((n, i) => (
                <div className="news-item" key={i}>
                  <h4>{n.title}</h4>
                  <p>{n.body}</p>
                  <span className="muted" style={{ fontSize: 11 }}>{n.date}</span>
                </div>
              ))}
            </div>
          </div>
        </div>
      </div>
    </div>
  );
}
