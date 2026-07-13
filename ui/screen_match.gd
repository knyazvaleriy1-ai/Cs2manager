extends Control
## Экран матча: анимация MAP VETO, HUD в стиле турнирного оператора,
## реплей раундов, итоговая таблица с FLTV-рейтингами.

## Скины HUD разных турнирных операторов.
const SKINS := {
	"BEAST": {"bg": Color("#04140c"), "accent": Color("#19f596"), "panel": Color("#0a2417")},
	"ESA": {"bg": Color("#141414"), "accent": Color("#ffb400"), "panel": Color("#242018")},
	"ROMA": {"bg": Color("#180b08"), "accent": Color("#ff5533"), "panel": Color("#2a120c")},
	"FLTV": {"bg": Color("#120d1d"), "accent": Color("#a78bfa"), "panel": Color("#221737")},
}

var _args: Dictionary = {}
var _res: Dictionary = {}
var _team_a: Dictionary = {}
var _team_b: Dictionary = {}
var _skin: Dictionary = {}
var _phase := "veto"  # veto -> map -> result
var _timer := 0.0
var _speed := 1.0
var _veto_i := 0
var _map_i := 0
var _round_i := 0
var _live_kd := {}
var _reported := false

var _speed_btn: Button
var _veto_box: VBoxContainer
var _hud: VBoxContainer
var _score_lbl: Label
var _map_lbl: Label
var _round_lbl: Label
var _feed: VBoxContainer
var _econ_row: HBoxContainer
var _table_holder: VBoxContainer


func setup(args: Dictionary) -> void:
	_args = args


func _ready() -> void:
	_team_a = Game.get_team(int(_args["team_a"]))
	_team_b = Game.get_team(int(_args["team_b"]))
	var op := String(_args.get("operator", "FLTV"))
	_skin = SKINS.get(op, SKINS["FLTV"])
	var bg := ColorRect.new()
	bg.color = _skin["bg"]
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Симулируем серию заранее, потом красиво проигрываем
	var apply_stats: bool = String(_args.get("mode", "quick")) == "career"
	_res = MatchEngine.play_series(_team_a, _team_b, int(_args["bo"]), Game.world["map_pool"]["active"], Game.rng, apply_stats)
	for ti in range(2):
		var team: Dictionary = [_team_a, _team_b][ti]
		for p: Dictionary in team["players"]:
			_live_kd[str(p["id"])] = {"nick": p["nick"], "team_idx": ti, "k": 0, "d": 0}
	_build_ui(op)


func _build_ui(op: String) -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 40)
	margin.add_theme_constant_override("margin_right", 40)
	margin.add_theme_constant_override("margin_top", 24)
	margin.add_theme_constant_override("margin_bottom", 24)
	add_child(margin)
	var v := U.vbox(12)
	margin.add_child(v)
	# Шапка оператора
	var head := U.hbox(16)
	v.add_child(head)
	head.add_child(U.label(op + " ", 26, _skin["accent"]))
	var title := String(_args.get("title", "Showmatch"))
	head.add_child(U.label(title, 20, U.MUTED))
	head.add_child(U.spacer(false))
	_speed_btn = U.btn("Скорость: 1x", _toggle_speed, 14)
	head.add_child(_speed_btn)
	head.add_child(U.btn("Пропустить ▶▶", _skip_to_result, 14))
	# Табло
	var board := U.panel(_skin["panel"], 12)
	v.add_child(board)
	var brow := U.hbox(30)
	board.add_child(brow)
	brow.alignment = BoxContainer.ALIGNMENT_CENTER
	var a_lbl := U.label("%s" % _team_a["tag"], 40, Color(String(_team_a["color"])))
	_score_lbl = U.label("0 : 0", 44, _skin["accent"])
	var b_lbl := U.label("%s" % _team_b["tag"], 40, Color(String(_team_b["color"])))
	brow.add_child(a_lbl)
	brow.add_child(_score_lbl)
	brow.add_child(b_lbl)
	_map_lbl = U.label("MAP VETO", 18, U.MUTED)
	_map_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(_map_lbl)
	_round_lbl = U.label("", 16, U.TEXT)
	v.add_child(_round_lbl)
	_econ_row = U.hbox(30)
	v.add_child(_econ_row)
	# Зона вето / кил-фида
	_veto_box = U.vbox(6)
	v.add_child(_veto_box)
	_feed = U.vbox(4)
	v.add_child(_feed)
	_table_holder = U.vbox(8)
	v.add_child(U.scroll(_table_holder))


