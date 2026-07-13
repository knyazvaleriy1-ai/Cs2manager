extends Control
## Быстрый матч: выбор БД, двух команд, формата и HUD-оператора.

var _db_opt: OptionButton
var _team_a_opt: OptionButton
var _team_b_opt: OptionButton
var _bo_opt: OptionButton
var _op_opt: OptionButton
var _teams: Array = []
var _info: Label


func _ready() -> void:
	U.add_background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_top", 40)
	add_child(margin)
	var v := U.vbox(16)
	margin.add_child(v)
	var top := U.hbox(20)
	top.add_child(U.btn("← Назад", func(): Game.main.goto("menu")))
	top.add_child(U.title("БЫСТРЫЙ МАТЧ"))
	v.add_child(top)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 10)
	v.add_child(grid)
	grid.add_child(U.label("База данных:", 16, U.MUTED))
	_db_opt = OptionButton.new()
	_db_opt.add_item("Classic")
	_db_opt.add_item("Realistic 2026 (by knyazvitaliy37)")
	_db_opt.item_selected.connect(func(_i): _rebuild_world())
	grid.add_child(_db_opt)
	grid.add_child(U.label("Команда 1 (слева):", 16, U.MUTED))
	_team_a_opt = OptionButton.new()
	grid.add_child(_team_a_opt)
	grid.add_child(U.label("Команда 2:", 16, U.MUTED))
	_team_b_opt = OptionButton.new()
	grid.add_child(_team_b_opt)
	grid.add_child(U.label("Формат:", 16, U.MUTED))
	_bo_opt = OptionButton.new()
	_bo_opt.add_item("BO1")
	_bo_opt.add_item("BO3")
	_bo_opt.add_item("BO5")
	_bo_opt.select(1)
	grid.add_child(_bo_opt)
	grid.add_child(U.label("HUD турнирного оператора:", 16, U.MUTED))
	_op_opt = OptionButton.new()
	for op in ["BEAST", "ESA", "ROMA", "FLTV"]:
		_op_opt.add_item(op)
	grid.add_child(_op_opt)
	_info = U.label("", 14, U.MUTED)
	v.add_child(_info)
	v.add_child(U.btn("НАЧАТЬ МАТЧ", _start, 22))
	_rebuild_world()


func _rebuild_world() -> void:
	var path := "res://data/db_classic.json" if _db_opt.selected == 0 else "res://data/db_realistic.json"
	var db := DB.load_db_file(path)
	Game.world = DB.build_world(db)
	Game.world["quick"] = true
	_teams = Game.world["teams"].duplicate()
	_teams.sort_custom(func(a, b): return DB.team_strength(a) > DB.team_strength(b))
	_team_a_opt.clear()
	_team_b_opt.clear()
	for t: Dictionary in _teams:
		var lbl := "%s [%s] · %.1f" % [t["name"], t["tag"], DB.team_strength(t)]
		_team_a_opt.add_item(lbl)
		_team_b_opt.add_item(lbl)
	if _teams.size() > 1:
		_team_b_opt.select(1)
	_info.text = "Команд в базе: %d (1 из БД + сгенерированные соперники)" % _teams.size()


func _start() -> void:
	var a: Dictionary = _teams[_team_a_opt.selected]
	var b: Dictionary = _teams[_team_b_opt.selected]
	if int(a["id"]) == int(b["id"]):
		_info.text = "Выберите две разные команды!"
		return
	var bo := [1, 3, 5][_bo_opt.selected]
	Game.main.goto("match", {
		"mode": "quick",
		"team_a": int(a["id"]),
		"team_b": int(b["id"]),
		"bo": bo,
		"operator": _op_opt.get_item_text(_op_opt.selected),
	})
