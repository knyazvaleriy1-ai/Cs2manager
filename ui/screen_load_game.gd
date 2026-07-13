extends Control
## Загрузка игры: список сейвов из папки saves/.

var _list: VBoxContainer


func _ready() -> void:
	U.add_background(self)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 60)
	margin.add_theme_constant_override("margin_right", 60)
	margin.add_theme_constant_override("margin_top", 40)
	margin.add_theme_constant_override("margin_bottom", 40)
	add_child(margin)
	var v := U.vbox(14)
	margin.add_child(v)
	var top := U.hbox(20)
	top.add_child(U.btn("← Назад", func(): Game.main.goto("menu")))
	top.add_child(U.title("ЗАГРУЗИТЬ ИГРУ"))
	v.add_child(top)
	v.add_child(U.label("Папка сохранений: %s" % Game.save_dir(), 13, U.MUTED))
	_list = U.vbox(10)
	v.add_child(U.scroll(_list))
	_refresh()


func _refresh() -> void:
	for c in _list.get_children():
		c.queue_free()
	var saves := Game.list_saves()
	if saves.is_empty():
		_list.add_child(U.label("Сохранений пока нет. Начните новую игру!", 18, U.MUTED))
		return
	for s: Dictionary in saves:
		var pnl := U.panel()
		var row := U.hbox(20)
		pnl.add_child(row)
		var info := U.vbox(2)
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info.add_child(U.label(str(s["name"]), 20, U.ACCENT2))
		info.add_child(U.label("Команда: %s · Дата в игре: %s" % [s["team"], s["date_str"]], 14, U.TEXT))
		info.add_child(U.label("Файл: %s" % s["file"], 12, U.MUTED))
		row.add_child(info)
		var path := str(s["path"])
		row.add_child(U.btn("Загрузить", func(): _load(path), 16))
		row.add_child(U.btn("Удалить", func(): _delete(path), 14))
		_list.add_child(pnl)


func _load(path: String) -> void:
	if Game.load_world(path):
		Game.main.goto("career")


func _delete(path: String) -> void:
	DirAccess.remove_absolute(path)
	_refresh()
