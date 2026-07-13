class_name MatchEngine
extends RefCounted
## Движок матчей: MAP VETO, стороны, симуляция раундов через дуэли с HP,
## экономика, рейтинг FLTV 3.0.

## Шансы взять первый контакт (по ролям, для каждого типа состава).
const FIRST_CONTACT := {
	"classic": {"entry": 50.0, "igl": 10.0, "sniper": 15.0, "support": 15.0, "lurker": 10.0},
	"igl_awper": {"entry": 45.0, "igl_sniper": 20.0, "second_star": 15.0, "support": 12.0, "lurker": 8.0},
	"no_awper": {"entry": 50.0, "igl": 10.0, "second_star": 15.0, "support": 15.0, "lurker": 10.0},
}

## Шансы на контакты после первого.
const AFTER_CONTACT := {
	"classic": {"entry": 30.0, "sniper": 20.0, "igl": 20.0, "lurker": 16.0, "support": 14.0},
	"igl_awper": {"entry": 28.0, "igl_sniper": 26.0, "second_star": 20.0, "lurker": 14.0, "support": 12.0},
	"no_awper": {"entry": 30.0, "second_star": 20.0, "igl": 20.0, "lurker": 16.0, "support": 14.0},
}


static func is_sniper_role(role: String) -> bool:
	return role == "sniper" or role == "igl_sniper"


# ============================== MAP VETO ==============================

static func _worst_map(team: Dictionary, maps: Array, exclude: Array = []) -> String:
	var worst := ""
	var worst_wr := 1000.0
	for m: String in maps:
		if m in exclude:
			continue
		var wr := DB.map_winrate(team, m)
		if wr < worst_wr:
			worst_wr = wr
			worst = m
	return worst


static func _best_map_by_wr(team: Dictionary, maps: Array, exclude: Array = []) -> String:
	var best := ""
	var best_wr := -1.0
	for m: String in maps:
		if m in exclude:
			continue
		var wr := DB.map_winrate(team, m)
		if wr > best_wr:
			best_wr = wr
			best = m
	return best


## Вето для BO3/BO5/BO1. Возвращает {"steps": [...], "maps": [{"map":.., "picked_by": -1/0/1}]}
static func run_veto(team_a: Dictionary, team_b: Dictionary, bo: int, pool: Array, rng: RandomNumberGenerator) -> Dictionary:
	match bo:
		1:
			return _veto_bo1(team_a, team_b, pool, rng)
		5:
			return _veto_bo5(team_a, team_b, pool, rng)
		_:
			return _veto_bo3(team_a, team_b, pool, rng)


static func _permban_of(team: Dictionary, remaining: Array) -> String:
	if team["permban"] in remaining:
		return team["permban"]
	return _worst_map(team, remaining)


static func _do_permbans(team_a: Dictionary, team_b: Dictionary, remaining: Array, steps: Array) -> void:
	var ban_a := _permban_of(team_a, remaining)
	steps.append({"team": 0, "action": "ban", "map": ban_a})
	remaining.erase(ban_a)
	var ban_b := _permban_of(team_b, remaining)
	if String(team_b["permban"]) == ban_a:
		# Одинаковый пермбан: вторая команда банит лучшую карту оппонента,
		# если это не их собственная лучшая карта.
		var target: String = team_a["best_map"]
		if not (target in remaining) or target == String(team_b["best_map"]):
			target = _best_map_by_wr(team_a, remaining, [team_b["best_map"]])
		if target != "":
			ban_b = target
	steps.append({"team": 1, "action": "ban", "map": ban_b})
	remaining.erase(ban_b)


static func _pick_best(team: Dictionary, remaining: Array, rng: RandomNumberGenerator) -> String:
	if team["best_map"] in remaining:
		return team["best_map"]
	# Лучшая карта забанена: лучшая из оставшихся по винрейту, либо случайная
	if rng.randf() < 0.8:
		return _best_map_by_wr(team, remaining)
	return remaining[rng.randi_range(0, remaining.size() - 1)]


