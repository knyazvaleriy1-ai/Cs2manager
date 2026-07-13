extends Control
## Создание своей БД (файл JSON) или своей команды в карьере.
## mode = "db" | "career_team"

var _mode := "db"
var _db_name_edit: LineEdit
var _team_name: LineEdit
var _team_tag: LineEdit
var _team_country: LineEdit
var _team_budget: LineEdit
var _team_rep: LineEdit
var _color_opt: OptionButton
var _best_opt: OptionButton
var _perm_opt: OptionButton
var _lineup_opt: OptionButton
var _player_rows: Array = []
var _coach_row: Dictionary = {}
var _error: Label

const COLORS := [["Фиолетовый", "#8b5cf6"], ["Жёлтый", "#f5c542"], ["Красный", "#e74c3c"],
	["Синий", "#3498db"], ["Зелёный", "#2ecc71"], ["Оранжевый", "#e67e22"], ["Розовый", "#fd79a8"]]


func setup(args: Dictionary) -> void:
	_mode = String(args.get("mode", "db"))


func _ready() -> void:
	U.add_background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 50)
	margin.add_theme_constant_override("margin_right", 50)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 30)
	add_child(margin)
	var outer := U.vbox(12)
	margin.add_child(outer)
	var top := U.hbox(20)
	top.add_child(U.btn("← Назад", _on_back))
	var title := "СОЗДАНИЕ СВОЕЙ БАЗЫ ДАННЫХ" if _mode == "db" else "СОЗДАНИЕ СВОЕЙ КОМАНДЫ"
	top.add_child(U.title(title, 28))
	outer.add_child(top)
	var form := U.vbox(10)
	outer.add_child(U.scroll(form))
	# Имя БД
	if _mode == "db":
		form.add_child(U.label("Название базы данных:", 15, U.MUTED))
		_db_name_edit = U.line_edit("Моя база", "MyDatabase")
		form.add_child(_db_name_edit)
	# Команда
	form.add_child(U.label("КОМАНДА", 20, U.ACCENT))
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 8)
	form.add_child(grid)
	grid.add_child(U.label("Название", 13, U.MUTED))
	grid.add_child(U.label("Тег", 13, U.MUTED))
	grid.add_child(U.label("Страна (код)", 13, U.MUTED))
	grid.add_child(U.label("Цвет", 13, U.MUTED))
	_team_name = U.line_edit("Название", "My Team")
	_team_tag = U.line_edit("TAG", "MYT")
	_team_country = U.line_edit("XX", "EU")
	_color_opt = OptionButton.new()
	for c: Array in COLORS:
		_color_opt.add_item(c[0])
	grid.add_child(_team_name)
	grid.add_child(_team_tag)
	grid.add_child(_team_country)
	grid.add_child(_color_opt)
	grid.add_child(U.label("Бюджет $", 13, U.MUTED))
	grid.add_child(U.label("Репутация (0-200)", 13, U.MUTED))
	grid.add_child(U.label("Best map", 13, U.MUTED))
	grid.add_child(U.label("Permban", 13, U.MUTED))
	_team_budget = U.line_edit("500000", "500000")
	_team_rep = U.line_edit("100", "100")
	_best_opt = OptionButton.new()
	_perm_opt = OptionButton.new()
	for m in Maps.DEFAULT_ACTIVE:
		_best_opt.add_item(Maps.display(m))
		_perm_opt.add_item(Maps.display(m))
	_perm_opt.select(4)
	grid.add_child(_team_budget)
	grid.add_child(_team_rep)
	grid.add_child(_best_opt)
	grid.add_child(_perm_opt)
	# Тип состава
	var lu := U.hbox(10)
	lu.add_child(U.label("Тип состава:", 15, U.MUTED))
	_lineup_opt = OptionButton.new()
	_lineup_opt.add_item("Classic (Sniper, IGL, Entry, Lurker, Support)")
	_lineup_opt.add_item("IGL Awper (IGL-Sniper, Entry, 2nd Star, Lurker, Support)")
	_lineup_opt.add_item("No Awper (−2 рейтинга всем)")
	_lineup_opt.item_selected.connect(_on_lineup_changed)
	lu.add_child(_lineup_opt)
	form.add_child(lu)
	# Игроки
	form.add_child(U.label("ИГРОКИ (рейтинг 1-99, у IGL — лидерство 1-10)", 20, U.ACCENT))
	var pgrid := GridContainer.new()
	pgrid.columns = 8
	pgrid.add_theme_constant_override("h_separation", 10)
	pgrid.add_theme_constant_override("v_separation", 6)
	form.add_child(pgrid)
	for h in ["Роль", "Ник", "Имя Фамилия", "Страна", "Возраст", "Рейтинг", "Потенциал", "Зарплата/мес"]:
		pgrid.add_child(U.label(h, 13, U.MUTED))
	_player_rows = []
	for i in range(5):
		var row := {
			"role_label": U.label("", 14, U.ACCENT2),
			"nick": U.line_edit("nick", "player%d" % (i + 1)),
			"name": U.line_edit("Имя Фамилия", "Name Surname"),
			"cc": U.line_edit("XX", "EU"),
			"age": U.line_edit("возраст", "22"),
			"rating": U.line_edit("70", "70"),
			"pot": U.line_edit("80", "80"),
			"salary": U.line_edit("10000", "10000"),
		}
		_player_rows.append(row)
		pgrid.add_child(row["role_label"])
		pgrid.add_child(row["nick"])
		pgrid.add_child(row["name"])
		pgrid.add_child(row["cc"])
		pgrid.add_child(row["age"])
		pgrid.add_child(row["rating"])
		pgrid.add_child(row["pot"])
		pgrid.add_child(row["salary"])
	_update_role_labels()
	# Тренер
	form.add_child(U.label("ТРЕНЕР (даёт +5% своего рейтинга каждому игроку)", 20, U.ACCENT))
	var cgrid := GridContainer.new()
	cgrid.columns = 6
	cgrid.add_theme_constant_override("h_separation", 10)
	form.add_child(cgrid)
	for h in ["Ник", "Имя Фамилия", "Страна", "Возраст", "Рейтинг", "Зарплата/мес"]:
		cgrid.add_child(U.label(h, 13, U.MUTED))
	_coach_row = {
		"nick": U.line_edit("coach", "coach1"),
		"name": U.line_edit("Имя Фамилия", "Coach Name"),
		"cc": U.line_edit("XX", "EU"),
		"age": U.line_edit("35", "35"),
		"rating": U.line_edit("60", "60"),
		"salary": U.line_edit("8000", "8000"),
	}
	for key in ["nick", "name", "cc", "age", "rating", "salary"]:
		cgrid.add_child(_coach_row[key])
	_error = U.label("", 15, U.RED)
	form.add_child(_error)
	var save_text := "💾 Сохранить базу данных" if _mode == "db" else "✔ Создать команду и продолжить"
	form.add_child(U.btn(save_text, _on_save, 20))


