import { useEffect, useMemo, useState } from 'react';
import type { MatchResult, Team } from '../types';
import { MAP_LABELS } from '../engine/maps';

interface Props {
  result: MatchResult;
  teamA: Team;
  teamB: Team;
  onClose: () => void;
}

/** Просмотр матча: анимация MAP VETO → HUD в стиле турнирного оператора → карты и статистика. */
export default function MatchViewer({ result, teamA, teamB, onClose }: Props) {
  const [vetoShown, setVetoShown] = useState(0);
  const [phase, setPhase] = useState<'veto' | 'maps'>('veto');
  const [activeMap, setActiveMap] = useState(0);

  useEffect(() => {
    if (phase !== 'veto') return;
    if (vetoShown >= result.veto.length) {
      const t = setTimeout(() => setPhase('maps'), 900);
      return () => clearTimeout(t);
    }
    const t = setTimeout(() => setVetoShown((v) => v + 1), 750);
    return () => clearTimeout(t);
  }, [vetoShown, phase, result.veto.length]);

  const teams = [teamA, teamB];
  const map = result.maps[activeMap];
  const mvpOfMap = useMemo(() => {
    if (!map) return null;
    const all = [...map.playerStats[0], ...map.playerStats[1]];
    return all.reduce((b, p) => (p.fltvRating > b.fltvRating ? p : b), all[0]);
  }, [map]);

  return (
    <div className="modal-backdrop">
      <div className="modal" style={{ width: 'min(980px, 95vw)' }}>
        {phase === 'veto' && (
          <div className="veto-stage fade-in">
            <div className="row" style={{ justifyContent: 'space-between' }}>
              <h3>MAP VETO · {result.format}</h3>
              <button className="btn small" onClick={() => setPhase('maps')}>Пропустить ⏭</button>
            </div>
            {result.veto.slice(0, vetoShown).map((s, i) => (
              <div key={i} className={`veto-step ${s.action}`} style={{ animationDelay: '0s' }}>
                <span className="badge">{s.action === 'ban' ? 'BAN' : s.action === 'pick' ? 'PICK' : 'DECIDER'}</span>
                <span className="map">{MAP_LABELS[s.map]}</span>
                <span className="muted">
                  {s.team === -1 ? 'остаётся десайдером' : `${teams[s.team].name}${s.reason ? ` · ${s.reason}` : ''}`}
                </span>
              </div>
            ))}
          </div>
        )}

        {phase === 'maps' && map && (
          <div className="fade-in" style={{ display: 'flex', flexDirection: 'column', gap: 14 }}>
            <div className={`hud ${result.hudTheme}`}>
              <div className="hud-brand">{result.hudTheme} · CS2 CHAMPIONSHIP HUD</div>
              <div className="hud-top">
                <div className="hud-team">
                  <div>
                    <div className="hud-tag" style={{ color: teamA.color }}>{teamA.tag}</div>
                    <div className="hud-name">{teamA.name}</div>
                  </div>
                </div>
                <div className="hud-score">
                  <span style={{ color: result.mapScore[0] > result.mapScore[1] ? 'var(--ok)' : undefined }}>{result.mapScore[0]}</span>
                  <span className="muted" style={{ fontSize: 16 }}>:</span>
                  <span style={{ color: result.mapScore[1] > result.mapScore[0] ? 'var(--ok)' : undefined }}>{result.mapScore[1]}</span>
                </div>
                <div className="hud-team right">
                  <div>
                    <div className="hud-tag" style={{ color: teamB.color }}>{teamB.tag}</div>
                    <div className="hud-name">{teamB.name}</div>
                  </div>
                </div>
              </div>
            </div>

            <div className="row">
              {result.maps.map((m, i) => (
                <button
                  key={i}
                  className={`btn small ${i === activeMap ? 'primary' : ''}`}
                  onClick={() => setActiveMap(i)}
                >
                  {MAP_LABELS[m.map]} {m.score[0]}:{m.score[1]}{m.overtime ? ' (OT)' : ''}
                </button>
              ))}
              <div className="grow" />
              <span className="pill">{map.pickedBy === -1 ? 'DECIDER' : `PICK: ${teams[map.pickedBy].tag}`}</span>
              <span className="pill">CT старт: {teams[map.startingCT].tag}</span>
            </div>

            <div className="round-strip">
              {map.rounds.map((r) => (
                <div
                  key={r.round}
                  className={`round-dot w${r.winner}`}
                  title={`Раунд ${r.round} · ${r.buys[0]} vs ${r.buys[1]}\n${r.events.join('\n')}`}
                >
                  {r.round}
                </div>
              ))}
            </div>

            <div className="grid2">
              {[0, 1].map((side) => (
                <div key={side} className="panel" style={{ padding: 12 }}>
                  <h4 style={{ color: teams[side].color, marginBottom: 6 }}>{teams[side].name}</h4>
                  <table className="tbl">
                    <thead><tr><th>Игрок</th><th>K</th><th>D</th><th>Entry</th><th>ADR</th><th>FLTV 3.0</th></tr></thead>
                    <tbody>
                      {[...map.playerStats[side as 0 | 1]]
                        .sort((a, b) => b.fltvRating - a.fltvRating)
                        .map((p) => (
                          <tr key={p.playerId}>
                            <td>
                              {p.nick}
                              {mvpOfMap?.playerId === p.playerId && <span className="pill gold" style={{ marginLeft: 6 }}>★</span>}
                            </td>
                            <td>{p.kills}</td>
                            <td>{p.deaths}</td>
                            <td>{p.entryKills}</td>
                            <td>{(p.damage / Math.max(1, p.roundsPlayed)).toFixed(0)}</td>
                            <td style={{ color: p.fltvRating >= 1 ? 'var(--ok)' : 'var(--danger)', fontWeight: 700 }}>
                              {p.fltvRating.toFixed(2)}
                            </td>
                          </tr>
                        ))}
                    </tbody>
                  </table>
                </div>
              ))}
            </div>

            <div className="row">
              <div className="muted">
                Победитель: <b style={{ color: 'var(--ok)' }}>{teams[result.winner].name}</b> · формат {result.format}
              </div>
              <div className="grow" />
              <button className="btn primary" onClick={onClose}>Закрыть</button>
            </div>
          </div>
        )}
      </div>
    </div>
  );
}