static func _veto_bo3(team_a: Dictionary, team_b: Dictionary, pool: Array, rng: RandomNumberGenerator) -> Dictionary:
	var remaining := pool.duplicate()
	var steps: Array = []
	var maps: Array = []
	_do_permbans(team_a, team_b, remaining, steps)
	var pick_a := _pick_best(team_a, remaining, rng)
	steps.append({"team": 0, "action": "pick", "map": pick_a})
	remaining.erase(pick_a)
	maps.append({"map": pick_a, "picked_by": 0})
	var pick_b := _pick_best(team_b, remaining, rng)
	steps.append({"team": 1, "action": "pick", "map": pick_b})
	remaining.erase(pick_b)
	maps.append({"map": pick_b, "picked_by": 1})
	# Финальные баны: случайная карта, но не лучшая из оставшихся по винрейту
	for ti in range(2):
		var team: Dictionary = team_a if ti == 0 else team_b
		var protect := _best_map_by_wr(team, remaining)
		var options := remaining.duplicate()
		if options.size() > 1:
			options.erase(protect)
		var ban: String = options[rng.randi_range(0, options.size() - 1)]
		steps.append({"team": ti, "action": "ban", "map": ban})
		remaining.erase(ban)
	var decider: String = remaining[0]
	steps.append({"team": -1, "action": "decider", "map": decider})
	maps.append({"map": decider, "picked_by": -1})
	return {"steps": steps, "maps": maps}


static func _veto_bo1(team_a: Dictionary, team_b: Dictionary, pool: Array, rng: RandomNumberGenerator) -> Dictionary:
	var remaining := pool.duplicate()
	var steps: Array = []
	var turn := 0
	while remaining.size() > 1:
		var team: Dictionary = team_a if turn == 0 else team_b
		# Баним худшие по винрейту и пермбан, но никогда — свою лучшую карту
		var ban := _worst_map(team, remaining, [team["best_map"]])
		if team["permban"] in remaining and String(team["permban"]) != String(team["best_map"]):
			ban = team["permban"]
		if ban == "":
			ban = remaining[rng.randi_range(0, remaining.size() - 1)]
		steps.append({"team": turn, "action": "ban", "map": ban})
		remaining.erase(ban)
		turn = 1 - turn
	steps.append({"team": -1, "action": "decider", "map": remaining[0]})
	return {"steps": steps, "maps": [{"map": remaining[0], "picked_by": -1}]}


static func _veto_bo5(team_a: Dictionary, team_b: Dictionary, pool: Array, rng: RandomNumberGenerator) -> Dictionary:
	var remaining := pool.duplicate()
	var steps: Array = []
	var maps: Array = []
	_do_permbans(team_a, team_b, remaining, steps)
	# Пикают лучшие карты, потом по винрейту
	for i in range(4):
		var ti := i % 2
		var team: Dictionary = team_a if ti == 0 else team_b
		var pick := _pick_best(team, remaining, rng)
		steps.append({"team": ti, "action": "pick", "map": pick})
		remaining.erase(pick)
		maps.append({"map": pick, "picked_by": ti})
	steps.append({"team": -1, "action": "decider", "map": remaining[0]})
	maps.append({"map": remaining[0], "picked_by": -1})
	return {"steps": steps, "maps": maps}


# ============================== СТОРОНЫ ==============================

## Кто начинает за CT на карте index (0-based). Возвращает 0 или 1.
static func starting_ct(bo: int, map_index: int, rng: RandomNumberGenerator) -> int:
	match bo:
		1:
			return rng.randi_range(0, 1)
		3:
			match map_index:
				0:
					return 0 if rng.randf() < 0.70 else 1
				1:
					return 1 if rng.randf() < 0.70 else 0
				_:
					return 1 if rng.randf() < 0.55 else 0
		5:
			match map_index:
				0:
					return 0
				1:
					return 1
				_:
					return rng.randi_range(0, 1)
	return rng.randi_range(0, 1)


# ============================== СЕРИЯ ==============================

