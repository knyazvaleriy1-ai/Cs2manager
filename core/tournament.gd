class_name Tournament
extends RefCounted
## Турнирная система: BEAST Bounty (выбор соперника), Roma Empire Cup (GSL),
## мейджоры FLTV, инвайты, FMP-очки, призовые, MVP/EVP.

const BEAST_POINTS_2026 := {"1": 150, "2": 100, "3-4": 65, "5-8": 35, "9-16": 20, "17-32": 10}
const BEAST_PRIZES_2026 := {"1": 280000, "2": 180000, "3-4": 110000, "5-8": 55000, "9-16": 22500, "17-32": 6250}
const BEAST_POINTS_2027 := {"1": 195, "2": 130, "3-4": 90, "5-8": 60, "9-16": 35}
const BEAST_PRIZES_2027 := {"1": 360000, "2": 220000, "3-4": 130000, "5-8": 65000, "9-16": 25000}
const ROMA_POINTS := {"1": 20, "2": 12, "3-4": 7, "5-8": 5, "9-12": 3, "13-16": 1}
const ROMA_PRIZES := {"1": 6000, "2": 3000, "3-4": 1500, "5-8": 0, "9-12": 0, "13-16": 0}
const MAJOR_POINTS := {"1": 300, "2": 200, "3-4": 130, "5-8": 85, "9-16": 50}
const MAJOR_PRIZES := {"1": 500000, "2": 250000, "3-4": 125000, "5-8": 40000, "9-16": 21250}


# ============================== РЕЙТИНГ МИРА ==============================

static func rankings(world: Dictionary) -> Array:
	var teams: Array = world["teams"].duplicate()
	teams.sort_custom(func(a, b): return int(a["fmp"]) > int(b["fmp"]))
	return teams


static func rank_of(world: Dictionary, team_id: int) -> int:
	var r := rankings(world)
	for i in range(r.size()):
		if int(r[i]["id"]) == team_id:
			return i + 1
	return r.size()


# ============================== СОЗДАНИЕ ТУРНИРОВ ==============================

static func _next_tid(world: Dictionary) -> int:
	var tid := int(world.get("next_tournament_id", 1))
	world["next_tournament_id"] = tid + 1
	return tid


static func schedule_year(world: Dictionary, year: int) -> void:
	var first_year: bool = year == 2026
	# BEAST Bounty: 2 сезона в год
	world["tournaments"].append(create_beast(world, year, 1, first_year))
	world["tournaments"].append(create_beast(world, year, 2, false))
	# Roma Empire Cup: 2 розыгрыша
	world["tournaments"].append(create_roma(world, year, 1, first_year))
	world["tournaments"].append(create_roma(world, year, 2, false))
	# Мейджоры FLTV: лето и зима
	world["tournaments"].append(create_major(world, year, 1))
	world["tournaments"].append(create_major(world, year, 2))


static func create_beast(world: Dictionary, year: int, season: int, first_year: bool) -> Dictionary:
	var new_format := year >= 2027
	var m := 1 if season == 1 else 7
	var stages: Array = []
	if new_format:
		stages = [
			{"key": "r16", "date": Cal.make(year, m, 20), "bo": 3, "pick": true, "venue": "LAN · Копенгаген"},
			{"key": "qf", "date": Cal.make(year, m, 22), "bo": 3, "pick": true, "venue": "LAN · Копенгаген"},
			{"key": "sf", "date": Cal.make(year, m, 24), "bo": 3, "pick": true, "venue": "LAN · Копенгаген"},
			{"key": "final", "date": Cal.make(year, m, 25), "bo": 3, "pick": false, "venue": "LAN · Копенгаген"},
		]
	else:
		stages = [
			{"key": "r32", "date": Cal.make(year, m, 13), "bo": 3, "pick": true, "venue": "Online"},
			{"key": "r16", "date": Cal.make(year, m, 16), "bo": 3, "pick": true, "venue": "Online"},
			{"key": "qf", "date": Cal.make(year, m, 22), "bo": 3, "pick": true, "venue": "LAN · Копенгаген"},
			{"key": "sf", "date": Cal.make(year, m, 24), "bo": 3, "pick": true, "venue": "LAN · Копенгаген"},
			{"key": "final", "date": Cal.make(year, m, 25), "bo": 3, "pick": false, "venue": "LAN · Копенгаген"},
		]
	var start: Dictionary = stages[0]["date"]
	var invite_days := 10 if first_year else 30
	return {
		"id": _next_tid(world),
		"key": "beast",
		"name": "BEAST Bounty S%d %d" % [season, year],
		"operator": "BEAST",
		"tier": 1,
		"prize_pool": 1250000 if new_format else 1150000,
		"team_count": 16 if new_format else 32,
		"points": BEAST_POINTS_2027 if new_format else BEAST_POINTS_2026,
		"prizes": BEAST_PRIZES_2027 if new_format else BEAST_PRIZES_2026,
		"status": "scheduled",
		"invite_date": Cal.add_days(start, -invite_days),
		"start": start,
		"end": stages[stages.size() - 1]["date"],
		"stages": stages,
		"stage_idx": 0,
		"teams": [],
		"seeds": {},
		"declined": [],
		"matches": [],
		"placements": {},
		"pstats": {},
		"fmp_match": {},
		"awards": {},
		"pending_pick": {},
		"is_major": false,
	}


