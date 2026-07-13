extends Control
## Главный менеджер экранов. Все экраны создаются кодом и сменяются здесь.

const SCREENS := {
	"splash": "res://ui/screen_splash.gd",
	"menu": "res://ui/screen_menu.gd",
	"new_game": "res://ui/screen_new_game.gd",
	"create_db": "res://ui/screen_create_db.gd",
	"load_game": "res://ui/screen_load_game.gd",
	"quick_match": "res://ui/screen_quick_match.gd",
	"career": "res://ui/screen_career.gd",
	"match": "res://ui/screen_match.gd",
	"tournament": "res://ui/screen_tournament.gd",
}

var current_screen: Control = null


func _ready() -> void:
	Game.main = self
	goto("splash")


func goto(screen_name: String, args: Dictionary = {}) -> void:
	if current_screen != null:
		current_screen.queue_free()
		current_screen = null
	var script: GDScript = load(SCREENS[screen_name])
	var screen: Control = script.new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	if screen.has_method("setup"):
		screen.setup(args)
	add_child(screen)
	current_screen = screen
