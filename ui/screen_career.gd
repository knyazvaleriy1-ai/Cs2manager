extends Control
## Экран карьеры: обзор, входящие, команда, турниры, рейтинг, финансы, маппул.

var _tab := "overview"
var _topbar: HBoxContainer
var _tabs_box: HBoxContainer
var _body: VBoxContainer
var _request: Dictionary = {}


func _ready() -> void:
	U.add_background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 30)
	margin.add_theme_constant_override("margin_right", 30)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)
	var v := U.vbox(10)
	margin.add_child(v)
	_topbar = U.hbox(16)
	v.add_child(_topbar)
	_tabs_box = U.hbox(8)
	v.add_child(_tabs_box)
	_body = U.vbox(10)
	v.add_child(U.scroll(_body))
	# Продолжаем незавершённую обработку дня (например, после матча)
	_request = Career.process_tournaments(Game.world, Game.rng)
	_refresh()


func _refresh() -> void:
	_draw_topbar()
	_draw_tabs()
	_draw_body()


func _clear(node: Node) -> void:
	for c in node.get_children():
		c.queue_free()


func _draw_topbar() -> void:
	_clear(_topbar)
	var w := Game.world
	var team := Game.get_player_team()
	_topbar.add_child(U.label("📅 " + Cal.date_str(w["date"]), 20, U.GOLD))
	_topbar.add_child(U.label("%s [%s]" % [team["name"], team["tag"]], 20, Color(String(team["color"]))))
	_topbar.add_child(U.label("💰 " + Game.money_str(team["budget"]), 17, U.TEXT))
	_topbar.add_child(U.label("FMP: %d (#%d)" % [int(team["fmp"]), Tournament.rank_of(w, int(team["id"]))], 17, U.ACCENT2))
	_topbar.add_child(U.spacer(false))
	if _request.is_empty():
		_topbar.add_child(U.btn("▶ Следующий день", _next_day, 16))
		_topbar.add_child(U.btn("▶▶ Неделя", _next_week, 16))
	_topbar.add_child(U.btn("💾 Сохранить", _save, 14))
	_topbar.add_child(U.btn("Меню", _to_menu, 14))


func _draw_tabs() -> void:
	_clear(_tabs_box)
	var tabs := [
		["overview", "Обзор"], ["inbox", "Входящие (%d)" % _unread_count()],
		["team", "Команда"], ["tournaments", "Турниры"],
		["ranking", "Рейтинг мира"], ["finances", "Финансы"], ["maps", "Маппул"],
	]
	for t: Array in tabs:
		var key: String = t[0]
		var b := U.btn(t[1], func(): _set_tab(key), 14)
		if key == _tab:
			b.add_theme_stylebox_override("normal", U.flat_style(U.ACCENT, 8))
		_tabs_box.add_child(b)


func _set_tab(key: String) -> void:
	_tab = key
	_refresh()


func _unread_count() -> int:
	var n := 0
	for msg: Dictionary in Game.world["inbox"]:
		if not bool(msg["answered"]):
			n += 1
	return n


func _draw_body() -> void:
	_clear(_body)
	if not _request.is_empty():
		_draw_request()
	match _tab:
		"overview":
			_draw_overview()
		"inbox":
			_draw_inbox()
		"team":
			_draw_team()
		"tournaments":
			_draw_tournaments()
		"ranking":
			_draw_ranking()
		"finances":
			_draw_finances()
		"maps":
			_draw_maps()


# ============================== ДЕЙСТВИЯ ==============================

func _next_day() -> void:
	var out := Career.advance_day(Game.world, Game.rng)
	_request = out["request"]
	Game.save_world()
	_refresh()


func _next_week() -> void:
	for i in range(7):
		var out := Career.advance_day(Game.world, Game.rng)
		_request = out["request"]
		if not _request.is_empty():
			break
	Game.save_world()
	_refresh()


func _save() -> void:
	Game.save_world()
	_refresh()


func _to_menu() -> void:
	Game.save_world()
	Game.main.goto("menu")