static func create_roma(world: Dictionary, year: int, edition: int, first_year: bool) -> Dictionary:
	var m := 1 if edition == 1 else 9
	var stages: Array = [
		{"key": "gr_open", "date": Cal.make(year, m, 15), "bo": 1, "pick": false, "venue": "LAN · Vila Nova de Gaia"},
		{"key": "gr_main", "date": Cal.make(year, m, 16), "bo": 3, "pick": false, "venue": "LAN · Vila Nova de Gaia"},
		{"key": "qf", "date": Cal.make(year, m, 17), "bo": 3, "pick": false, "venue": "LAN · Vila Nova de Gaia"},
		{"key": "sf", "date": Cal.make(year, m, 18), "bo": 3, "pick": false, "venue": "LAN · Vila Nova de Gaia"},
		{"key": "final", "date": Cal.make(year, m, 18), "bo": 3, "pick": false, "venue": "LAN · Vila Nova de Gaia"},
	]
	var roman := "I" if edition == 1 else "II"
	if year > 2026:
		roman += " %d" % year
	return {
		"id": _next_tid(world),
		"key": "roma",
		"name": "Roma Empire Cup %s" % roman,
		"operator": "ROMA",
		"tier": 2,
		"prize_pool": 12000,
		"team_count": 16,
		"entry_fee": 1000,
		"min_rank": 25,
		"points": ROMA_POINTS,
		"prizes": ROMA_PRIZES,
		"status": "scheduled",
		"invite_date": Cal.make(year, m, 12),
		"start": stages[0]["date"],
		"end": stages[stages.size() - 1]["date"],
		"stages": stages,
		"stage_idx": 0,
		"teams": [],
		"seeds": {},
		"declined": [],
		"matches": [],
		"groups": [],
		"placements": {},
		"pstats": {},
		"fmp_match": {},
		"awards": {},
		"pending_pick": {},
		"is_major": false,
	}


static func create_major(world: Dictionary, year: int, season: int) -> Dictionary:
	var m := 6 if season == 1 else 12
	var city := "Мельбурн" if season == 1 else "Будапешт"
	var stages: Array = [
		{"key": "r16", "date": Cal.make(year, m, 7), "bo": 3, "pick": false, "venue": "LAN · " + city},
		{"key": "qf", "date": Cal.make(year, m, 10), "bo": 3, "pick": false, "venue": "LAN · " + city},
		{"key": "sf", "date": Cal.make(year, m, 12), "bo": 3, "pick": false, "venue": "LAN · " + city},
		{"key": "final", "date": Cal.make(year, m, 14), "bo": 5, "pick": false, "venue": "LAN · " + city},
	]
	return {
		"id": _next_tid(world),
		"key": "major",
		"name": "FLTV Major %s %d" % [city, year],
		"operator": "FLTV",
		"tier": 1,
		"prize_pool": 1250000,
		"team_count": 16,
		"points": MAJOR_POINTS,
		"prizes": MAJOR_PRIZES,
		"status": "scheduled",
		"invite_date": Cal.make(year, m - 1, 7),
		"start": stages[0]["date"],
		"end": stages[stages.size() - 1]["date"],
		"stages": stages,
		"stage_idx": 0,
		"teams": [],
		"seeds": {},
		"declined": [],
		"matches": [],
		"placements": {},
		"pstats": {},
		"fmp_match": {},
		"awards": {},
		"pending_pick": {},
		"is_major": true,
	}