func _on_back() -> void:
	if _mode == "career_team":
		Game.main.goto("new_game", {"step": "team"})
	else:
		Game.main.goto("new_game")


func _lineup_key() -> String:
	match _lineup_opt.selected:
		1:
			return "igl_awper"
		2:
			return "no_awper"
	return "classic"


func _on_lineup_changed(_idx: int) -> void:
	_update_role_labels()


func _update_role_labels() -> void:
	var roles := DB.roles_for_lineup(_lineup_key())
	for i in range(5):
		_player_rows[i]["role_label"].text = _pretty_role(roles[i])


func _pretty_role(r: String) -> String:
	match r:
		"sniper":
			return "Sniper"
		"igl":
			return "IGL ©"
		"igl_sniper":
			return "IGL-Sniper ©"
		"entry":
			return "Entry"
		"lurker":
			return "Lurker"
		"support":
			return "Support"
		"second_star":
			return "2nd Star"
	return r


func _map_id_at(idx: int) -> String:
	return Maps.DEFAULT_ACTIVE[idx]


func _build_team() -> Dictionary:
	var roles := DB.roles_for_lineup(_lineup_key())
	var players: Array = []
	for i in range(5):
		var row: Dictionary = _player_rows[i]
		var role: String = roles[i]
		var is_igl := role == "igl" or role == "igl_sniper"
		var rating := clampi(int(row["rating"].text), 1, 99)
		players.append({
			"nick": row["nick"].text.strip_edges(),
			"real_name": row["name"].text.strip_edges(),
			"country": row["cc"].text.strip_edges().to_upper(),
			"age": clampi(int(row["age"].text), 14, 45),
			"rating": rating,
			"potential": clampi(maxi(int(row["pot"].text), rating), 1, 99),
			"role": role,
			"reputation": clampi(int(_team_rep.text), 0, 200),
			"salary": maxi(0, int(row["salary"].text)),
			"contract_until": {"y": 2028, "m": 12},
			"is_captain": is_igl,
			"leadership": 8 if is_igl else 0,
		})
	var best := _map_id_at(_best_opt.selected)
	var perm := _map_id_at(_perm_opt.selected)
	return {
		"name": _team_name.text.strip_edges(),
		"tag": _team_tag.text.strip_edges().to_upper(),
		"color": COLORS[_color_opt.selected][1],
		"country": _team_country.text.strip_edges().to_upper(),
		"budget": maxi(0, int(_team_budget.text)),
		"reputation": clampi(int(_team_rep.text), 0, 200),
		"best_map": best,
		"permban": perm,
		"lineup_type": _lineup_key(),
		"players": players,
		"coach": {
			"nick": _coach_row["nick"].text.strip_edges(),
			"real_name": _coach_row["name"].text.strip_edges(),
			"country": _coach_row["cc"].text.strip_edges().to_upper(),
			"age": clampi(int(_coach_row["age"].text), 18, 70),
			"rating": clampi(int(_coach_row["rating"].text), 1, 99),
			"potential": 99,
			"role": "coach",
			"reputation": clampi(int(_team_rep.text), 0, 200),
			"salary": maxi(0, int(_coach_row["salary"].text)),
			"contract_until": {"y": 2028, "m": 12},
		},
	}


func _on_save() -> void:
	var team := _build_team()
	if String(team["name"]) == "" or String(team["tag"]) == "":
		_error.text = "Укажите название и тег команды!"
		return
	if team["best_map"] == team["permban"]:
		_error.text = "Best map и Permban не могут совпадать!"
		return
	if _mode == "db":
		var db_name := _db_name_edit.text.strip_edges()
		if db_name == "":
			_error.text = "Укажите название базы данных!"
			return
		var payload := {
			"meta": {"name": db_name, "author": "user", "type": "custom", "fake_size_mb": 0},
			"teams": [team],
		}
		var path := Game.db_dir().path_join(db_name.validate_filename() + ".json")
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f == null:
			_error.text = "Не удалось записать файл: " + path
			return
		f.store_string(JSON.stringify(payload, "\t"))
		f.close()
		Game.main.goto("new_game")
	else:
		# Добавляем команду в уже созданный мир и делаем её командой пользователя
		var world := Game.world
		var new_id: int = world["teams"].size()
		var full := DB._team_from_db(team, new_id, 5000)
		world["teams"].append(full)
		world["player_team_id"] = new_id
		# Стартовый FMP скромный: новую команду ещё никто не знает
		full["fmp"] = 30
		Game.main.goto("new_game", {"step": "start"})
