extends Node
## Game state, upgrades, UI and saving.
## Shared by the 2D version (main.tscn) and the 3D test version (main_3d.tscn, see main_3d.gd),
## which only swap out the dungeon node and a few layout details.

const Data := preload("res://scripts/game_data.gd")
const Dungeon := preload("res://scripts/dungeon.gd")

var save_path := "user://savegame.json"
# Scene and button label for switching between the 2D and the 3D version.
var other_scene := "res://main_3d.tscn"
var other_scene_label := "3D-Version testen"

const C_BG := Color(0.18, 0.15, 0.24, 0.96)
const C_ACCENT := Color(0.98, 0.78, 0.92)
const C_MANA := Color(0.72, 0.9, 1.0)

var mana := 0.0
var total_mana := 0.0
var floor_num := 1
var heroes_survived := 0
var items_cleaned := 0
var levels := {}
var hero_name := ""
var seen_intro := false

var dungeon  # dungeon.gd (2D) or dungeon_3d.gd (3D); both offer the same signals and methods
var floor_label: Label
var hero_label: Label
var mana_label: Label
var progress: ProgressBar
var progress_label: Label
var upgrade_buttons := {}
var stats_label: Label
var action_button: Button
var bubble: PanelContainer
var bubble_label: Label
var toast: Label
var room_total := 1
var save_timer := 0.0


func _ready() -> void:
	for u in Data.UPGRADES:
		levels[u["id"]] = 0
	_load()
	dungeon = _create_dungeon()
	add_child(dungeon)
	dungeon.debris_cleaned.connect(_on_debris_cleaned)
	dungeon.room_cleared.connect(_on_room_cleared)
	dungeon.hero_finished.connect(_on_hero_finished)
	dungeon.goddess_ready.connect(_on_goddess_ready)
	_build_ui()
	_apply_upgrades()
	_begin_goddess(not seen_intro)


func _process(delta: float) -> void:
	mana_label.text = Data.fmt(mana) + " Mana"
	dungeon.orb_target = mana_label.get_global_rect().get_center()
	if dungeon.state == "cleaning" or dungeon.state == "hero":
		var left: int = dungeon.remaining()
		room_total = maxi(room_total, left)
		var pct := 100.0 * (1.0 - float(left) / float(maxi(room_total, 1)))
		progress.value = pct
		progress_label.text = "Sauberkeit: %d %%  ·  noch %d Teile" % [int(pct), left]
	_refresh_buttons()
	save_timer += delta
	if save_timer > 5.0:
		save_timer = 0.0
		_save()


# ---------------------------------------------------------------- flow

func _begin_goddess(intro: bool) -> void:
	dungeon.floor_num = floor_num
	dungeon.start_goddess(intro)
	action_button.visible = false
	progress.value = 100
	progress_label.text = "Blitzblank!"
	_update_header()
	var text: String = _intro_text() if intro else Data.GODDESS_LINES[randi() % Data.GODDESS_LINES.size()]
	_show_bubble("Göttin Lumina", text)


func _on_goddess_ready() -> void:
	hero_name = Data.HERO_FIRST[randi() % Data.HERO_FIRST.size()] + ", " + Data.HERO_TITLE[randi() % Data.HERO_TITLE.size()]
	action_button.text = "Held hereinlassen!"
	action_button.visible = true


func _on_action_pressed() -> void:
	action_button.visible = false
	bubble.visible = false
	seen_intro = true
	room_total = 1
	dungeon.start_hero()
	_update_header()
	_show_toast("%s stürmt herein!" % hero_name)


func _on_hero_finished() -> void:
	room_total = dungeon.remaining()
	_show_toast("...und weg ist er. Zeit zum Aufräumen!")


func _on_room_cleared() -> void:
	var bonus := 10.0 * floor_num * _value_mult()
	mana += bonus
	total_mana += bonus
	heroes_survived += 1
	floor_num += 1
	_show_toast("Raum sauber! Göttlicher Bonus: +%s Mana" % Data.fmt(bonus))
	_save()
	_begin_goddess(false)


func _on_debris_cleaned(_pos: Vector2, value: float) -> void:
	mana += value
	total_mana += value
	items_cleaned += 1


# ---------------------------------------------------------------- overridable by the 3D version

func _create_dungeon() -> Node:
	return Dungeon.new()


## Screen area showing the dungeon; the action button, speech bubble and toasts are placed in it.
func _stage_rect() -> Rect2:
	return dungeon.room


func _intro_text() -> String:
	return Data.GODDESS_INTRO


func _switch_version() -> void:
	_save()
	get_tree().change_scene_to_file(other_scene)