# ============================== ЗАПРОСЫ (матч / выбор соперника) ==============================

func _draw_request() -> void:
	var pnl := U.panel(Color("#2c1e10"), 12)
	_body.add_child(pnl)
	var v := U.vbox(8)
	pnl.add_child(v)
	var t := Tournament.find(Game.world, int(_request.get("tid", -1)))
	if String(_request["type"]) == "user_match":
		var m := Tournament.find_match(t, int(_request["mid"]))
		var user_tid := int(Game.world["player_team_id"])
		var opp_id := int(m["b"]) if int(m["a"]) == user_tid else int(m["a"])
		var opp := Game.get_team(opp_id)
		v.add_child(U.label("⚔ СЕГОДНЯ МАТЧ: %s" % t["name"], 22, U.GOLD))
		v.add_child(U.label("%s против %s [%s] · BO%d · ср. рейтинг соперника %.1f" % [m["label"], opp["name"], opp["tag"], int(m["bo"]), DB.team_strength(opp)], 16, U.TEXT))
		var row := U.hbox(12)
		v.add_child(row)
		row.add_child(U.btn("🎮 Играть матч", _play_user_match, 18))
		row.add_child(U.btn("⏩ Симулировать", _sim_user_match, 16))
	else:
		v.add_child(U.label("🎯 %s: выбираем соперника!" % t["name"], 22, U.GOLD))
		v.add_child(U.label("Мы в нижней половине посева — выбираем, с кем играть:", 15, U.TEXT))
		var grid2 := GridContainer.new()
		grid2.columns = 4
		grid2.add_theme_constant_override("h_separation", 10)
		grid2.add_theme_constant_override("v_separation", 8)
		v.add_child(grid2)
		for tid_v in _request["candidates"]:
			var cand := Game.get_team(int(tid_v))
			var cid := int(tid_v)
			grid2.add_child(U.btn("%s [%s] · %.1f" % [cand["name"], cand["tag"], DB.team_strength(cand)], func(): _pick_opponent(cid), 14))


func _play_user_match() -> void:
	var t := Tournament.find(Game.world, int(_request["tid"]))
	var m := Tournament.find_match(t, int(_request["mid"]))
	var user_tid := int(Game.world["player_team_id"])
	Game.main.goto("match", {
		"mode": "career",
		"team_a": int(m["a"]),
		"team_b": int(m["b"]),
		"bo": int(m["bo"]),
		"operator": String(t["operator"]),
		"title": "%s · %s" % [t["name"], m["label"]],
		"tid": int(t["id"]),
		"mid": int(m["id"]),
		"user_team": user_tid,
	})


func _sim_user_match() -> void:
	Career.sim_user_match(Game.world, int(_request["tid"]), int(_request["mid"]), Game.rng)
	_request = Career.process_tournaments(Game.world, Game.rng)
	Game.save_world()
	_refresh()


func _pick_opponent(chosen: int) -> void:
	var t := Tournament.find(Game.world, int(_request["tid"]))
	Tournament.user_pick_opponent(Game.world, t, chosen)
	_request = Career.process_tournaments(Game.world, Game.rng)
	Game.save_world()
	_refresh()


# ============================== ВКЛАДКИ ==============================

func _draw_overview() -> void:
	_body.add_child(U.label("НОВОСТИ", 22, U.ACCENT))
	var news: Array = Game.world["news"]
	var start := maxi(0, news.size() - 15)
	for i in range(news.size() - 1, start - 1, -1):
		var n: Dictionary = news[i]
		var pnl := U.panel()
		var v := U.vbox(2)
		pnl.add_child(v)
		v.add_child(U.label("%s — %s" % [Cal.short_str(n["date"]), n["title"]], 16, U.ACCENT2))
		var body := U.label(str(n["body"]), 14, U.TEXT)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(body)
		_body.add_child(pnl)


