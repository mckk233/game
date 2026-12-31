extends Node
func _ready():
	for f in ["meshkit","modules","levelgen","levelbuild","loot","player","monster","ui","hud","menu","game","main"]: load("res://scripts/%s.gd" % f)
	get_tree().quit()