# ---------------------------------------------------------------- upgrades

func _cost(u: Dictionary) -> float:
	return floor(u["base"] * pow(u["growth"], levels[u["id"]]))


func _value_mult() -> float:
	return 1.0 + 0.25 * levels["value"]


func _apply_upgrades() -> void:
	dungeon.broom_radius = 38.0 + 7.0 * levels["radius"]
	dungeon.broom_power = pow(1.3, levels["power"])
	dungeon.helper_power = 0.6 * pow(1.25, levels["helper_skill"])
	dungeon.helper_speed = 80.0 + 12.0 * levels["helper_skill"]
	dungeon.value_mult = _value_mult()
	dungeon.set_helper_count(levels["helpers"])


func _buy(id: String) -> void:
	for u in Data.UPGRADES:
		if u["id"] == id:
			var c := _cost(u)
			if mana >= c and levels[id] < u["max"]:
				mana -= c
				levels[id] += 1
				_apply_upgrades()
				_save()
			return


func _refresh_buttons() -> void:
	for u in Data.UPGRADES:
		var b: Button = upgrade_buttons[u["id"]]
		var lvl: int = levels[u["id"]]
		if lvl >= u["max"]:
			b.text = "%s  (Max)\n%s" % [u["name"], u["desc"]]
			b.disabled = true
		else:
			var c := _cost(u)
			b.text = "%s  · Stufe %d\n%s\nKosten: %s Mana" % [u["name"], lvl, u["desc"], Data.fmt(c)]
			b.disabled = mana < c
	stats_label.text = "Aufgeräumte Teile: %d\nÜberstandene Helden: %d\nMana gesamt: %s" % [items_cleaned, heroes_survived, Data.fmt(total_mana)]


# ---------------------------------------------------------------- UI

