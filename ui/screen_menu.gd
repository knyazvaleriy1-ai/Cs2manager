extends Control
## Главное меню.


func _ready() -> void:
	U.add_background(self)
	var root := U.hbox(60)
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(root)
	# Левая колонка: логотип и кнопки
	var left := U.vbox(14)
	left.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(left)
	var logo := U.label("CS2 MANAGER", 64, U.ACCENT2)
	var year := U.label("2 0 2 6", 30, U.GOLD)
	left.add_child(logo)
	left.add_child(year)
	left.add_child(U.label(" ", 20))
	var latest := Game.latest_save_path()
	var cont := U.menu_btn("▶  Загрузить последнее сохранение", _on_continue)
	cont.disabled = latest == ""
	left.add_child(cont)
	left.add_child(U.menu_btn("★  Начать новую игру", func(): Game.main.goto("new_game")))
	left.add_child(U.menu_btn("📂  Загрузить игру", func(): Game.main.goto("load_game")))
	left.add_child(U.menu_btn("⚡  Быстрый матч", func(): Game.main.goto("quick_match")))
	left.add_child(U.menu_btn("✕  Выйти из игры", func(): get_tree().quit()))
	left.add_child(U.label(" ", 8))
	left.add_child(U.label("TARHUN STUDIO © 2026  ·  v1.0.0", 13, U.MUTED))
	# Правая колонка: декоративная панель, чтобы меню не было пустым
	var right := U.panel(Color(U.PANEL.r, U.PANEL.g, U.PANEL.b, 0.85), 14)
	root.add_child(right)
	var rv := U.vbox(10)
	right.add_child(rv)
	rv.add_child(U.label("СЕЗОН 2026", 22, U.ACCENT))
	rv.add_child(U.label("Активный маппул", 15, U.MUTED))
	for m in Maps.DEFAULT_ACTIVE:
		var row := U.hbox(8)
		row.add_child(U.label("▸", 15, U.ACCENT))
		row.add_child(U.label(Maps.display(m), 15, U.TEXT))
		rv.add_child(row)
	rv.add_child(U.label(" ", 6))
	rv.add_child(U.label("Ближайшие турниры", 15, U.MUTED))
	for line in ["BEAST Bounty S1 · 13–25 января", "Roma Empire Cup I · 15–18 января", "FLTV Major Мельбурн · июнь"]:
		var row2 := U.hbox(8)
		row2.add_child(U.label("🏆", 14))
		row2.add_child(U.label(line, 14, U.TEXT))
		rv.add_child(row2)


func _on_continue() -> void:
	var latest := Game.latest_save_path()
	if latest != "" and Game.load_world(latest):
		Game.main.goto("career")