## Играет серию целиком. Возвращает подробный результат для UI и статистики.
static func play_series(team_a: Dictionary, team_b: Dictionary, bo: int, pool: Array, rng: RandomNumberGenerator, apply_stats: bool = true) -> Dictionary:
	var veto := run_veto(team_a, team_b, bo, pool, rng)
	var need := int(ceil(float(bo) / 2.0))
	var score := [0, 0]
	var map_results: Array = []
	var teams := [team_a, team_b]
	var series_players := {}
	for mi in range(veto["maps"].size()):
		if score[0] >= need or score[1] >= need:
			break
		var mp: Dictionary = veto["maps"][mi]
		var mres := play_map(team_a, team_b, mp["map"], int(mp["picked_by"]), bo, mi, rng)
		map_results.append(mres)
		score[int(mres["winner"])] += 1
		for pid_s: String in mres["players"]:
			var pm: Dictionary = mres["players"][pid_s]
			if not series_players.has(pid_s):
				series_players[pid_s] = {
					"nick": pm["nick"], "team_idx": pm["team_idx"], "role": pm["role"],
					"kills": 0, "deaths": 0, "kills_w": 0.0, "rounds": 0, "rating_sum": 0.0, "maps": 0,
				}
			var sp: Dictionary = series_players[pid_s]
			sp["kills"] = int(sp["kills"]) + int(pm["kills"])
			sp["deaths"] = int(sp["deaths"]) + int(pm["deaths"])
			sp["kills_w"] = float(sp["kills_w"]) + float(pm["kills_w"])
			sp["rounds"] = int(sp["rounds"]) + int(pm["rounds"])
			sp["rating_sum"] = float(sp["rating_sum"]) + float(pm["rating"])
			sp["maps"] = int(sp["maps"]) + 1
	for pid_s: String in series_players:
		var sp: Dictionary = series_players[pid_s]
		sp["rating"] = snappedf(float(sp["rating_sum"]) / maxf(1.0, float(sp["maps"])), 0.01)
	var winner := 0 if score[0] > score[1] else 1
	if apply_stats:
		_apply_stats(teams, map_results, series_players)
	return {
		"bo": bo,
		"teams": [_team_brief(team_a), _team_brief(team_b)],
		"veto": veto["steps"],
		"maps": map_results,
		"score": score,
		"winner": winner,
		"players": series_players,
	}


static func _team_brief(t: Dictionary) -> Dictionary:
	return {"id": t["id"], "name": t["name"], "tag": t["tag"], "color": t["color"]}


static func _apply_stats(teams: Array, map_results: Array, series_players: Dictionary) -> void:
	for mres: Dictionary in map_results:
		for ti in range(2):
			DB.record_map_result(teams[ti], mres["map"], int(mres["winner"]) == ti)
	for pid_s: String in series_players:
		var sp: Dictionary = series_players[pid_s]
		var team: Dictionary = teams[int(sp["team_idx"])]
		for p: Dictionary in team["players"]:
			if str(p["id"]) == pid_s:
				var st: Dictionary = p["stats"]
				st["maps"] = int(st["maps"]) + int(sp["maps"])
				st["kills"] = float(st["kills"]) + float(sp["kills"])
				st["deaths"] = int(st["deaths"]) + int(sp["deaths"])
				st["rounds"] = int(st["rounds"]) + int(sp["rounds"])
				st["rating_sum"] = float(st["rating_sum"]) + float(sp["rating_sum"])
				break


# ============================== ОДНА КАРТА ==============================

## Базовые бонусы игроков команды на карте (без стороны и экономики).
static func _base_bonuses(team: Dictionary, map_id: String, picked_by: int, team_idx: int, rng: RandomNumberGenerator) -> Dictionary:
	var bonuses := {}
	for p: Dictionary in team["players"]:
		bonuses[str(p["id"])] = 0.0
	# Состав No Awper: вся команда -2
	if String(team["lineup_type"]) == "no_awper":
		for k: String in bonuses:
			bonuses[k] = float(bonuses[k]) - 2.0
	# Тренер: +5% от своего рейтинга каждому игроку.
	# На чужом пике рейтинг тренера считается на 10 меньше.
	var coach: Dictionary = team.get("coach", {})
	if not coach.is_empty():
		var coach_rating := float(coach["rating"])
		if picked_by >= 0 and picked_by != team_idx:
			coach_rating = maxf(0.0, coach_rating - 10.0)
		var coach_bonus := coach_rating * 0.05
		for k: String in bonuses:
			bonuses[k] = float(bonuses[k]) + coach_bonus
	# Лучшая карта команды: +1 всем, лучшему игроку +3 (с правилами ничьих)
	if map_id == String(team["best_map"]):
		for k: String in bonuses:
			bonuses[k] = float(bonuses[k]) + 1.0
		var best_rating := -1
		for p: Dictionary in team["players"]:
			best_rating = maxi(best_rating, int(p["rating"]))
		var top: Array = []
		for p: Dictionary in team["players"]:
			if int(p["rating"]) == best_rating:
				top.append(str(p["id"]))
		if top.size() == 1:
			bonuses[top[0]] = float(bonuses[top[0]]) + 3.0
		elif top.size() == 2:
			for k: String in top:
				bonuses[k] = float(bonuses[k]) + 2.0
		else:
			top.shuffle()
			bonuses[top[0]] = float(bonuses[top[0]]) + 2.0
			bonuses[top[1]] = float(bonuses[top[1]]) + 2.0
	return bonuses