func _panel_style(color: Color, radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	var root := Control.new()
	root.size = Vector2(1280, 720)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)

	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", Color(0.96, 0.93, 1.0))
	theme.set_stylebox("normal", "Button", _panel_style(Color(0.33, 0.26, 0.45), 12))
	theme.set_stylebox("hover", "Button", _panel_style(Color(0.45, 0.35, 0.6), 12))
	theme.set_stylebox("pressed", "Button", _panel_style(Color(0.6, 0.42, 0.7), 12))
	theme.set_stylebox("disabled", "Button", _panel_style(Color(0.24, 0.21, 0.3), 12))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color(1, 0.97, 1))
	theme.set_color("font_hover_color", "Button", Color(1, 1, 1))
	theme.set_color("font_disabled_color", "Button", Color(0.62, 0.58, 0.68))
	root.theme = theme

	# Top bar
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _panel_style(C_BG, 0))
	top.position = Vector2(0, 0)
	top.size = Vector2(1280, 64)
	root.add_child(top)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 24)
	top.add_child(hb)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 0)
	left.custom_minimum_size = Vector2(540, 0)
	hb.add_child(left)
	floor_label = Label.new()
	floor_label.add_theme_font_size_override("font_size", 20)
	floor_label.add_theme_color_override("font_color", C_ACCENT)
	left.add_child(floor_label)
	hero_label = Label.new()
	hero_label.add_theme_font_size_override("font_size", 14)
	hero_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	hero_label.custom_minimum_size = Vector2(540, 0)
	left.add_child(hero_label)

	var mid := VBoxContainer.new()
	mid.custom_minimum_size = Vector2(330, 0)
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	hb.add_child(mid)
	progress = ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(330, 16)
	var pb_bg := _panel_style(Color(0.1, 0.08, 0.14), 8)
	pb_bg.content_margin_top = 0
	pb_bg.content_margin_bottom = 0
	var pb_fill := _panel_style(Color(0.55, 0.9, 0.7), 8)
	pb_fill.content_margin_top = 0
	pb_fill.content_margin_bottom = 0
	progress.add_theme_stylebox_override("background", pb_bg)
	progress.add_theme_stylebox_override("fill", pb_fill)
	mid.add_child(progress)
	progress_label = Label.new()
	progress_label.add_theme_font_size_override("font_size", 13)
	progress_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	mid.add_child(progress_label)

	mana_label = Label.new()
	mana_label.add_theme_font_size_override("font_size", 24)
	mana_label.add_theme_color_override("font_color", C_MANA)
	mana_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mana_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mana_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	mana_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	hb.add_child(mana_label)

	# Upgrade panel
	var side := PanelContainer.new()
	side.add_theme_stylebox_override("panel", _panel_style(C_BG, 16))
	side.position = Vector2(940, 78)
	side.size = Vector2(328, 630)
	root.add_child(side)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	side.add_child(vb)
	var title := Label.new()
	title.text = "Putz-Laden"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", C_ACCENT)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(title)
	for u in Data.UPGRADES:
		var b := Button.new()
		b.custom_minimum_size = Vector2(300, 84)
		b.clip_text = true
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.add_theme_font_size_override("font_size", 14)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(_buy.bind(u["id"]))
		vb.add_child(b)
		upgrade_buttons[u["id"]] = b
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(spacer)
	stats_label = Label.new()
	stats_label.add_theme_font_size_override("font_size", 13)
	stats_label.add_theme_color_override("font_color", Color(0.78, 0.74, 0.86))
	vb.add_child(stats_label)
	if other_scene != "":
		var sw := Button.new()
		sw.text = other_scene_label
		sw.add_theme_font_size_override("font_size", 13)
		sw.focus_mode = Control.FOCUS_NONE
		sw.pressed.connect(_switch_version)
		vb.add_child(sw)

	# Big action button (let the next hero in)
	action_button = Button.new()
	action_button.add_theme_font_size_override("font_size", 22)
	action_button.add_theme_stylebox_override("normal", _panel_style(Color(0.85, 0.45, 0.65), 16))
	action_button.add_theme_stylebox_override("hover", _panel_style(Color(0.95, 0.55, 0.75), 16))
	action_button.add_theme_stylebox_override("pressed", _panel_style(Color(0.7, 0.35, 0.55), 16))
	action_button.size = Vector2(300, 56)
	action_button.position = Vector2(_stage_rect().get_center().x - 150, _stage_rect().end.y - 90)
	action_button.focus_mode = Control.FOCUS_NONE
	action_button.pressed.connect(_on_action_pressed)
	action_button.visible = false
	root.add_child(action_button)

	# Goddess speech bubble
	bubble = PanelContainer.new()
	var bsb := _panel_style(Color(1, 0.98, 1, 0.95), 16)
	bsb.content_margin_left = 18
	bsb.content_margin_right = 18
	bsb.content_margin_top = 12
	bsb.content_margin_bottom = 12
	bubble.add_theme_stylebox_override("panel", bsb)
	bubble.position = Vector2(_stage_rect().get_center().x - 290, _stage_rect().position.y + 250)
	bubble.size = Vector2(580, 0)
	bubble.custom_minimum_size = Vector2(580, 0)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bubble)
	bubble_label = Label.new()
	bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.32))
	bubble_label.add_theme_font_size_override("font_size", 17)
	bubble.add_child(bubble_label)

	toast = Label.new()
	toast.add_theme_font_size_override("font_size", 20)
	toast.add_theme_color_override("font_color", Color(1, 0.95, 0.75))
	toast.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.16))
	toast.add_theme_constant_override("outline_size", 6)
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.position = Vector2(_stage_rect().position.x, _stage_rect().end.y - 46)
	toast.size = Vector2(_stage_rect().size.x, 30)
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(toast)


func _update_header() -> void:
	floor_label.text = "Dungeon-Etage %d" % floor_num
	if dungeon.state == "goddess" and hero_name == "":
		hero_label.text = "Die Göttin räumt frische Monster ein..."
	else:
		hero_label.text = "Letzter Held: %s" % hero_name if dungeon.state != "hero" else "Aktueller Held: %s" % hero_name


func _show_bubble(who: String, text: String) -> void:
	bubble_label.text = "%s:\n%s" % [who, text]
	bubble.visible = true
	bubble.modulate.a = 0.0
	create_tween().tween_property(bubble, "modulate:a", 1.0, 0.6).set_delay(0.8)


func _show_toast(text: String) -> void:
	toast.text = text
	toast.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(2.2)
	tw.tween_property(toast, "modulate:a", 0.0, 0.8)


# ---------------------------------------------------------------- saving

func _save() -> void:
	var data := {
		"mana": mana, "total_mana": total_mana, "floor": floor_num, "heroes": heroes_survived,
		"items": items_cleaned, "levels": levels, "seen_intro": seen_intro, "version": 1,
	}
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(data))


func _load() -> void:
	if not FileAccess.file_exists(save_path):
		return
	var f := FileAccess.open(save_path, FileAccess.READ)
	if not f:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	mana = data.get("mana", 0.0)
	total_mana = data.get("total_mana", 0.0)
	floor_num = int(data.get("floor", 1))
	heroes_survived = int(data.get("heroes", 0))
	items_cleaned = int(data.get("items", 0))
	seen_intro = data.get("seen_intro", false)
	var lv: Dictionary = data.get("levels", {})
	for k in lv:
		if levels.has(k):
			levels[k] = int(lv[k])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()