func _toggle_speed() -> void:
	if _speed == 1.0:
		_speed = 2.0
	elif _speed == 2.0:
		_speed = 4.0
	else:
		_speed = 1.0
	_speed_btn.text = "Скорость: %dx" % int(_speed)


func _process(delta: float) -> void:
	if _phase == "result":
		return
	_timer += delta * _speed
	match _phase:
		"veto":
			if _timer >= 0.9:
				_timer = 0.0
				_show_next_veto()
		"map":
			if _timer >= 0.45:
				_timer = 0.0
				_show_next_round()


func _show_next_veto() -> void:
	var steps: Array = _res["veto"]
	if _veto_i >= steps.size():
		_phase = "map"
		_map_i = 0
		_round_i = 0
		_start_map()
		return
	var s: Dictionary = steps[_veto_i]
	_veto_i += 1
	var row := U.hbox(10)
	var who := "—"
	var color := U.MUTED
	if int(s["team"]) == 0:
		who = str(_team_a["tag"])
		color = Color(String(_team_a["color"]))
	elif int(s["team"]) == 1:
		who = str(_team_b["tag"])
		color = Color(String(_team_b["color"]))
	var action := String(s["action"])
	var act_lbl: Label
	match action:
		"ban":
			act_lbl = U.label("BAN", 18, U.RED)
		"pick":
			act_lbl = U.label("PICK", 18, U.GREEN)
		_:
			act_lbl = U.label("DECIDER", 18, U.GOLD)
	row.add_child(U.label(who, 18, color))
	row.add_child(act_lbl)
	row.add_child(U.label(Maps.display(String(s["map"])), 18, U.TEXT))
	_veto_box.add_child(row)


func _start_map() -> void:
	for c in _veto_box.get_children():
		c.queue_free()
	for c in _feed.get_children():
		c.queue_free()
	if _map_i >= _res["maps"].size():
		_skip_to_result()
		return
	var mres: Dictionary = _res["maps"][_map_i]
	var picked := ""
	if int(mres["picked_by"]) == 0:
		picked = " (пик %s)" % _team_a["tag"]
	elif int(mres["picked_by"]) == 1:
		picked = " (пик %s)" % _team_b["tag"]
	_map_lbl.text = "Карта %d: %s%s" % [_map_i + 1, Maps.display(String(mres["map"])), picked]
	_round_i = 0
	_update_score_label()


func _update_score_label() -> void:
	var maps_score := [0, 0]
	for i in range(_map_i):
		maps_score[int(_res["maps"][i]["winner"])] += 1
	if _map_i < _res["maps"].size() and _round_i > 0:
		var mres: Dictionary = _res["maps"][_map_i]
		var r: Dictionary = mres["rounds"][_round_i - 1]
		_score_lbl.text = "%d (%d)  :  (%d) %d" % [maps_score[0], r["score"][0], r["score"][1], maps_score[1]]
	else:
		_score_lbl.text = "%d (0)  :  (0) %d" % [maps_score[0], maps_score[1]]


func _show_next_round() -> void:
	var mres: Dictionary = _res["maps"][_map_i]
	var rounds: Array = mres["rounds"]
	if _round_i >= rounds.size():
		_map_i += 1
		_start_map()
		return
	var r: Dictionary = rounds[_round_i]
	_round_i += 1
	_update_score_label()
	var kind := ""
	if bool(r["pistol"]):
		kind = " · ПИСТОЛЕТНЫЙ"
	_round_lbl.text = "Раунд %d%s · %s: %s | %s: %s" % [
		int(r["n"]), kind,
		_team_a["tag"], _buy_name(String(r["buys"][0])),
		_team_b["tag"], _buy_name(String(r["buys"][1])),
	]
	_draw_econ(r)
	# Кил-фид раунда
	for c in _feed.get_children():
		c.queue_free()
	for k: Dictionary in r["kills"]:
		var row := U.hbox(8)
		var kcol: Color = Color(String(_team_a["color"])) if int(k["k_team"]) == 0 else Color(String(_team_b["color"]))
		var vcol: Color = Color(String(_team_a["color"])) if int(k["v_team"]) == 0 else Color(String(_team_b["color"]))
		var tagline := "⚡ ENTRY" if bool(k["entry"]) else ""
		row.add_child(U.label(str(k["k_nick"]), 15, kcol))
		row.add_child(U.label("⟶", 14, U.MUTED))
		row.add_child(U.label(str(k["v_nick"]), 15, vcol))
		if tagline != "":
			row.add_child(U.label(tagline, 12, U.GOLD))
		row.add_child(U.label("(%d HP)" % int(k["hp_left"]), 12, U.MUTED))
		_feed.add_child(row)
		var kd: Dictionary = _live_kd.get(String(k["k_pid"]), {})
		if not kd.is_empty():
			kd["k"] = int(kd["k"]) + 1
		var vd: Dictionary = _live_kd.get(String(k["v_pid"]), {})
		if not vd.is_empty():
			vd["d"] = int(vd["d"]) + 1
	var winner_tag: String = _team_a["tag"] if int(r["winner"]) == 0 else _team_b["tag"]
	_feed.add_child(U.label("Раунд забирает %s" % winner_tag, 14, _skin["accent"]))


