import { useState } from 'react';
import type { Database, MapName, Player, Team } from '../types';
import { buildDatabase } from '../data/db';

const MAPS: MapName[] = ['de_mirage', 'de_dust2', 'de_nuke', 'de_anubis', 'de_ancient', 'de_overpass', 'de_inferno'];
const ROLES: Player['role'][] = ['Sniper', 'IGL', 'Entry', 'Lurker', 'Support'];

interface Props {
  onDone: (db: Database) => void;
  onBack: () => void;
}

/** Создание своей базы данных: команда, игроки, бюджет, репутация и т.д.
 *  Создаётся поверх Classic-мира, ваша команда добавляется в него. */
export default function CreateDb({ onDone, onBack }: Props) {
  const [name, setName] = useState('My Team');
  const [tag, setTag] = useState('MYTM');
  const [budget, setBudget] = useState(500_000);
  const [reputation, setReputation] = useState(100);
  const [bestMap, setBestMap] = useState<MapName>('de_mirage');
  const [permban, setPermban] = useState<MapName>('de_ancient');
  const [players, setPlayers] = useState(
    ROLES.map((role, i) => ({
      nick: `Player${i + 1}`, realName: '', country: 'EU', age: 21,
      rating: 70, potential: 80, role, leadership: role === 'IGL' ? 7 : 0, salary: 10000,
    })),
  );

  const upd = (i: number, field: string, value: string | number) =>
    setPlayers((ps) => ps.map((p, j) => (j === i ? { ...p, [field]: value } : p)));

  const clamp = (v: number, lo: number, hi: number) => Math.max(lo, Math.min(hi, v));

  const create = () => {
    const db = buildDatabase('classic');
    db.id = 'custom';
    db.label = 'Custom DB';
    const team: Team = {
      id: 'user_custom',
      name: name.trim() || 'My Team',
      tag: (tag.trim() || 'MYTM').toUpperCase().slice(0, 4),
      color: '#8b5cf6',
      budget,
      reputation: clamp(reputation, 0, 200),
      bestMap,
      permban: permban === bestMap ? MAPS.find((m) => m !== bestMap)! : permban,
      lineupType: 'Classic',
      players: players.map((p, i) => ({
        id: `custom_${i}`,
        nick: p.nick.trim() || `Player${i + 1}`,
        realName: p.realName.trim() || 'Unknown',
        country: p.country.trim().toUpperCase() || 'EU',
        age: clamp(p.age, 15, 45),
        rating: clamp(p.rating, 1, 99),
        potential: clamp(Math.max(p.potential, p.rating), 1, 99),
        role: p.role,
        leadership: p.role === 'IGL' ? clamp(p.leadership, 0, 10) : undefined,
        reputation: 50,
        salaryMonthly: Math.max(0, p.salary),
        contractUntil: { year: 2028, month: 12 },
        yearlyDelta: 0,
      })),
      mapStats: Object.fromEntries(MAPS.map((m) => [m, {
        wins: m === bestMap ? 12 : m === permban ? 3 : 8,
        losses: m === bestMap ? 4 : m === permban ? 12 : 8,
      }])),
      fmpPoints: 100,
      isUserTeam: true,
    };
    db.teams.push(team);
    onDone(db);
  };

  return (
    <div className="screen">
      <div className="page">
        <div className="page-title">Создание своей базы данных <small>ваша команда добавится в мир игры</small></div>
        <div className="scroll" style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
          <div className="panel">
            <div className="row" style={{ flexWrap: 'wrap' }}>
              <label className="fld">Название команды<input value={name} onChange={(e) => setName(e.target.value)} /></label>
              <label className="fld">Тег<input value={tag} maxLength={4} style={{ width: 80 }} onChange={(e) => setTag(e.target.value)} /></label>
              <label className="fld">Бюджет, $<input type="number" value={budget} onChange={(e) => setBudget(+e.target.value)} /></label>
              <label className="fld">Репутация (0–200)<input type="number" value={reputation} onChange={(e) => setReputation(+e.target.value)} /></label>
              <label className="fld">Лучшая карта
                <select value={bestMap} onChange={(e) => setBestMap(e.target.value as MapName)}>
                  {MAPS.map((m) => <option key={m} value={m}>{m}</option>)}
                </select>
              </label>
              <label className="fld">Пермабан
                <select value={permban} onChange={(e) => setPermban(e.target.value as MapName)}>
                  {MAPS.map((m) => <option key={m} value={m}>{m}</option>)}
                </select>
              </label>
            </div>
          </div>
          <div className="panel">
            <table className="tbl">
              <thead>
                <tr><th>Ник</th><th>Имя</th><th>Страна</th><th>Возраст</th><th>Рейтинг</th><th>Потенциал</th><th>Роль</th><th>Лидерство</th><th>Зарплата/мес</th></tr>
              </thead>
              <tbody>
                {players.map((p, i) => (
                  <tr key={i}>
                    <td><input style={{ width: 110 }} value={p.nick} onChange={(e) => upd(i, 'nick', e.target.value)} /></td>
                    <td><input style={{ width: 140 }} value={p.realName} onChange={(e) => upd(i, 'realName', e.target.value)} /></td>
                    <td><input style={{ width: 55 }} value={p.country} onChange={(e) => upd(i, 'country', e.target.value)} /></td>
                    <td><input style={{ width: 60 }} type="number" value={p.age} onChange={(e) => upd(i, 'age', +e.target.value)} /></td>
                    <td><input style={{ width: 60 }} type="number" value={p.rating} onChange={(e) => upd(i, 'rating', +e.target.value)} /></td>
                    <td><input style={{ width: 60 }} type="number" value={p.potential} onChange={(e) => upd(i, 'potential', +e.target.value)} /></td>
                    <td>
                      <select value={p.role} onChange={(e) => upd(i, 'role', e.target.value)}>
                        {ROLES.map((r) => <option key={r} value={r}>{r}</option>)}
                      </select>
                    </td>
                    <td>{p.role === 'IGL'
                      ? <input style={{ width: 55 }} type="number" value={p.leadership} onChange={(e) => upd(i, 'leadership', +e.target.value)} />
                      : <span className="muted">—</span>}</td>
                    <td><input style={{ width: 90 }} type="number" value={p.salary} onChange={(e) => upd(i, 'salary', +e.target.value)} /></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
        <div className="row">
          <button className="btn" onClick={onBack}>← Назад</button>
          <div className="grow" />
          <button className="btn primary" onClick={create}>Создать базу и начать →</button>
        </div>
      </div>
    </div>
  );
}
