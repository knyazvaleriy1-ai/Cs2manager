extends Control
## Заставка TARHUN STUDIO при запуске игры.

var _time := 0.0
var _logo: Label
var _sub: Label
var _done := false


func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Color("#0b0812")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var box := U.vbox(8)
	_logo = U.label("TARHUN", 84, U.ACCENT2)
	_logo.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub = U.label("S T U D I O", 30, U.MUTED)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_logo)
	box.add_child(_sub)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(U.center(box))
	_logo.modulate.a = 0.0
	_sub.modulate.a = 0.0


func _process(delta: float) -> void:
	_time += delta
	_logo.modulate.a = clampf(_time / 1.0, 0.0, 1.0)
	_sub.modulate.a = clampf((_time - 0.6) / 1.0, 0.0, 1.0)
	var pulse := 1.0 + sin(_time * 2.0) * 0.01
	_logo.scale = Vector2(pulse, pulse)
	if _time > 3.0:
		_finish()


func _input(event: InputEvent) -> void:
	if event is InputEventKey or event is InputEventMouseButton:
		if event.is_pressed():
			_finish()


func _finish() -> void:
	if _done:
		return
	_done = true
	Game.main.goto("menu")