## Бонус стороны для игрока.
static func _side_bonus_for(player: Dictionary, team: Dictionary, map_id: String, is_ct: bool, star_pid: String) -> float:
	var sb := Maps.side_bonus(map_id)
	var side: Dictionary = sb["ct"] if is_ct else sb["t"]
	var out := float(side.get("all", 0.0))
	if side.has("sniper") and is_sniper_role(String(player["role"])):
		# Снайперский бонус заменяет общий (он больше)
		out = float(side["sniper"])
	if side.has("star_only"):
		# Dust 2: только сильнейший игрок T получает +2 (вместо +0.5)
		if str(player["id"]) == star_pid:
			out = float(side["star_only"])
		else:
			out = 0.0
	return out


static func play_map(team_a: Dictionary, team_b: Dictionary, map_id: String, picked_by: int, bo: int, map_index: int, rng: RandomNumberGenerator) -> Dictionary:
	var teams := [team_a, team_b]
	var start_ct := starting_ct(bo, map_index, rng)
	var base_bonuses := [
		_base_bonuses(team_a, map_id, picked_by, 0, rng),
		_base_bonuses(team_b, map_id, picked_by, 1, rng),
	]
	# Сильнейший игрок каждой команды (для Dust 2 T-бонуса)
	var star_pids := ["", ""]
	for ti in range(2):
		var best := -1
		for p: Dictionary in teams[ti]["players"]:
			if int(p["rating"]) > best:
				best = int(p["rating"])
				star_pids[ti] = str(p["id"])
	# Статистика игроков на карте
	var pstats := {}
	for ti in range(2):
		for p: Dictionary in teams[ti]["players"]:
			pstats[str(p["id"])] = {
				"nick": p["nick"], "team_idx": ti, "role": p["role"],
				"kills": 0, "deaths": 0, "kills_w": 0.0, "rounds": 0, "rating": 0.0,
			}
	var econ := [Economy.NORMAL, Economy.NORMAL]
	var full_loss_streak := [0, 0]
	var score := [0, 0]
	var rounds: Array = []
	var ct_team := start_ct
	var round_no := 0
	var in_ot := false
	var ot_round := 0  # номер раунда внутри блока овертайма (0..5)
	var ot_score := [0, 0]
	var last_survivor := ["", ""]
	while true:
		round_no += 1
		var is_pistol := (not in_ot) and (round_no == 1 or round_no == 13)
		# Смена сторон
		if not in_ot and round_no == 13:
			ct_team = 1 - ct_team
		if in_ot:
			if ot_round == 3:
				ct_team = 1 - ct_team
		# Закупки
		var buys := ["full", "full"]
		var no_awp := [false, false]
		if is_pistol:
			buys = ["pistol", "pistol"]
			econ = [Economy.NORMAL, Economy.NORMAL]
			full_loss_streak = [0, 0]
		elif in_ot:
			# На допах экономика PERFECT (деньги на максимум каждый овертайм)
			econ = [Economy.PERFECT, Economy.PERFECT]
			buys = ["full", "full"]
		else:
			for ti in range(2):
				var dec := Economy.decide_buy(econ[ti], rng)
				buys[ti] = dec["buy"]
				no_awp[ti] = dec["sniper_no_awp"]
		var rres := _play_round(teams, base_bonuses, star_pids, map_id, ct_team, buys, no_awp, is_pistol, pstats, last_survivor, rng)
		var rwin: int = rres["winner"]
		if in_ot:
			ot_score[rwin] += 1
			ot_round += 1
		score[rwin] += 1
		# Экономика после раунда
		if is_pistol:
			econ[rwin] = Economy.GOOD
			econ[1 - rwin] = Economy.ECO_NEED
			full_loss_streak = [0, 0]
		elif not in_ot:
			for ti in range(2):
				var won := ti == rwin
				econ[ti] = Economy.transition(econ[ti], buys[ti], won, full_loss_streak[ti], rng)
				if not won and buys[ti] == Economy.BUY_FULL:
					full_loss_streak[ti] += 1
				else:
					full_loss_streak[ti] = 0
		rounds.append({
			"n": round_no,
			"winner": rwin,
			"score": [score[0], score[1]],
			"buys": buys.duplicate(),
			"econ": [econ[0], econ[1]],
			"pistol": is_pistol,
			"ct_team": ct_team,
			"kills": rres["kills"],
		})
		# Условия конца карты
		if not in_ot:
			if score[0] >= 13 or score[1] >= 13:
				break
			if score[0] == 12 and score[1] == 12:
				in_ot = true
				ot_round = 0
				ot_score = [0, 0]
		else:
			if ot_score[0] >= 4 or ot_score[1] >= 4:
				break
			if ot_round >= 6:
				# 3-3: новый блок овертайма
				ot_round = 0
				ot_score = [0, 0]
		if round_no > 100:
			break
	var winner := 0 if score[0] > score[1] else 1
	# FLTV-рейтинг за карту
	var total_rounds := rounds.size()
	for pid_s: String in pstats:
		var ps: Dictionary = pstats[pid_s]
		ps["rounds"] = total_rounds
		ps["rating"] = fltv_rating(float(ps["kills_w"]), int(ps["deaths"]), total_rounds)
	return {
		"map": map_id,
		"picked_by": picked_by,
		"start_ct": start_ct,
		"rounds": rounds,
		"score": score,
		"winner": winner,
		"players": pstats,
	}