# ============================== ИНВАЙТЫ И РЕГИСТРАЦИЯ ==============================

static func send_invites(world: Dictionary, t: Dictionary, rng: RandomNumberGenerator) -> void:
	var user_tid := int(world["player_team_id"])
	var ranked := rankings(world)
	if String(t["key"]) == "roma":
		# Open registration: топ-25 мира и ниже
		var count := 0
		for i in range(ranked.size()):
			if count >= int(t["team_count"]):
				break
			var rank := i + 1
			if rank < int(t["min_rank"]):
				continue
			var team: Dictionary = ranked[i]
			if int(team["id"]) == user_tid:
				_inbox(world, "Открыта регистрация: %s" % t["name"], "Взнос %s. LAN в Vila Nova de Gaia, призовой $12.000. Регистрируемся?" % Game.money_str(t["entry_fee"]), "register", {"tid": t["id"]})
				continue
			if float(team["budget"]) >= float(t["entry_fee"]) and rng.randf() < 0.75:
				t["teams"].append(int(team["id"]))
				team["budget"] = float(team["budget"]) - float(t["entry_fee"])
				count += 1
		t["status"] = "invited"
		return
	# Тир-1: инвайты по рейтингу
	var invited := 0
	var idx := 0
	while invited < int(t["team_count"]) and idx < ranked.size():
		var team: Dictionary = ranked[idx]
		var rank := idx + 1
		idx += 1
		if int(team["id"]) == user_tid:
			_inbox(world, "Инвайт: %s" % t["name"], "Мы получили приглашение на %s (%s, призовой %s). Участвуем?" % [t["name"], t["stages"][0]["venue"], Game.money_str(t["prize_pool"])], "invite", {"tid": t["id"]})
			invited += 1  # слот резервируется за пользователем до ответа
			continue
		var accept_chance := 0.99 if rank <= 10 else 1.0
		if rng.randf() < accept_chance:
			t["teams"].append(int(team["id"]))
			invited += 1
		else:
			t["declined"].append(int(team["id"]))
	t["status"] = "invited"


static func user_accept(world: Dictionary, t: Dictionary, accept: bool) -> void:
	# Отвечать можно только пока турнир не стартовал
	if String(t["status"]) != "invited":
		return
	var user_tid := int(world["player_team_id"])
	if String(t["key"]) == "roma":
		if accept:
			var team := Game.get_player_team()
			if float(team["budget"]) >= float(t["entry_fee"]):
				team["budget"] = float(team["budget"]) - float(t["entry_fee"])
				if not t["teams"].has(user_tid):
					t["teams"].insert(0, user_tid)
				_news(world, "Регистрация подтверждена", "%s: взнос оплачен." % t["name"])
		return
	if accept:
		if not t["teams"].has(user_tid):
			t["teams"].insert(0, user_tid)
	else:
		# Слот отдаётся следующей свободной команде по рейтингу
		var ranked := rankings(world)
		for team: Dictionary in ranked:
			var tid := int(team["id"])
			if tid == user_tid or t["teams"].has(tid) or t["declined"].has(tid):
				continue
			t["teams"].append(tid)
			break


static func _seed_teams(world: Dictionary, t: Dictionary) -> void:
	var ranked := rankings(world)
	var order: Array = []
	for team: Dictionary in ranked:
		if t["teams"].has(int(team["id"])):
			order.append(int(team["id"]))
	t["teams"] = order
	t["seeds"] = {}
	for i in range(order.size()):
		t["seeds"][str(order[i])] = i + 1
	if String(t["key"]) == "roma":
		_make_groups(t)


static func _make_groups(t: Dictionary) -> void:
	# 4 группы: змейка по посеву. 1 посев с 4-м, 2 с 3-м в BO1.
	var groups: Array = [[], [], [], []]
	var order: Array = t["teams"]
	for i in range(order.size()):
		var g := i % 4
		if (i / 4) % 2 == 1:
			g = 3 - g
		groups[g].append(order[i])
	t["groups"] = []
	for g: Array in groups:
		t["groups"].append({
			"teams": g, "open_done": false, "main_done": false,
			"first": -1, "second": -1, "third": -1, "fourth": -1,
			"w_open": [], "l_open": [],
		})


# ============================== ПРОЦЕСС ДНЯ ==============================

