extends Control
## Новая игра: выбор базы данных (Classic / Realistic 2026 / своя),
## проверка интернета для Realistic, анимация загрузки, выбор команды.

var _step := "db"
var _db: Dictionary = {}
var _content: VBoxContainer
var _loading := false
var _loaded_mb := 0.0
var _progress: ProgressBar
var _progress_label: Label
var _status: Label


func setup(args: Dictionary) -> void:
	var st := String(args.get("step", ""))
	if (st == "start" or st == "team") and not Game.world.is_empty():
		_step = st


func _ready() -> void:
	U.add_background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	_content = U.vbox(16)
	margin.add_child(_content)
	_render()


func _render() -> void:
	for c in _content.get_children():
		c.queue_free()
	match _step:
		"db":
			_render_db_select()
		"team":
			_render_team_select()
		"start":
			_render_start()


func _header(text: String) -> void:
	var top := U.hbox(20)
	var back := U.btn("← Назад", _on_back)
	top.add_child(back)
	top.add_child(U.title(text))
	_content.add_child(top)


func _on_back() -> void:
	match _step:
		"db":
			Game.main.goto("menu")
		"team":
			_step = "db"
			_render()
		"start":
			_step = "team"
			_render()


# ============================== ШАГ 1: БАЗА ДАННЫХ ==============================

func _render_db_select() -> void:
	_header("НОВАЯ ИГРА — ВЫБОР БАЗЫ ДАННЫХ")
	var cards := U.hbox(24)
	cards.alignment = BoxContainer.ALIGNMENT_CENTER
	_content.add_child(cards)
	# Classic
	var c1 := _db_card("CLASSIC", "Переименованные команды, другие логотипы,\nигроки с другими никнеймами.\nYellow Bees, Zewo, rope и другие.", "Встроенная база", U.ACCENT)
	c1.add_child(U.btn("Выбрать Classic", _pick_classic, 18))
	cards.add_child(_card_wrap(c1))
	# Realistic
	var c2 := _db_card("REALISTIC 2026", "Мод, где все команды реальные.\nVitality, настоящие ники и составы.\nТребуется подключение к интернету.", "38 МБ · by knyazvitaliy37", U.GOLD)
	c2.add_child(U.btn("Скачать и выбрать", _pick_realistic, 18))
	cards.add_child(_card_wrap(c2))
	# Своя БД
	var c3 := _db_card("СВОЯ БАЗА ДАННЫХ", "Загрузите свою базу из файла JSON\nиз папки databases, либо создайте новую:\nкоманда, игроки, бюджет, репутация.", "Папка: databases/", U.GREEN)
	var files := _list_custom_dbs()
	for f: String in files:
		c3.add_child(U.btn("Загрузить: %s" % f.get_file(), func(): _pick_custom(f), 15))
	if files.is_empty():
		c3.add_child(U.label("(своих баз пока нет)", 13, U.MUTED))
	c3.add_child(U.btn("+ Создать свою БД", func(): Game.main.goto("create_db", {"mode": "db"}), 16))
	cards.add_child(_card_wrap(c3))
	# Статус/прогресс загрузки Realistic
	_status = U.label("", 16, U.RED)
	_content.add_child(_status)
	_progress = ProgressBar.new()
	_progress.min_value = 0
	_progress.max_value = 38.0
	_progress.custom_minimum_size = Vector2(500, 26)
	_progress.visible = false
	_content.add_child(_progress)
	_progress_label = U.label("", 14, U.MUTED)
	_content.add_child(_progress_label)


func _card_wrap(inner: Control) -> Control:
	var p := U.panel(U.PANEL, 14)
	p.custom_minimum_size = Vector2(420, 340)
	p.add_child(inner)
	return p


func _db_card(title: String, desc: String, sub: String, color: Color) -> VBoxContainer:
	var v := U.vbox(10)
	v.add_child(U.label(title, 26, color))
	var d := U.label(desc, 14, U.TEXT)
	v.add_child(d)
	v.add_child(U.label(sub, 13, U.MUTED))
	v.add_child(U.spacer())
	return v


func _list_custom_dbs() -> Array:
	var out: Array = []
	var dir := DirAccess.open(Game.db_dir())
	if dir == null:
		return out
	dir.list_dir_begin()
	var f := dir.get_next()
	while f != "":
		if not dir.current_is_dir() and f.ends_with(".json"):
			out.append(Game.db_dir().path_join(f))
		f = dir.get_next()
	dir.list_dir_end()
	return out


func _pick_classic() -> void:
	var db := DB.load_db_file("res://data/db_classic.json")
	if not db.is_empty():
		_apply_db(db)


func _pick_custom(path: String) -> void:
	var db := DB.load_db_file(path)
	if db.is_empty():
		_status.text = "Не удалось прочитать базу данных: " + path.get_file()
		return
	_apply_db(db)


func _pick_realistic() -> void:
	if _loading:
		return
	_loading = true
	_status.add_theme_color_override("font_color", U.MUTED)
	_status.text = "Проверка подключения к интернету..."
	var http := HTTPRequest.new()
	http.timeout = 6.0
	add_child(http)
	http.request_completed.connect(_on_net_check.bind(http))
	var err := http.request("https://www.gstatic.com/generate_204")
	if err != OK:
		_net_fail()