## Рейтинг FLTV 3.0: средний уровень ≈ 1.00.
static func fltv_rating(kills_w: float, deaths: int, rounds: int) -> float:
	if rounds <= 0:
		return 1.0
	var wkpr := kills_w / float(rounds)
	var dpr := float(deaths) / float(rounds)
	return snappedf(maxf(0.0, 0.35 + wkpr * 0.9 + (0.7 - dpr) * 0.55), 0.01)


# ============================== ОДИН РАУНД ==============================

static func _weighted_role_pick(players: Array, lineup: String, first: bool, boost_pid: String, rng: RandomNumberGenerator) -> Dictionary:
	var table: Dictionary = FIRST_CONTACT[lineup] if first else AFTER_CONTACT[lineup]
	var total := 0.0
	var weights: Array = []
	for p: Dictionary in players:
		var w := float(table.get(String(p["role"]), 12.0))
		if str(p["id"]) == boost_pid:
			w *= 1.2  # словивший контакт: +20% шанс на следующий
		weights.append(w)
		total += w
	var roll := rng.randf() * total
	for i in range(players.size()):
		roll -= weights[i]
		if roll <= 0.0:
			return players[i]
	return players[players.size() - 1]


static func _play_round(teams: Array, base_bonuses: Array, star_pids: Array, map_id: String, ct_team: int, buys: Array, no_awp: Array, is_pistol: bool, pstats: Dictionary, last_survivor: Array, rng: RandomNumberGenerator) -> Dictionary:
	# Живые игроки: [{p, team_idx, hp, eff}]
	var alive := [[], []]
	for ti in range(2):
		var is_ct := ti == ct_team
		for p: Dictionary in teams[ti]["players"]:
			var base := float(p["rating"]) + float(base_bonuses[ti][str(p["id"])])
			base += _side_bonus_for(p, teams[ti], map_id, is_ct, star_pids[ti] if not is_ct else "")
			var buy: String = buys[ti]
			var eff := base
			if not is_pistol:
				eff = base * Economy.buy_multiplier(buy)
				if no_awp[ti] and is_sniper_role(String(p["role"])):
					eff -= 3.0
			alive[ti].append({"p": p, "team_idx": ti, "hp": 100, "eff": maxf(1.0, eff)})
		alive[ti].shuffle()
	var t_team := 1 - ct_team
	var kills: Array = []
	var first_contact := true
	var power := 1.3 if is_pistol else 2.0
	var survivors := last_survivor.duplicate()
	while alive[0].size() > 0 and alive[1].size() > 0:
		# Атакующая сторона (T) выбирает, кто берёт контакт, защита отвечает
		var atk_entry := _pick_fighter(alive[t_team], teams[t_team], first_contact, survivors[t_team], rng)
		var def_entry := _pick_fighter(alive[ct_team], teams[ct_team], first_contact, survivors[ct_team], rng)
		var duel := _duel(atk_entry, def_entry, power, rng)
		var winner_e: Dictionary = duel["winner"]
		var loser_e: Dictionary = duel["loser"]
		var wti: int = winner_e["team_idx"]
		var lti: int = loser_e["team_idx"]
		alive[lti].erase(loser_e)
		survivors[wti] = str(winner_e["p"]["id"])
		survivors[lti] = ""
		# Записываем килл
		var kval := _kill_value(first_contact, buys[wti], buys[lti], is_pistol)
		var kpid := str(winner_e["p"]["id"])
		var vpid := str(loser_e["p"]["id"])
		pstats[kpid]["kills"] = int(pstats[kpid]["kills"]) + 1
		pstats[kpid]["kills_w"] = float(pstats[kpid]["kills_w"]) + kval
		pstats[vpid]["deaths"] = int(pstats[vpid]["deaths"]) + 1
		kills.append({
			"k_pid": kpid, "k_nick": winner_e["p"]["nick"], "k_team": wti,
			"v_pid": vpid, "v_nick": loser_e["p"]["nick"], "v_team": lti,
			"hp_left": winner_e["hp"], "entry": first_contact,
		})
		first_contact = false
	var round_winner := 0 if alive[0].size() > 0 else 1
	# Последний килл в победном раунде ценится как 0.8 вместо 1.0
	if kills.size() > 0:
		var lastk: Dictionary = kills[kills.size() - 1]
		if int(lastk["k_team"]) == round_winner and not bool(lastk["entry"]):
			var adj := _kill_value(false, buys[round_winner], buys[1 - round_winner], is_pistol)
			var kpid2: String = lastk["k_pid"]
			pstats[kpid2]["kills_w"] = float(pstats[kpid2]["kills_w"]) - adj + adj * 0.8
	last_survivor[0] = survivors[0]
	last_survivor[1] = survivors[1]
	return {"winner": round_winner, "kills": kills}


