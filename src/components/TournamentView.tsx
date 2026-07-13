import { useMemo, useState } from 'react';
import type { GameState, MatchResult, Team, TournamentOutcome } from '../types';
import { sortByFmp, worldRank } from '../data/db';
import {
  BEAST_BOUNTY_2026, ROMA_EMPIRE_CUP, acceptsInvite, avgRating,
  runBeastBounty, runRomaEmpireCup,
} from '../engine/tournament';
import MatchViewer from './MatchViewer';

interface Props {
  game: GameState;
  onGameChanged: () => void;
  onBack: () => void;
}

type PickRequest = { picker: Team; candidates: Team[]; resolve: (t: Team) => void };

export default function TournamentView({ game, onGameChanged, onBack }: Props) {
  const [running, setRunning] = useState(false);
  const [outcome, setOutcome] = useState<TournamentOutcome | null>(null);
  const [pickReq, setPickReq] = useState<PickRequest | null>(null);
  const [viewMatch, setViewMatch] = useState<MatchResult | null>(null);

  const ranked = useMemo(() => sortByFmp(game.db.teams), [game.db.teams, outcome]);
  const userTeam = game.db.teams.find((t) => t.id === game.userTeamId);
  const userRank = userTeam ? worldRank(game.db.teams, userTeam.id) : 0;
  const teamById = (id: string) => game.db.teams.find((t) => t.id === id)!;

  const playBeast = async (participate: boolean) => {
    setRunning(true);
    // Инвайты: топ-32 по FMP. Топ-10 принимают с шансом 99%, остальные 100%.
    let field = ranked.filter((t, i) => acceptsInvite(i, Math.random)).slice(0, 40);
    if (userTeam && !participate) field = field.filter((t) => t.id !== userTeam.id);
    field = field.slice(0, 32);
    const chooser = (picker: Team, candidates: Team[]) =>
      new Promise<Team>((resolve) => setPickReq({ picker, candidates, resolve }));
    const res = await runBeastBounty(
      field, game.mapPool, participate ? game.userTeamId : null, chooser, Math.random,
      {
        onPick: (picker, picked) => {
          if (picked.id === game.userTeamId) {
            game.news.unshift({
              date: `${game.date.year}-01-13`,
              title: `Начинаем год на BEAST Bounty S1 — нас выбрала команда ${picker.name}!`,
              body: `${picker.name} [${picker.tag}] выбрала нас соперником в онлайн-стадии. Средний рейтинг их состава: ${Math.round(picker.players.reduce((s, p) => s + p.rating, 0) / picker.players.length)}. Состав: ${picker.players.map((p) => p.nick).join(', ')}.`,
            });
          }
        },
      },
    );
    game.history.push(res);
    setOutcome(res);
    setRunning(false);
    setPickReq(null);
    onGameChanged();
  };

  const playRoma = async () => {
    setRunning(true);
    // Open registration: топ-25 мира и ниже, взнос $1000
    const eligible = ranked.slice(24);
    const res = await runRomaEmpireCup(eligible.slice(0, 16), game.mapPool, Math.random);
    game.history.push(res);
    setOutcome(res);
    setRunning(false);
    onGameChanged();
  };

  // Группируем матчи по стадиям для сетки
  const rounds = useMemo(() => {
    if (!outcome) return [];
    const seen: string[] = [];
    for (const m of outcome.matches) if (!seen.includes(m.round)) seen.push(m.round);
    return seen.map((r) => ({ name: r, matches: outcome.matches.filter((m) => m.round === r) }));
  }, [outcome]);

  return (
    <div className="screen">
      <div className="page fade-in">
        <div className="page-title">Турниры <small>сезон {game.date.year}</small></div>

        {!outcome && (
          <div className="db-cards">
            <div className="panel grow">
              <span className="pill gold">TIER 1 · 13–18.01 ONLINE · 22–25.01 LAN КОПЕНГАГЕН</span>
              <h3 style={{ margin: '10px 0 6px' }}>BEAST Bounty S1</h3>
              <p className="muted">
                32 команды, single elimination, все матчи BO3. Уникальный формат: нижние посевы сами выбирают
                соперников. Призовой фонд ${BEAST_BOUNTY_2026.prizePool.toLocaleString()}. FMP и призовые — в первый
                понедельник после финала. Команда получает 70% призовых, остальное — игрокам и тренеру.
              </p>
              <div className="row" style={{ marginTop: 14 }}>
                {userTeam && userRank <= 32 ? (
                  <>
                    <span className="pill ok">Инвайт получен (посев #{userRank})</span>
                    <button className="btn small primary" disabled={running} onClick={() => playBeast(true)}>✓ Участвовать</button>
                    <button className="btn small" disabled={running} onClick={() => playBeast(false)}>✕ Отказаться (симулировать без нас)</button>
                  </>
                ) : (
                  <>
                    {userTeam && <span className="pill red">Нет инвайта (посев #{userRank}, нужен топ-32)</span>}
                    <button className="btn small primary" disabled={running} onClick={() => playBeast(false)}>▶ Симулировать турнир</button>
                  </>
                )}
              </div>
            </div>
            <div className="panel grow">
              <span className="pill">TIER 2 · 15–18.01 · LAN VILA NOVA DE GAIA</span>
              <h3 style={{ margin: '10px 0 6px' }}>Roma Empire Cup I</h3>
              <p className="muted">
                Open registration для команд вне топ-25 мира, взнос ${ROMA_EMPIRE_CUP.fee}. 4 группы GSL
                (открывающие BO1, остальное BO3), 8 команд в плей-офф. Призовой ${ROMA_EMPIRE_CUP.prizePool.toLocaleString()}.
                Индивидуальные награды не выдаются (призовой меньше $500k).
              </p>
              <div className="row" style={{ marginTop: 14 }}>
                {userTeam && userRank <= 24 && <span className="pill">Мы слишком высоко в рейтинге для этого турнира</span>}
                <button className="btn small primary" disabled={running} onClick={playRoma}>▶ Симулировать турнир</button>
              </div>
            </div>
          </div>
        )}

        {outcome && (
          <div className="scroll" style={{ display: 'flex', flexDirection: 'column', gap: 16 }}>
            <div className="panel">
              <div className="row" style={{ justifyContent: 'space-between' }}>
                <h3>{outcome.name} — сетка</h3>
                <button className="btn small" onClick={() => setOutcome(null)}>← К списку турниров</button>
              </div>
              <div className="bracket" style={{ marginTop: 12 }}>
                {rounds.map((r) => (
                  <div className="bracket-round" key={r.name}>
                    <h4>{r.name}</h4>
                    {r.matches.map((m, i) => {
                      const ta = teamById(m.a), tb = teamById(m.b);
                      const w = m.result?.winner;
                      return (
                        <div className="bmatch" key={i} style={{ cursor: 'pointer' }} onClick={() => m.result && setViewMatch(m.result)}>
                          <div className={`trow ${w === 0 ? 'win' : ''}`}>
                            <span style={{ color: ta.color }}>{ta.name}</span><span>{m.result?.mapScore[0]}</span>
                          </div>
                          <div className={`trow ${w === 1 ? 'win' : ''}`}>
                            <span style={{ color: tb.color }}>{tb.name}</span><span>{m.result?.mapScore[1]}</span>
                          </div>
                        </div>
                      );
                    })}
                  </div>
                ))}
              </div>
            </div>

            <div className="grid2">
              <div className="panel">
                <h3 style={{ marginBottom: 10 }}>Итоги и FMP</h3>
                <table className="tbl">
                  <thead><tr><th>Место</th><th>Команда</th><th>FMP (место)</th><th>FMP (матчи)</th><th>Призовые</th></tr></thead>
                  <tbody>
                    {outcome.standings.map((s) => (
                      <tr key={s.teamId} style={s.teamId === game.userTeamId ? { background: 'rgba(139,92,246,0.12)' } : undefined}>
                        <td>{s.place}</td>
                        <td style={{ color: teamById(s.teamId).color }}>{teamById(s.teamId).name}</td>
                        <td>+{s.fmp}</td>
                        <td>+{outcome.fmpFromMatches[s.teamId] ?? 0}</td>
                        <td>${s.prize.toLocaleString()}</td>
                      </tr>
                    ))}
                  </tbody>
                </table>
              </div>
              <div className="panel">
                <h3 style={{ marginBottom: 10 }}>Топ-10 игроков турнира</h3>
                <table className="tbl">
                  <thead><tr><th>#</th><th>Игрок</th><th>Карты</th><th>K-D</th><th>K/карта</th><th>Ср. FLTV</th><th></th></tr></thead>
                  <tbody>
                    {outcome.topPlayers.map((p, i) => (
                      <tr key={p.playerId}>
                        <td>{i + 1}</td>
                        <td>{p.nick} <span className="muted">({teamById(p.teamId).tag})</span></td>
                        <td>{p.maps}</td>
                        <td>{p.kills}-{p.deaths}</td>
                        <td>{(p.kills / Math.max(1, p.maps)).toFixed(1)}</td>
                        <td style={{ fontWeight: 700, color: 'var(--accent2)' }}>{avgRating(p).toFixed(2)}</td>
                        <td>
                          {outcome.mvp?.playerId === p.playerId && <span className="pill gold">MVP</span>}
                          {outcome.evps.some((e) => e.playerId === p.playerId) && <span className="pill">EVP</span>}
                        </td>
                      </tr>
                    ))}
                  </tbody>
                </table>
                {outcome.prizePool < 500_000 && (
                  <p className="muted" style={{ marginTop: 8 }}>MVP/EVP не выдаются: призовой фонд ниже $500,000.</p>
                )}
              </div>
            </div>
          </div>
        )}

        {!outcome && (
          <>
            <div className="panel scroll">
              <h3 style={{ marginBottom: 10 }}>Мировой рейтинг FMP (топ-32 получают инвайт)</h3>
              <table className="tbl">
                <thead><tr><th>#</th><th>Команда</th><th>FMP</th><th>Ср. рейтинг</th></tr></thead>
                <tbody>
                  {ranked.slice(0, 32).map((t, i) => (
                    <tr key={t.id} style={t.id === game.userTeamId ? { background: 'rgba(139,92,246,0.12)' } : undefined}>
                      <td>{i + 1}</td>
                      <td style={{ color: t.color }}>{t.name}</td>
                      <td>{t.fmpPoints}</td>
                      <td>{Math.round(t.players.reduce((s, p) => s + p.rating, 0) / t.players.length)}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
            <div className="row"><button className="btn" onClick={onBack}>← Назад</button></div>
          </>
        )}
      </div>

      {pickReq && (
        <div className="modal-backdrop">
          <div className="modal">
            <h3>Выберите соперника</h3>
            <p className="muted" style={{ margin: '8px 0 14px' }}>
              {pickReq.picker.name}, ваш посев позволяет выбрать соперника из команд выше. Кого вызываем?
            </p>
            <div style={{ display: 'flex', flexDirection: 'column', gap: 8 }}>
              {pickReq.candidates.map((c) => (
                <button key={c.id} className="btn" onClick={() => { pickReq.resolve(c); setPickReq(null); }}>
                  {c.name} [{c.tag}] · {c.fmpPoints} FMP · ср. рейтинг {Math.round(c.players.reduce((s, p) => s + p.rating, 0) / c.players.length)}
                </button>
              ))}
            </div>
          </div>
        </div>
      )}

      {viewMatch && (
        <MatchViewer
          result={viewMatch}
          teamA={teamById(viewMatch.teams[0])}
          teamB={teamById(viewMatch.teams[1])}
          onClose={() => setViewMatch(null)}
        />
      )}
    </div>
  );
}
