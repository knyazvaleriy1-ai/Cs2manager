extends Control
## Страница турнира: сетки, все матчи, топ-10 игроков, FMP с матчей,
## MVP и EVP, призовые.

var _tid := -1


func setup(args: Dictionary) -> void:
	_tid = int(args.get("tid", -1))


func _ready() -> void:
	U.add_background(self)
	var t := Tournament.find(Game.world, _tid)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var outer := U.vbox(10)
	margin.add_child(outer)
	var top := U.hbox(20)
	top.add_child(U.btn("← Назад", func(): Game.main.goto("career")))
	if t.is_empty():
		outer.add_child(top)
		outer.add_child(U.label("Турнир не найден", 20, U.RED))
		return
	top.add_child(U.title(str(t["name"]), 30))
	outer.add_child(top)
	var v := U.vbox(12)
	outer.add_child(U.scroll(v))
	v.add_child(U.label("%s — %s · Оператор: %s · Призовой фонд: %s" % [Cal.short_str(t["start"]), Cal.short_str(t["end"]), t["operator"], Game.money_str(t["prize_pool"])], 15, U.MUTED))
	# Награды
	if not t["awards"].is_empty():
		var aw: Dictionary = t["awards"]
		if String(aw.get("mvp", "")) != "":
			var mvp_ps: Dictionary = t["pstats"][aw["mvp"]]
			v.add_child(U.label("🏆 MVP: %s (%s)" % [mvp_ps["nick"], Game.get_team(int(mvp_ps["team_id"]))["tag"]], 20, U.GOLD))
		var evp_line := ""
		for pid_s: String in aw.get("evp", []):
			evp_line += str(t["pstats"][pid_s]["nick"]) + "  "
		if evp_line != "":
			v.add_child(U.label("⭐ EVP: " + evp_line, 15, U.ACCENT2))
	# Итоговые места
	if not t["placements"].is_empty():
		v.add_child(U.label("ИТОГОВЫЕ МЕСТА", 20, U.ACCENT))
		var pl: Array = []
		for tid_s: String in t["placements"]:
			pl.append([int(t["placements"][tid_s]), int(tid_s)])
		pl.sort_custom(func(a, b): return int(a[0]) < int(b[0]))
		var grid := GridContainer.new()
		grid.columns = 4
		grid.add_theme_constant_override("h_separation", 30)
		v.add_child(grid)
		for h in ["Место", "Команда", "Очки FMP", "Призовые"]:
			grid.add_child(U.label(h, 13, U.MUTED))
		for row: Array in pl:
			var place := int(row[0])
			var team := Game.get_team(int(row[1]))
			var color := U.GOLD if place == 1 else U.TEXT
			grid.add_child(U.label(Tournament._placement_key(place), 14, color))
			grid.add_child(U.label("%s [%s]" % [team["name"], team["tag"]], 14, color))
			grid.add_child(U.label(str(Tournament._points_for(t, place)), 14, color))
			grid.add_child(U.label(Game.money_str(Tournament._prize_for(t, place)), 14, color))
	# Сетка по стадиям
	v.add_child(U.label("МАТЧИ", 20, U.ACCENT))
	for si in range(t["stages"].size()):
		var stage: Dictionary = t["stages"][si]
		var any := false
		for m: Dictionary in t["matches"]:
			if int(m["stage_idx"]) == si:
				any = true
				break
		if not any:
			continue
		v.add_child(U.label("%s · %s · %s" % [_stage_name(String(stage["key"])), Cal.short_str(stage["date"]), stage["venue"]], 17, U.ACCENT2))
		for m: Dictionary in t["matches"]:
			if int(m["stage_idx"]) != si:
				continue
			var ta := Game.get_team(int(m["a"]))
			var tb := Game.get_team(int(m["b"]))
			var line := "%s [%s] vs [%s] %s · BO%d" % [ta["name"], ta["tag"], tb["tag"], tb["name"], int(m["bo"])]
			if bool(m["played"]):
				line += " — %d:%d" % [int(m["score"][0]), int(m["score"][1])]
				var maps_txt := ""
				for mp: Dictionary in m["maps"]:
					maps_txt += " %s %d:%d;" % [Maps.display(String(mp["map"])), int(mp["score"][0]), int(mp["score"][1])]
				line += " (" + maps_txt.strip_edges().trim_suffix(";") + ")"
			var lbl := U.label(("· %s — " % m["label"]) + line, 14, U.TEXT)
			lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			v.add_child(lbl)
	# Топ-10 игроков
	if not t["pstats"].is_empty():
		v.add_child(U.label("ТОП-10 ИГРОКОВ ТУРНИРА", 20, U.ACCENT))
		var rows: Array = []
		for pid_s: String in t["pstats"]:
			var ps: Dictionary = t["pstats"][pid_s].duplicate()
			ps["pid"] = pid_s
			if int(ps["maps"]) > 0:
				rows.append(ps)
		rows.sort_custom(func(a, b): return float(a["rating_sum"]) / float(a["maps"]) > float(b["rating_sum"]) / float(b["maps"]))
		var pgrid := GridContainer.new()
		pgrid.columns = 6
		pgrid.add_theme_constant_override("h_separation", 26)
		v.add_child(pgrid)
		for h in ["Игрок", "Команда", "Карт", "K-D", "Rating", ""]:
			pgrid.add_child(U.label(h, 13, U.MUTED))
		for i in range(mini(10, rows.size())):
			var ps: Dictionary = rows[i]
			var team2 := Game.get_team(int(ps["team_id"]))
			var color2 := U.GOLD if i == 0 else U.TEXT
			pgrid.add_child(U.label(str(ps["nick"]), 14, color2))
			pgrid.add_child(U.label(str(team2["tag"]), 14, Color(String(team2["color"]))))
			pgrid.add_child(U.label(str(int(ps["maps"])), 14, color2))
			pgrid.add_child(U.label("%d-%d" % [int(ps["kills"]), int(ps["deaths"])], 14, color2))
			pgrid.add_child(U.label("%.2f" % (float(ps["rating_sum"]) / float(ps["maps"])), 14, color2))
			var badge := ""
			if not t["awards"].is_empty():
				if String(t["awards"].get("mvp", "")) == String(ps["pid"]):
					badge = "MVP"
				elif t["awards"].get("evp", []).has(String(ps["pid"])):
					badge = "EVP"
			pgrid.add_child(U.label(badge, 13, U.GOLD))
	# FMP с матчей
	if not t["fmp_match"].is_empty():
		v.add_child(U.label("FMP ТОЛЬКО С МАТЧЕЙ (2 очка за победу онлайн, 3 — на LAN)", 18, U.ACCENT2))
		var fgrid := GridContainer.new()
		fgrid.columns = 4
		fgrid.add_theme_constant_override("h_separation", 30)
		v.add_child(fgrid)
		for h in ["Команда", "FMP с матчей", "Матчей сыграно", "Очков в среднем за игру"]:
			fgrid.add_child(U.label(h, 13, U.MUTED))
		for tid_s: String in t["fmp_match"]:
			var team3 := Game.get_team(int(tid_s))
			var games := 0
			for m: Dictionary in t["matches"]:
				if bool(m["played"]) and (int(m["a"]) == int(tid_s) or int(m["b"]) == int(tid_s)):
					games += 1
			var pts := int(t["fmp_match"][tid_s])
			fgrid.add_child(U.label("%s [%s]" % [team3["name"], team3["tag"]], 14, U.TEXT))
			fgrid.add_child(U.label(str(pts), 14, U.GOLD))
			fgrid.add_child(U.label(str(games), 14, U.TEXT))
			fgrid.add_child(U.label("%.2f" % (float(pts) / maxf(1.0, float(games))), 14, U.TEXT))


func _stage_name(key: String) -> String:
	match key:
		"r32":
			return "Раунд 32 (команды выбирают соперников)"
		"r16":
			return "Раунд 16"
		"qf":
			return "Четвертьфиналы"
		"sf":
			return "Полуфиналы"
		"final":
			return "ГРАНД-ФИНАЛ"
		"gr_open":
			return "Группы: открывающие матчи (BO1)"
		"gr_main":
			return "Группы: за выход / на вылет"
	return key