func _draw_inbox() -> void:
	_body.add_child(U.label("ВХОДЯЩИЕ", 22, U.ACCENT))
	var inbox: Array = Game.world["inbox"]
	if inbox.is_empty():
		_body.add_child(U.label("Пусто. Ждите приглашений на турниры!", 16, U.MUTED))
	for i in range(inbox.size() - 1, -1, -1):
		var msg: Dictionary = inbox[i]
		var pnl := U.panel()
		var v := U.vbox(4)
		pnl.add_child(v)
		v.add_child(U.label("%s — %s" % [Cal.short_str(msg["date"]), msg["title"]], 17, U.GOLD if not bool(msg["answered"]) else U.MUTED))
		var body := U.label(str(msg["body"]), 14, U.TEXT)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(body)
		if not bool(msg["answered"]) and String(msg["kind"]) in ["invite", "register"]:
			var row := U.hbox(10)
			v.add_child(row)
			row.add_child(U.btn("✔ Принять", func(): _answer(msg, true), 15))
			row.add_child(U.btn("✕ Отказаться", func(): _answer(msg, false), 15))
		elif not bool(msg["answered"]):
			v.add_child(U.btn("Прочитано", func(): _answer(msg, true), 13))
		_body.add_child(pnl)


func _answer(msg: Dictionary, accept: bool) -> void:
	Career.answer_inbox(Game.world, msg, accept)
	Game.save_world()
	_refresh()


func _draw_team() -> void:
	var team := Game.get_player_team()
	_body.add_child(U.label("СОСТАВ · %s · тип: %s" % [team["name"], team["lineup_type"]], 22, U.ACCENT))
	_body.add_child(U.label("Best map: %s · Permban: %s · Репутация: %d/200" % [Maps.display(team["best_map"]), Maps.display(team["permban"]), int(team["reputation"])], 15, U.MUTED))
	var grid := GridContainer.new()
	grid.columns = 9
	grid.add_theme_constant_override("h_separation", 20)
	grid.add_theme_constant_override("v_separation", 6)
	_body.add_child(grid)
	for h in ["Игрок", "Роль", "Возраст", "Рейтинг", "POT", "Репутация", "Зарплата", "Контракт до", "Статистика"]:
		grid.add_child(U.label(h, 13, U.MUTED))
	for p: Dictionary in team["players"]:
		var cap := " ©" if bool(p.get("is_captain", false)) else ""
		grid.add_child(U.label("%s %s%s" % [U.country_flag(p["country"]), p["nick"], cap], 15, U.TEXT))
		var role_txt := String(p["role"])
		if bool(p.get("is_captain", false)) and int(p.get("leadership", 0)) > 0:
			role_txt += " · Лидерство %d/10" % int(p["leadership"])
		grid.add_child(U.label(role_txt, 14, U.ACCENT2))
		grid.add_child(U.label(str(int(p["age"])), 14, U.TEXT))
		grid.add_child(U.label(str(int(p["rating"])), 15, U.GOLD))
		grid.add_child(U.label(str(int(p["potential"])), 14, U.MUTED))
		grid.add_child(U.label(str(int(p["reputation"])), 14, U.TEXT))
		grid.add_child(U.label(Game.money_str(p["salary"]) + "/мес", 14, U.TEXT))
		grid.add_child(U.label("%02d.%d" % [int(p["contract_until"]["m"]), int(p["contract_until"]["y"])], 14, U.TEXT))
		var st: Dictionary = p["stats"]
		var avg_r := 0.0
		if int(st["maps"]) > 0:
			avg_r = float(st["rating_sum"]) / float(st["maps"])
		grid.add_child(U.label("%d карт · FLTV %.2f · MVP %d" % [int(st["maps"]), avg_r, int(st.get("mvp", 0))], 13, U.MUTED))
	var coach: Dictionary = team["coach"]
	if not coach.is_empty():
		_body.add_child(U.label("Тренер: %s %s (%s) — рейтинг %d, %s/мес, контракт до %02d.%d" % [U.country_flag(coach["country"]), coach["nick"], coach["real_name"], int(coach["rating"]), Game.money_str(coach["salary"]), int(coach["contract_until"]["m"]), int(coach["contract_until"]["y"])], 15, U.TEXT))