func _on_net_check(result: int, _code: int, _headers: PackedStringArray, _body: PackedByteArray, http: HTTPRequest) -> void:
	http.queue_free()
	if result != HTTPRequest.RESULT_SUCCESS:
		_net_fail()
		return
	# Интернет есть: анимация загрузки мода (38 МБ)
	_status.add_theme_color_override("font_color", U.GREEN)
	_status.text = "Подключение установлено. Загрузка Realistic 2026 by knyazvitaliy37..."
	_progress.visible = true
	_loaded_mb = 0.0


func _net_fail() -> void:
	_loading = false
	_status.add_theme_color_override("font_color", U.RED)
	_status.text = "Нет подключения к интернету! Realistic 2026 недоступен — выберите Classic."


func _process(delta: float) -> void:
	if _progress == null or not is_instance_valid(_progress) or not _progress.visible:
		return
	_loaded_mb = minf(38.0, _loaded_mb + delta * (6.0 + randf() * 8.0))
	_progress.value = _loaded_mb
	_progress_label.text = "Загружено %.1f / 38.0 МБ" % _loaded_mb
	if _loaded_mb >= 38.0:
		_progress.visible = false
		_loading = false
		var db := DB.load_db_file("res://data/db_realistic.json")
		if not db.is_empty():
			_apply_db(db)


func _apply_db(db: Dictionary) -> void:
	_db = db
	Game.world = DB.build_world(db)
	_step = "team"
	_render()


# ============================== ШАГ 2: КОМАНДА ==============================

func _render_team_select() -> void:
	_header("ВЫБОР КОМАНДЫ")
	_content.add_child(U.label("База данных: %s" % Game.world.get("db_name", "?"), 16, U.MUTED))
	var cards := U.hbox(24)
	_content.add_child(cards)
	for t: Dictionary in Game.world["teams"]:
		if bool(t.get("placeholder", true)):
			continue
		var v := U.vbox(8)
		v.add_child(U.label("%s [%s]" % [t["name"], t["tag"]], 24, Color(String(t["color"]))))
		v.add_child(U.label("Средний рейтинг: %.1f" % DB.team_strength(t), 15, U.TEXT))
		v.add_child(U.label("Бюджет: %s" % Game.money_str(t["budget"]), 15, U.TEXT))
		v.add_child(U.label("Репутация: %d/200" % int(t["reputation"]), 15, U.TEXT))
		v.add_child(U.label("Best map: %s · Permban: %s" % [Maps.display(t["best_map"]), Maps.display(t["permban"])], 13, U.MUTED))
		for p: Dictionary in t["players"]:
			v.add_child(U.label("  %s %s — %d (POT %d) · %s" % [U.country_flag(p["country"]), p["nick"], int(p["rating"]), int(p["potential"]), _role_name(p["role"])], 13, U.TEXT))
		var tid := int(t["id"])
		v.add_child(U.btn("Управлять этой командой", func(): _choose_team(tid), 16))
		var pnl := U.panel()
		pnl.add_child(v)
		cards.add_child(pnl)
	# Создание своей команды
	var cv := U.vbox(10)
	cv.add_child(U.label("СВОЯ КОМАНДА", 24, U.GREEN))
	cv.add_child(U.label("Создайте команду с нуля:\nигроки, роли, бюджет, репутация.", 14, U.TEXT))
	cv.add_child(U.spacer())
	cv.add_child(U.btn("+ Создать свою команду", func(): Game.main.goto("create_db", {"mode": "career_team"}), 16))
	var cpnl := U.panel()
	cpnl.custom_minimum_size = Vector2(320, 200)
	cpnl.add_child(cv)
	cards.add_child(cpnl)


func _role_name(role: String) -> String:
	match role:
		"sniper":
			return "Sniper"
		"igl":
			return "IGL"
		"igl_sniper":
			return "IGL-Sniper"
		"entry":
			return "Entry"
		"lurker":
			return "Lurker"
		"support":
			return "Support"
		"second_star":
			return "2nd Star"
	return role


func _choose_team(team_id: int) -> void:
	Game.world["player_team_id"] = team_id
	_step = "start"
	_render()


# ============================== ШАГ 3: СТАРТ ==============================

var _save_name_edit: LineEdit


func _render_start() -> void:
	_header("СТАРТ КАРЬЕРЫ")
	var team := Game.get_player_team()
	var v := U.vbox(14)
	_content.add_child(v)
	v.add_child(U.label("Команда: %s [%s]" % [team["name"], team["tag"]], 24, Color(String(team["color"]))))
	v.add_child(U.label("Дата начала: 1 января 2026 года", 18, U.TEXT))
	v.add_child(U.label("Название сохранения:", 15, U.MUTED))
	_save_name_edit = U.line_edit("Название сейва", str(team["tag"]) + "_2026")
	_save_name_edit.custom_minimum_size = Vector2(400, 40)
	v.add_child(_save_name_edit)
	v.add_child(U.btn("НАЧАТЬ КАРЬЕРУ", _start_career, 22))


func _start_career() -> void:
	Game.world["save_name"] = _save_name_edit.text.strip_edges()
	if Game.world["save_name"] == "":
		Game.world["save_name"] = "career"
	Career.start(Game.world)
	Game.save_world()
	Game.main.goto("career")