## Обрабатывает турнир на дату. Возвращает {} либо запрос пользователю:
## {"type": "user_match"/"pick_opponent", ...}
static func process_day(world: Dictionary, t: Dictionary, today: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	if String(t["status"]) == "finished":
		return {}
	if String(t["status"]) == "scheduled" and Cal.cmp(today, t["invite_date"]) >= 0:
		send_invites(world, t, rng)
		return {}
	if String(t["status"]) == "invited" and Cal.cmp(today, t["start"]) >= 0:
		# Старт: посев и первая стадия
		_trim_or_fill(world, t, rng)
		_seed_teams(world, t)
		t["status"] = "running"
	if String(t["status"]) != "running":
		return {}
	var si := int(t["stage_idx"])
	if si >= t["stages"].size():
		_finish(world, t, rng)
		return {}
	var stage: Dictionary = t["stages"][si]
	if Cal.cmp(today, stage["date"]) < 0:
		return {}
	# Формируем пары стадии, если ещё не сформированы
	var req := _ensure_stage_matches(world, t, si, rng)
	if not req.is_empty():
		return req
	# Играем матчи стадии
	var user_tid := int(world["player_team_id"])
	for m: Dictionary in t["matches"]:
		if int(m["stage_idx"]) != si or m["played"]:
			continue
		if (int(m["a"]) == user_tid or int(m["b"]) == user_tid) and not bool(world.get("auto_sim", false)):
			return {"type": "user_match", "tid": t["id"], "mid": m["id"]}
		play_ai_match(world, t, m, rng)
	# Стадия завершена?
	for m: Dictionary in t["matches"]:
		if int(m["stage_idx"]) == si and not m["played"]:
			return {}
	_advance_stage(world, t, rng)
	return {}


static func _trim_or_fill(world: Dictionary, t: Dictionary, rng: RandomNumberGenerator) -> void:
	# Убираем лишних (по рейтингу), добираем недостающих
	var want := int(t["team_count"])
	while t["teams"].size() > want:
		t["teams"].pop_back()
	if t["teams"].size() < want:
		var ranked := rankings(world)
		for team: Dictionary in ranked:
			if t["teams"].size() >= want:
				break
			var tid2 := int(team["id"])
			if not t["teams"].has(tid2) and not t["declined"].has(tid2) and tid2 != int(world["player_team_id"]):
				t["teams"].append(tid2)


static func _next_mid(t: Dictionary) -> int:
	var mid := int(t.get("next_mid", 1))
	t["next_mid"] = mid + 1
	return mid


static func _make_match(t: Dictionary, si: int, a: int, b: int, bo: int, label: String) -> Dictionary:
	var m := {
		"id": _next_mid(t), "stage_idx": si, "stage": t["stages"][si]["key"],
		"label": label, "a": a, "b": b, "bo": bo,
		"played": false, "winner": -1, "score": [0, 0], "maps": [],
	}
	t["matches"].append(m)
	return m


## Формирует матчи стадии. Может вернуть запрос на выбор соперника пользователем.
static func _ensure_stage_matches(world: Dictionary, t: Dictionary, si: int, rng: RandomNumberGenerator) -> Dictionary:
	var stage: Dictionary = t["stages"][si]
	var have := false
	for m: Dictionary in t["matches"]:
		if int(m["stage_idx"]) == si:
			have = true
			break
	if have and t["pending_pick"].is_empty():
		return {}
	var user_tid := int(world["player_team_id"])
	if String(t["key"]) == "roma":
		_ensure_roma_stage(world, t, si)
		return {}
	# BEAST / Major: участники стадии
	var alive := _stage_participants(t, si)
	alive.sort_custom(func(x, y): return int(t["seeds"][str(x)]) < int(t["seeds"][str(y)]))
	if not bool(stage.get("pick", false)) or String(t["key"]) == "major":
		# Обычная сетка по посеву: 1 vs N, 2 vs N-1...
		if not have:
			for i in range(alive.size() / 2):
				_make_match(t, si, alive[i], alive[alive.size() - 1 - i], int(stage["bo"]), stage["key"])
		return {}
	# BEAST: нижняя половина посева выбирает соперников из верхней
	if t["pending_pick"].is_empty():
		t["pending_pick"] = {
			"stage_idx": si,
			"pool_top": alive.slice(0, alive.size() / 2),
			"pickers": alive.slice(alive.size() / 2, alive.size()),
			"picker_i": 0,
		}
	var pp: Dictionary = t["pending_pick"]
	while int(pp["picker_i"]) < pp["pickers"].size():
		var picker: int = pp["pickers"][int(pp["picker_i"])]
		if picker == user_tid:
			return {"type": "pick_opponent", "tid": t["id"], "candidates": pp["pool_top"].duplicate()}
		# ИИ выбирает случайного соперника из оставшихся
		var chosen: int = pp["pool_top"][rng.randi_range(0, pp["pool_top"].size() - 1)]
		_commit_pick(world, t, picker, chosen)
	t["pending_pick"] = {}
	return {}


static func _commit_pick(world: Dictionary, t: Dictionary, picker: int, chosen: int) -> void:
	var pp: Dictionary = t["pending_pick"]
	var si := int(pp["stage_idx"])
	pp["pool_top"].erase(chosen)
	pp["picker_i"] = int(pp["picker_i"]) + 1
	# Выбранная команда (верхний посев) — слева
	_make_match(t, si, chosen, picker, int(t["stages"][si]["bo"]), t["stages"][si]["key"])
	if chosen == int(world["player_team_id"]):
		var picker_team := Game.get_team(picker)
		var avg := DB.team_strength(picker_team)
		_news(world, "Нас выбрали на %s!" % t["name"], "Команда %s (ср. рейтинг %.1f) выбрала нас соперником. Состав: %s." % [picker_team["name"], avg, _roster_str(picker_team)])


static func user_pick_opponent(world: Dictionary, t: Dictionary, chosen: int) -> void:
	_commit_pick(world, t, int(world["player_team_id"]), chosen)


static func _roster_str(team: Dictionary) -> String:
	var nicks: Array = []
	for p: Dictionary in team["players"]:
		nicks.append(str(p["nick"]))
	return ", ".join(nicks)


## Участники текущей стадии (для SE-сетки).
static func _stage_participants(t: Dictionary, si: int) -> Array:
	if si == 0:
		return t["teams"].duplicate()
	var out: Array = []
	for m: Dictionary in t["matches"]:
		if int(m["stage_idx"]) == si - 1 and m["played"]:
			out.append(int(m["winner"]))
	return out


static func _ensure_roma_stage(world: Dictionary, t: Dictionary, si: int) -> void:
	var have := false
	for m: Dictionary in t["matches"]:
		if int(m["stage_idx"]) == si:
			have = true
			break
	if have:
		return
	var key := String(t["stages"][si]["key"])
	match key:
		"gr_open":
			for gi in range(t["groups"].size()):
				var g: Dictionary = t["groups"][gi]
				var tm: Array = g["teams"]
				if tm.size() >= 4:
					_make_match(t, si, tm[0], tm[3], 1, "Группа %s: открытие" % char(65 + gi))
					_make_match(t, si, tm[1], tm[2], 1, "Группа %s: открытие" % char(65 + gi))
		"gr_main":
			for gi in range(t["groups"].size()):
				var g: Dictionary = t["groups"][gi]
				var w: Array = g["w_open"]
				var l: Array = g["l_open"]
				if w.size() >= 2:
					_make_match(t, si, w[0], w[1], 3, "Группа %s: за выход" % char(65 + gi))
					_make_match(t, si, l[0], l[1], 3, "Группа %s: на вылет" % char(65 + gi))
		"qf":
			# Решающие матчи групп сыграны на стадии gr_main через winners/elim,
			# здесь: децидеры + формирование плей-офф
			for gi in range(t["groups"].size()):
				var g: Dictionary = t["groups"][gi]
				if int(g["second"]) == -1 and int(g.get("dec_a", -1)) != -1:
					_make_match(t, si, int(g["dec_a"]), int(g["dec_b"]), 3, "Группа %s: децидер" % char(65 + gi))
			# QF создаются после децидеров (в _advance_stage)
		"sf":
			var qf_w: Array = []
			for m: Dictionary in t["matches"]:
				if String(m["stage"]) == "qf" and m["played"] and String(m["label"]).begins_with("Четверть"):
					qf_w.append(int(m["winner"]))
			if qf_w.size() >= 4:
				_make_match(t, si, qf_w[0], qf_w[1], 3, "Полуфинал 1")
				_make_match(t, si, qf_w[2], qf_w[3], 3, "Полуфинал 2")
		"final":
			var sf_w: Array = []
			for m: Dictionary in t["matches"]:
				if String(m["stage"]) == "sf" and m["played"]:
					sf_w.append(int(m["winner"]))
			if sf_w.size() >= 2:
				_make_match(t, si, sf_w[0], sf_w[1], 3, "Гранд-финал")


# ============================== ИГРА МАТЧЕЙ ==============================

static func play_ai_match(world: Dictionary, t: Dictionary, m: Dictionary, rng: RandomNumberGenerator) -> void:
	var team_a := Game.get_team(int(m["a"]))
	var team_b := Game.get_team(int(m["b"]))
	var res := MatchEngine.play_series(team_a, team_b, int(m["bo"]), world["map_pool"]["active"], rng, true)
	report_result(world, t, m, res)


## Записывает результат серии в матч турнира (и от ИИ, и от пользователя).
static func report_result(world: Dictionary, t: Dictionary, m: Dictionary, res: Dictionary) -> void:
	m["played"] = true
	m["score"] = res["score"]
	m["winner"] = int(m["a"]) if int(res["winner"]) == 0 else int(m["b"])
	var maps_brief: Array = []
	for mr: Dictionary in res["maps"]:
		maps_brief.append({"map": mr["map"], "score": mr["score"], "picked_by": mr["picked_by"]})
	m["maps"] = maps_brief
	# FMP за победу в матче: 2 очка онлайн, 3 на LAN
	var venue := String(t["stages"][int(m["stage_idx"])]["venue"])
	var fmp_win := 2 if venue.begins_with("Online") else 3
	var wkey := str(m["winner"])
	t["fmp_match"][wkey] = int(t["fmp_match"].get(wkey, 0)) + fmp_win
	# Статистика игроков турнира
	for pid_s: String in res["players"]:
		var sp: Dictionary = res["players"][pid_s]
		var team_id := int(m["a"]) if int(sp["team_idx"]) == 0 else int(m["b"])
		if not t["pstats"].has(pid_s):
			t["pstats"][pid_s] = {
				"nick": sp["nick"], "team_id": team_id,
				"maps": 0, "kills": 0, "deaths": 0, "kills_w": 0.0, "rounds": 0, "rating_sum": 0.0,
			}
		var ps: Dictionary = t["pstats"][pid_s]
		ps["maps"] = int(ps["maps"]) + int(sp["maps"])
		ps["kills"] = int(ps["kills"]) + int(sp["kills"])
		ps["deaths"] = int(ps["deaths"]) + int(sp["deaths"])
		ps["kills_w"] = float(ps["kills_w"]) + float(sp["kills_w"])
		ps["rounds"] = int(ps["rounds"]) + int(sp["rounds"])
		ps["rating_sum"] = float(ps["rating_sum"]) + float(sp["rating"]) * int(sp["maps"])


static func _advance_stage(world: Dictionary, t: Dictionary, rng: RandomNumberGenerator) -> void:
	var si := int(t["stage_idx"])
	var key := String(t["stages"][si]["key"])
	if String(t["key"]) == "roma":
		_roma_after_stage(world, t, si, key)
	# Если пост-обработка добавила новые матчи этой стадии (децидеры -> QF),
	# остаёмся на стадии, пока они не сыграны.
	for m: Dictionary in t["matches"]:
		if int(m["stage_idx"]) == si and not m["played"]:
			return
	t["stage_idx"] = si + 1
	if int(t["stage_idx"]) >= t["stages"].size():
		_finish(world, t, rng)


static func _roma_after_stage(world: Dictionary, t: Dictionary, si: int, key: String) -> void:
	match key:
		"gr_open":
			for gi in range(t["groups"].size()):
				var g: Dictionary = t["groups"][gi]
				g["w_open"] = []
				g["l_open"] = []
				for m: Dictionary in t["matches"]:
					if int(m["stage_idx"]) == si and String(m["label"]).begins_with("Группа %s" % char(65 + gi)):
						g["w_open"].append(int(m["winner"]))
						g["l_open"].append(int(m["a"]) if int(m["winner"]) == int(m["b"]) else int(m["b"]))
		"gr_main":
			for gi in range(t["groups"].size()):
				var g: Dictionary = t["groups"][gi]
				for m: Dictionary in t["matches"]:
					if int(m["stage_idx"]) != si:
						continue
					var lbl := String(m["label"])
					if not lbl.begins_with("Группа %s" % char(65 + gi)):
						continue
					var loser := int(m["a"]) if int(m["winner"]) == int(m["b"]) else int(m["b"])
					if lbl.ends_with("за выход"):
						g["first"] = int(m["winner"])
						g["dec_a"] = loser
					else:
						g["fourth"] = loser
						g["dec_b"] = int(m["winner"])
		"qf":
			# После децидеров формируем и сразу помечаем 2-е/3-и места
			for gi in range(t["groups"].size()):
				var g: Dictionary = t["groups"][gi]
				for m: Dictionary in t["matches"]:
					if int(m["stage_idx"]) == si and String(m["label"]).begins_with("Группа %s: децидер" % char(65 + gi)):
						g["second"] = int(m["winner"])
						g["third"] = int(m["a"]) if int(m["winner"]) == int(m["b"]) else int(m["b"])
			# Четвертьфиналы: A1-B2, B1-A2, C1-D2, D1-C2
			var gs: Array = t["groups"]
			if bool(t.get("qf_created", false)):
				return
			t["qf_created"] = true
			if gs.size() >= 4 and int(gs[0]["first"]) != -1:
				var pairs := [[0, 1], [1, 0], [2, 3], [3, 2]]
				var n := 1
				for pr: Array in pairs:
					var a := int(gs[pr[0]]["first"])
					var b := int(gs[pr[1]]["second"])
					if a != -1 and b != -1:
						var mm := _make_match(t, si, a, b, 3, "Четвертьфинал %d" % n)
						mm["stage_idx"] = si  # играется в тот же день после децидеров
						n += 1
		_:
			pass


# ============================== ФИНИШ, ОЧКИ, НАГРАДЫ ==============================

static func _placement_key(place: int) -> String:
	if place == 1:
		return "1"
	if place == 2:
		return "2"
	if place <= 4:
		return "3-4"
	if place <= 8:
		return "5-8"
	if place <= 12:
		return "9-12"
	if place <= 16:
		return "9-16"
	return "17-32"


static func _points_for(t: Dictionary, place: int) -> int:
	var key := _placement_key(place)
	if not t["points"].has(key) and key == "9-12":
		key = "9-16"
	return int(t["points"].get(key, 0))


static func _prize_for(t: Dictionary, place: int) -> int:
	var key := _placement_key(place)
	if not t["prizes"].has(key) and key == "9-12":
		key = "9-16"
	return int(t["prizes"].get(key, 0))


static func _finish(world: Dictionary, t: Dictionary, rng: RandomNumberGenerator) -> void:
	t["status"] = "finished"
	_compute_placements(world, t)
	# Выплаты и FMP — в первый понедельник после конца турнира
	var payout_date := Cal.first_monday_after(t["end"])
	world["pending_payouts"] = world.get("pending_payouts", [])
	for tid_s: String in t["placements"]:
		var place := int(t["placements"][tid_s])
		var pts := _points_for(t, place)
		var prize := _prize_for(t, place)
		var fmp_extra := int(t["fmp_match"].get(tid_s, 0))
		world["pending_payouts"].append({
			"date": payout_date, "team_id": int(tid_s), "tournament": t["name"],
			"place": place, "points": pts + fmp_extra, "money": prize,
		})
	_give_awards(world, t)
	# Мейджор: ротация маппула через 2 недели
	if bool(t["is_major"]):
		world["rotation_due"] = Cal.add_days(t["end"], 14)
	var champ := Game.get_team(_team_at_place(t, 1))
	if not champ.is_empty():
		_news(world, "%s: чемпион — %s!" % [t["name"], champ["name"]], "Призовой фонд %s. Поздравляем победителей!" % Game.money_str(t["prize_pool"]))


static func _team_at_place(t: Dictionary, place: int) -> int:
	for tid_s: String in t["placements"]:
		if int(t["placements"][tid_s]) == place:
			return int(tid_s)
	return -1


static func _compute_placements(world: Dictionary, t: Dictionary) -> void:
	var placements := {}
	if String(t["key"]) == "roma":
		for g: Dictionary in t["groups"]:
			if int(g["fourth"]) != -1:
				placements[str(g["fourth"])] = 14
			if int(g["third"]) != -1:
				placements[str(g["third"])] = 10
	# По сетке: проигравшие каждой стадии
	for m: Dictionary in t["matches"]:
		if not m["played"]:
			continue
		var loser := int(m["a"]) if int(m["winner"]) == int(m["b"]) else int(m["b"])
		var stage := String(m["stage"])
		match stage:
			"r32":
				placements[str(loser)] = 20
			"r16":
				placements[str(loser)] = 12
			"qf":
				if String(m["label"]).begins_with("Четверть") or String(t["key"]) != "roma":
					placements[str(loser)] = 6
			"sf":
				placements[str(loser)] = 3
			"final":
				placements[str(loser)] = 2
				placements[str(int(m["winner"]))] = 1
	t["placements"] = placements


static func _give_awards(world: Dictionary, t: Dictionary) -> void:
	# Индивидуальные награды — только на турнирах с призовым от $500K
	if float(t["prize_pool"]) < 500000.0:
		return
	var finalists: Array = []
	var winner_tid := _team_at_place(t, 1)
	var runner_tid := _team_at_place(t, 2)
	# Рейтинг игрока за турнир
	var ratings := {}
	for pid_s: String in t["pstats"]:
		var ps: Dictionary = t["pstats"][pid_s]
		if int(ps["maps"]) > 0:
			ratings[pid_s] = float(ps["rating_sum"]) / float(ps["maps"])
	# MVP: лучший игрок финалистов; игроку проигравших нужен перевес 0.10+
	var best_w := ["", -1.0]
	var best_r := ["", -1.0]
	for pid_s: String in ratings:
		var tid := int(t["pstats"][pid_s]["team_id"])
		if tid == winner_tid and float(ratings[pid_s]) > float(best_w[1]):
			best_w = [pid_s, ratings[pid_s]]
		if tid == runner_tid and float(ratings[pid_s]) > float(best_r[1]):
			best_r = [pid_s, ratings[pid_s]]
	var mvp: String = best_w[0]
	if best_r[0] != "" and float(best_r[1]) >= float(best_w[1]) + 0.10:
		mvp = best_r[0]
	# EVP: до 6 игроков из команд топ-8
	var top8: Array = []
	for tid_s: String in t["placements"]:
		if int(t["placements"][tid_s]) <= 8:
			top8.append(int(tid_s))
	var evp_cand: Array = []
	for pid_s: String in ratings:
		if pid_s == mvp:
			continue
		if top8.has(int(t["pstats"][pid_s]["team_id"])) and float(ratings[pid_s]) >= 1.08:
			evp_cand.append([pid_s, ratings[pid_s]])
	evp_cand.sort_custom(func(a, b): return float(a[1]) > float(b[1]))
	var evp: Array = []
	for i in range(mini(6, evp_cand.size())):
		evp.append(evp_cand[i][0])
	t["awards"] = {"mvp": mvp, "evp": evp}
	if mvp != "":
		var mvp_ps: Dictionary = t["pstats"][mvp]
		_news(world, "MVP турнира %s — %s" % [t["name"], mvp_ps["nick"]], "Рейтинг за турнир: %.2f. EVP: %d игроков." % [ratings[mvp], evp.size()])
		_apply_award_stat(world, int(mvp_ps["team_id"]), mvp, "mvp")
	for pid_s: String in evp:
		_apply_award_stat(world, int(t["pstats"][pid_s]["team_id"]), pid_s, "evp")


static func _apply_award_stat(world: Dictionary, team_id: int, pid_s: String, kind: String) -> void:
	var team := Game.get_team(team_id)
	for p: Dictionary in team.get("players", []):
		if str(p["id"]) == pid_s:
			p["stats"][kind] = int(p["stats"].get(kind, 0)) + 1
			return


# ============================== ВСПОМОГАТЕЛЬНОЕ ==============================

static func _inbox(world: Dictionary, title: String, body: String, kind: String, data: Dictionary) -> void:
	var mid := int(world.get("next_id", 1000))
	world["next_id"] = mid + 1
	world["inbox"].append({
		"id": mid, "date": world["date"].duplicate(), "title": title, "body": body,
		"kind": kind, "data": data, "answered": false,
	})


static func _news(world: Dictionary, title: String, body: String) -> void:
	world["news"].append({"date": world["date"].duplicate(), "title": title, "body": body})
	if world["news"].size() > 200:
		world["news"].pop_front()


static func find(world: Dictionary, tid: int) -> Dictionary:
	for t: Dictionary in world["tournaments"]:
		if int(t["id"]) == tid:
			return t
	return {}


static func find_match(t: Dictionary, mid: int) -> Dictionary:
	for m: Dictionary in t["matches"]:
		if int(m["id"]) == mid:
			return m
	return {}