static func _pick_fighter(pool: Array, team: Dictionary, first: bool, boost_pid: String, rng: RandomNumberGenerator) -> Dictionary:
	var players: Array = []
	for e: Dictionary in pool:
		players.append(e["p"])
	var picked := _weighted_role_pick(players, String(team["lineup_type"]), first, boost_pid, rng)
	for e: Dictionary in pool:
		if str(e["p"]["id"]) == str(picked["id"]):
			return e
	return pool[0]


## Ценность килла для FLTV с учётом экономического контекста.
static func _kill_value(entry: bool, killer_buy: String, victim_buy: String, is_pistol: bool) -> float:
	var base := 1.3 if entry else 1.0
	var mult := 1.0
	if is_pistol:
		mult = 0.9
	else:
		match killer_buy:
			Economy.BUY_ECO:
				if victim_buy == Economy.BUY_FULL:
					mult = 2.0
				elif victim_buy == Economy.BUY_FORCE:
					mult = 1.4
				else:
					mult = 1.0
			Economy.BUY_FORCE:
				if victim_buy == Economy.BUY_FULL:
					mult = 1.2
				elif victim_buy == Economy.BUY_FORCE:
					mult = 1.0
				else:
					mult = 0.35
			_:
				if victim_buy == Economy.BUY_FULL:
					mult = 1.0
				elif victim_buy == Economy.BUY_FORCE:
					mult = 0.5
				else:
					mult = 0.2
	return base * mult


## Дуэль двух игроков. Исход определяется рейтингами (шансы складываются и
## возводятся в степень: 1.3 на пистолетках, 2 в остальных раундах), а
## HP-обмены с таблицами урона определяют, с каким запасом здоровья выжил
## победитель (остаток HP сохраняется до конца раунда).
static func _duel(e1: Dictionary, e2: Dictionary, power: float, rng: RandomNumberGenerator) -> Dictionary:
	var w1 := pow(maxf(1.0, float(e1["eff"])), power)
	var w2 := pow(maxf(1.0, float(e2["eff"])), power)
	var c1 := w1 / (w1 + w2)
	var p1_wins := rng.randf() < c1
	var win: Dictionary = e1 if p1_wins else e2
	var lose: Dictionary = e2 if p1_wins else e1
	# Был ли победитель фаворитом дуэли (влияет на таблицу урона)
	var win_fav := (c1 >= 0.5) == p1_wins
	var guard := 0
	while int(lose["hp"]) > 0 and guard < 500:
		guard += 1
		if rng.randf() < 0.72:
			lose["hp"] = int(lose["hp"]) - _damage_roll(win_fav, rng)
		else:
			win["hp"] = maxi(1, int(win["hp"]) - _damage_roll(not win_fav, rng))
	return {"winner": win, "loser": lose}


## Урон за микро-обмен: фаворит 70% 2ед / 18% 10ед / 12% 80ед;
## андердог 90% 2ед / 10% 10ед.
static func _damage_roll(is_favorite: bool, rng: RandomNumberGenerator) -> int:
	var roll := rng.randf()
	if is_favorite:
		if roll < 0.70:
			return 2
		if roll < 0.88:
			return 10
		return 80
	if roll < 0.90:
		return 2
	return 10