func _draw_tournaments() -> void:
	_body.add_child(U.label("ТУРНИРЫ", 22, U.ACCENT))
	var ts: Array = Game.world["tournaments"].duplicate()
	ts.sort_custom(func(a, b): return Cal.cmp(a["start"], b["start"]) < 0)
	for t: Dictionary in ts:
		var pnl := U.panel()
		var row := U.hbox(16)
		pnl.add_child(row)
		var v := U.vbox(2)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(v)
		var status := String(t["status"])
		var status_txt := {"scheduled": "Анонсирован", "invited": "Инвайты разосланы", "running": "Идёт!", "finished": "Завершён"}.get(status, status)
		v.add_child(U.label("%s · %s" % [t["name"], status_txt], 18, U.GOLD if status == "running" else U.ACCENT2))
		v.add_child(U.label("%s — %s · Призовой %s · Команд: %d" % [Cal.short_str(t["start"]), Cal.short_str(t["end"]), Game.money_str(t["prize_pool"]), int(t["team_count"])], 14, U.TEXT))
		var tid := int(t["id"])
		row.add_child(U.btn("Страница турнира →", func(): Game.main.goto("tournament", {"tid": tid}), 14))
		_body.add_child(pnl)


func _draw_ranking() -> void:
	_body.add_child(U.label("РЕЙТИНГ МИРА (FMP)", 22, U.ACCENT))
	var ranked := Tournament.rankings(Game.world)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 30)
	_body.add_child(grid)
	for h in ["#", "Команда", "FMP", "Ср. рейтинг"]:
		grid.add_child(U.label(h, 13, U.MUTED))
	var user_tid := int(Game.world["player_team_id"])
	for i in range(mini(30, ranked.size())):
		var t: Dictionary = ranked[i]
		var color := U.GOLD if int(t["id"]) == user_tid else U.TEXT
		grid.add_child(U.label(str(i + 1), 14, color))
		grid.add_child(U.label("%s [%s]" % [t["name"], t["tag"]], 14, color))
		grid.add_child(U.label(str(int(t["fmp"])), 14, color))
		grid.add_child(U.label("%.1f" % DB.team_strength(t), 14, color))


func _draw_finances() -> void:
	var team := Game.get_player_team()
	_body.add_child(U.label("ФИНАНСЫ · Бюджет: %s" % Game.money_str(team["budget"]), 22, U.ACCENT))
	var fin: Array = Game.world["finances"]
	var start := maxi(0, fin.size() - 20)
	for i in range(fin.size() - 1, start - 1, -1):
		var f: Dictionary = fin[i]
		var color := U.GREEN if float(f["amount"]) > 0 else U.RED
		_body.add_child(U.label("%s · %s · %s" % [Cal.short_str(f["date"]), Game.money_str(f["amount"]), f["note"]], 14, color))


func _draw_maps() -> void:
	var w := Game.world
	var team := Game.get_player_team()
	_body.add_child(U.label("АКТИВНЫЙ МАППУЛ", 22, U.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 30)
	_body.add_child(grid)
	for h in ["Карта", "Наш винрейт", "Шанс ротации"]:
		grid.add_child(U.label(h, 13, U.MUTED))
	for m: String in w["map_pool"]["active"]:
		grid.add_child(U.label(Maps.display(m), 15, U.TEXT))
		grid.add_child(U.label("%.0f%%" % DB.map_winrate(team, m), 15, U.GOLD))
		grid.add_child(U.label("%d%%" % int(w["map_pool"]["removal_weights"].get(m, 10)), 14, U.MUTED))
	_body.add_child(U.label("ЗАПАСНОЙ ПУЛ (шанс возвращения)", 18, U.ACCENT2))
	for m2: String in w["map_pool"]["reserve"]:
		_body.add_child(U.label("%s — %d%%" % [Maps.display(m2), int(w["map_pool"]["return_weights"].get(m2, 25))], 14, U.MUTED))