func _buy_name(buy: String) -> String:
	match buy:
		"eco":
			return "ECO"
		"force":
			return "FORCE"
		"pistol":
			return "PISTOL"
	return "FULL BUY"


func _draw_econ(r: Dictionary) -> void:
	for c in _econ_row.get_children():
		c.queue_free()
	for ti in range(2):
		var box := U.hbox(4)
		var team: Dictionary = [_team_a, _team_b][ti]
		box.add_child(U.label(str(team["tag"]), 13, U.MUTED))
		var state := int(r["econ"][ti])
		for i in range(4):
			var bar := ColorRect.new()
			bar.custom_minimum_size = Vector2(26, 10)
			bar.color = _skin["accent"] if i < state else Color("#333344")
			box.add_child(bar)
		box.add_child(U.label(Economy.STATE_NAMES[state], 12, U.MUTED))
		_econ_row.add_child(box)


func _skip_to_result() -> void:
	_phase = "result"
	_map_lbl.text = ""
	_round_lbl.text = ""
	for holder in [_veto_box, _feed, _econ_row]:
		for c in holder.get_children():
			c.queue_free()
	var score: Array = _res["score"]
	_score_lbl.text = "%d : %d" % [score[0], score[1]]
	var winner: Dictionary = _team_a if int(_res["winner"]) == 0 else _team_b
	_table_holder.add_child(U.label("ПОБЕДИТЕЛЬ: %s" % winner["name"], 30, U.GOLD))
	# Счёт по картам
	var maps_line := ""
	for mr: Dictionary in _res["maps"]:
		maps_line += "%s %d:%d   " % [Maps.display(String(mr["map"])), mr["score"][0], mr["score"][1]]
	_table_holder.add_child(U.label(maps_line, 16, U.TEXT))
	# Таблица игроков по FLTV
	_table_holder.add_child(U.label("РЕЙТИНГ FLTV 3.0", 20, _skin["accent"]))
	var rows: Array = []
	for pid_s: String in _res["players"]:
		var sp: Dictionary = _res["players"][pid_s]
		rows.append(sp)
	rows.sort_custom(func(a, b): return float(a["rating"]) > float(b["rating"]))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 24)
	_table_holder.add_child(grid)
	for h in ["Игрок", "Команда", "K", "D", "Rating"]:
		grid.add_child(U.label(h, 14, U.MUTED))
	for i in range(rows.size()):
		var sp: Dictionary = rows[i]
		var team: Dictionary = _team_a if int(sp["team_idx"]) == 0 else _team_b
		var color := U.GOLD if i == 0 else U.TEXT
		grid.add_child(U.label(str(sp["nick"]), 15, color))
		grid.add_child(U.label(str(team["tag"]), 15, Color(String(team["color"]))))
		grid.add_child(U.label(str(sp["kills"]), 15, color))
		grid.add_child(U.label(str(sp["deaths"]), 15, color))
		grid.add_child(U.label("%.2f" % float(sp["rating"]), 15, color))
	# Кнопки
	var btns := U.hbox(16)
	_table_holder.add_child(btns)
	if String(_args.get("mode", "quick")) == "career":
		btns.add_child(U.btn("Продолжить карьеру →", _finish_career, 18))
	else:
		btns.add_child(U.btn("Ещё матч", func(): Game.main.goto("quick_match"), 18))
		btns.add_child(U.btn("В меню", func(): Game.main.goto("menu"), 18))


func _finish_career() -> void:
	if not _reported:
		_reported = true
		var t := Tournament.find(Game.world, int(_args.get("tid", -1)))
		if not t.is_empty():
			var m := Tournament.find_match(t, int(_args.get("mid", -1)))
			if not m.is_empty() and not bool(m["played"]):
				Tournament.report_result(Game.world, t, m, _res)
		Game.save_world()
	Game.main.goto("career")
