extends "res://scripts/main.gd"
## 3D version: same game state, upgrades, UI and saving as the 2D version,
## but the dungeon is a 3D room the player walks through in first person (dungeon_3d.gd).

const Dungeon3D := preload("res://scripts/dungeon_3d.gd")


func _init() -> void:
	# Own save file, so the 3D test does not mix with the 2D progress.
	save_path = "user://savegame_3d.json"
	other_scene = "res://main.tscn"
	other_scene_label = "Zur 2D-Version wechseln"


func _create_dungeon() -> Node:
	var d := Dungeon3D.new()
	d.view_center = _stage_rect().get_center()  # crosshair in the middle of the visible dungeon
	return d


func _unhandled_key_input(event: InputEvent) -> void:
	# Space or Enter lets the next hero in, so the mouse is not needed for it.
	if event.pressed and not event.echo and action_button.visible:
		if event.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
			_on_action_pressed()


func _on_goddess_ready() -> void:
	super._on_goddess_ready()
	action_button.text = "Held hereinlassen! (Leertaste)"


func _on_action_pressed() -> void:
	super._on_action_pressed()
	dungeon.set_mouse_look(true)


func _stage_rect() -> Rect2:
	# Everything left of the upgrade panel and below the top bar.
	return Rect2(0, 64, 930, 656)


func _intro_text() -> String:
	return Data.GODDESS_INTRO_3D


func _apply_upgrades() -> void:
	# Same upgrades as in 2D, converted from pixels to meters.
	dungeon.broom_radius = 1.1 + 0.18 * levels["radius"]
	dungeon.broom_power = pow(1.3, levels["power"])
	dungeon.helper_power = 0.6 * pow(1.25, levels["helper_skill"])
	dungeon.helper_speed = 2.0 + 0.3 * levels["helper_skill"]
	dungeon.value_mult = _value_mult()
	dungeon.set_helper_count(levels["helpers"])
