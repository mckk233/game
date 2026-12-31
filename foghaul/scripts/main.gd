extends Node3D
var game: Game
var hud: Hud
var menu: Menu
func _ready() -> void:
	get_tree().set_auto_accept_quit(true)
	get_tree().quit_on_go_back = false
	game = Game.new()
	game.name = "Game"
	add_child(game)
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Hud.new()
	game.hud = hud
	menu = Menu.new()
	hud.setup(game)
	menu.setup(game, hud)
	cl.add_child(menu)
	cl.add_child(hud)
	Store.apply()
	for t in ["bot", "tour", "rules"]:
		for q in OS.get_cmdline_user_args():
			if q.begins_with("--" + t) and ResourceLoader.exists("res://tests/%s.gd" % t):
				var b: Node = load("res://tests/%s.gd" % t).new()
				b.main = self
				add_child(b)
				break
