extends Node3D
## Sortier-Testraum: a small first-person room to try out the sorting loop from the game design doc.
##
## Ysabael takes tools from the cleaning shelf (Putzregal), aims with the crosshair at single stains and
## holds the left mouse button to clean them. One bag holds only one kind of dirt, the wrong tool only
## smears, and a full bag goes to the matching drop-off (Schuttrutsche for dust, Schleimfass for slime)
## for a little mana. Everything is built from Godot primitives, like the other prototypes.

const StoneShader := preload("res://scripts/stone.gdshader")
const SAVE_PATH := "user://sortier_testraum.json"
const OLD_PROTOTYPE := "res://main_3d.tscn"

const ROOM := Rect2(-7, -6, 14, 12)  # floor area in meters (x / z)
const WALL_H := 3.2
const EYE_H := 1.5
const REACH := 3.2  # how far the crosshair reaches for cleaning
const USE_REACH := 2.6  # how far away shelf and drop-offs can be used
const TOOL_RADIUS := 0.3  # the tool only works in this small circle around the aimed spot
const PLAYER_SPEED := 4.2
const MOUSE_SENS := 0.0025
const TURN_SPEED := 2.2
const PITCH_MIN := -1.45
const PITCH_MAX := 1.2
const MAX_PARTICLES := 600
const MAX_SMEARS := 4  # a stain can grow at most this many extra blobs from wrong tools

# Balancing (start values from the game design doc, to be tuned while testing)
const BAG_SIZE := 6
const BAG_SIZE_2 := 10
const MANA_PER_UNIT := 2
const SHINE_BONUS := 1  # per stain that was cleaned without smearing it first
const FULL_BAG_BONUS := 3
const ROOM_BONUS := 10
const DUST_STAINS := 9
const SLIME_FLOOR_STAINS := 6
const SLIME_WALL_STAINS := 3

const TOOLS := {
	"broom": {"name": "Besen", "cleans": "dust"},
	"spray": {"name": "Anti-Schleim-Spray", "cleans": "slime"},
}
const TOOL_ORDER := ["broom", "spray"]
const DIRT := {
	"dust": {"name": "Staub", "tool": "broom", "drop": "chute", "to_drop": "zur Schuttrutsche", "hp": 0.35, "color": Color(0.85, 0.75, 0.6)},
	"slime": {"name": "Schleim", "tool": "spray", "drop": "barrel", "to_drop": "zum Schleimfass", "hp": 0.55, "color": Color(0.5, 0.95, 0.45)},
}
const DROPS := {
	"chute": {"name": "Schuttrutsche", "accepts": "dust"},
	"barrel": {"name": "Schleimfass", "accepts": "slime"},
}
const UPGRADES := [
	{"id": "bag", "name": "Beutel Stufe 2", "desc": "10 statt 6 Einheiten", "cost": 25},
	{"id": "nozzle", "name": "Sprühdüse fein", "desc": "Anti-Schleim-Spray 30 % schneller", "cost": 40},
	{"id": "shoes", "name": "Putzschuhe", "desc": "20 % schneller laufen", "cost": 60},
]

const INTRO := "Ysabael, da bist du ja! Rüstella ist gerade durchgestürmt und hat ALLES vollgeschleimt und vollgestaubt.\n\nHol dir am Putzregal (links) Besen und Anti-Schleim-Spray: hinlaufen und E drücken. Dann zielst du mit dem Fadenkreuz auf einen Fleck und hältst die linke Maustaste.\n\nWichtig: Ein Beutel fasst nur eine Sorte Dreck. Staub kommt in die Schuttrutsche, Schleim ins Schleimfass.\n\n(Klick ins Bild, um loszulegen. WASD laufen, Maus schauen, 1 / 2 oder Mausrad wechselt das Werkzeug, Esc gibt die Maus frei.)"
const LINES := {
	"chute": [
		"Aus dem Schutt knete ich einen kleinen Golem. Ich nenne ihn Günther.",
		"Steinbrocken! Daraus wird ein Stein-Mimic, der wie eine Schatztruhe aussieht. Hihi~",
		"Sauber sortiert! Rüstella hat übrigens schon wieder drei Rüstungen hier liegen lassen...",
	],
	"barrel": [
		"Frischer Schleim! Daraus werden die süßesten Schleime im ganzen Dungeon~",
		"Blubb! Ich höre die neuen Schleime schon glucksen.",
		"Kein einziges Staubkorn im Fass. Du bist die Beste, Ysabael!",
	],
}

var rng := RandomNumberGenerator.new()
var t := 0.0

# progress (mana and upgrades are saved, tools and bag belong to the session)
var mana := 0
var upgrades := {"bag": false, "nozzle": false, "shoes": false}
var tools_owned: Array = []
var tool := ""  # tool in hand, "" = empty hands
var bag_kind := ""  # "" while the bag is empty
var bag_count := 0
var bag_shine := 0
var room_clean := false

# stains: {kind, center: Vector3, normal: Vector3, root: Node3D, blobs: Array, smears: int, smear_cd: float, done: bool}
# blob:   {pos: Vector3 (world), local: Vector3, r: float, hp: float, max_hp: float, node: Node3D, hit: float}
var stains: Array = []

# first person
var player: CharacterBody3D
var camera: Camera3D
var hand: Node3D
var arm: Node3D
var tool_models := {}
var yaw := PI / 2
var pitch := -0.3
var walk_phase := 0.0
var clean_held := false  # left mouse button held while looking around
var working := 0.0  # 0..1, how much the tool is in use (for the animation)

# what the crosshair points at (updated in _physics_process)
var aim_hit := false
var aim_pos := Vector3.ZERO
var aim_normal := Vector3.UP
var aim_use := ""  # id of the shelf / drop-off under the crosshair or right next to Ysabael

# world objects
var drop_nodes := {}
var drop_pos := {}
var shelf_tools := {}
var seal_glow: MeshInstance3D
var seal_light: OmniLight3D
var aim_ring: Node3D
var ring_mats := {}
var torches: Array = []
var particles: Array = []
var particle_mm: MultiMesh
var labels: Array = []
var label_next := 0

# UI
var ui: Control
var crosshair: Control
var mana_label: Label
var room_label: Label
var bag_label: Label
var bag_bar: ProgressBar
var bag_fill: StyleBoxFlat
var bag_shine_label: Label
var tool_slots := {}
var hands_label: Label
var prompt_label: Label
var hint_label: Label
var hint_time := 0.0
var free_hint: Label
var bubble: PanelContainer
var bubble_label: Label
var bubble_time := 0.0
var intro_open := true
var shelf_panel: PanelContainer
var shelf_box: VBoxContainer

var _mats := {}
var m_sphere: SphereMesh
var m_box: BoxMesh
var m_cyl: CylinderMesh
var m_cone: CylinderMesh
var m_torus: TorusMesh


func _ready() -> void:
	rng.randomize()
	_load()
	_make_meshes()
	_build_environment()
	_build_room()
	_build_base_camp()
	_build_player()
	_build_effects()
	_build_ui()
	_spawn_dirt()
	_say(INTRO, 0.0)
	_update_camera(0.0)


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_captured():
		yaw = wrapf(yaw - event.relative.x * MOUSE_SENS, -PI, PI)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if shelf_panel.visible:
					return
				if intro_open:
					_close_intro()
				if not mouse_captured():
					set_mouse_look(true)
				clean_held = true
			MOUSE_BUTTON_WHEEL_UP:
				_cycle_tool(-1)
			MOUSE_BUTTON_WHEEL_DOWN:
				_cycle_tool(1)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		clean_held = false
	elif event is InputEventKey and event.pressed and not event.echo:
		match event.physical_keycode:
			KEY_ESCAPE:
				if shelf_panel.visible:
					_close_shelf()
				else:
					set_mouse_look(false)
			KEY_E, KEY_F:
				if shelf_panel.visible:
					_close_shelf()
				elif aim_use != "":
					_use(aim_use)
			KEY_1:
				_equip("broom")
			KEY_2:
				_equip("spray")
			KEY_R:
				if room_clean:
					_spawn_dirt()


func mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


func set_mouse_look(on: bool) -> void:
	clean_held = false
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE


# ---------------------------------------------------------------- frame loop

func _physics_process(delta: float) -> void:
	var key := func(k: Key) -> float: return 1.0 if Input.is_physical_key_pressed(k) else 0.0
	var fwd: float = 0.0
	var side: float = 0.0
	if not shelf_panel.visible:
		fwd = key.call(KEY_W) + key.call(KEY_UP) - key.call(KEY_S) - key.call(KEY_DOWN)
		side = key.call(KEY_D) - key.call(KEY_A)
		var turn: float = key.call(KEY_LEFT) - key.call(KEY_RIGHT)
		yaw = wrapf(yaw + turn * TURN_SPEED * delta, -PI, PI)
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var dir := (forward * fwd + right * side).limit_length(1.0)
	var speed := PLAYER_SPEED * (1.2 if upgrades["shoes"] else 1.0)
	player.velocity = Vector3(dir.x, 0, dir.y) * speed
	player.move_and_slide()
	player.position.y = 0.0
	_update_aim()


## Ray from the eyes through the crosshair: finds the aimed spot on floor or wall, and shelf / drop-offs.
func _update_aim() -> void:
	player.rotation.y = yaw
	camera.rotation.x = pitch
	var from := camera.global_position
	var dir := -camera.global_basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * maxf(REACH, USE_REACH), 3)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	aim_hit = false
	aim_use = ""
	if not hit.is_empty():
		var dist: float = from.distance_to(hit["position"])
		var collider: Object = hit["collider"]
		if collider.has_meta("use") and dist <= USE_REACH:
			aim_use = collider.get_meta("use")
		elif dist <= REACH:
			aim_hit = true
			aim_pos = hit["position"]
			aim_normal = hit["normal"]
	# Standing right next to the shelf or a drop-off is enough, even without looking at it exactly.
	if aim_use == "":
		var pp := Vector2(player.position.x, player.position.z)
		for id in drop_pos:
			if pp.distance_to(drop_pos[id]) < 1.5:
				aim_use = id


func _process(delta: float) -> void:
	t += delta
	_update_camera(delta)
	var can_work := clean_held and mouse_captured() and not shelf_panel.visible and tool != "" and aim_hit
	if DisplayServer.get_name() == "headless":
		can_work = clean_held and tool != "" and aim_hit
	if can_work:
		_use_tool(aim_pos, delta)
	working = lerpf(working, 1.0 if can_work else 0.0, minf(1.0, delta * 10.0))
	_animate_hand(delta, can_work)
	_update_aim_ring()
	_update_stain_visuals(delta)
	_update_seal()
	_update_torches()
	_update_particles(delta)
	_update_labels(delta)
	_update_ui(delta)


func _update_camera(delta: float) -> void:
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.1
	if moving:
		walk_phase += delta * 9.0
	else:
		walk_phase = lerpf(walk_phase, roundf(walk_phase / PI) * PI, minf(1.0, delta * 10.0))
	player.rotation.y = yaw
	camera.rotation.x = pitch
	camera.position.y = EYE_H + absf(sin(walk_phase)) * 0.04


# ---------------------------------------------------------------- cleaning and sorting

## Works the tool on every blob of dirt inside the small circle around the aimed spot.
func _use_tool(at: Vector3, delta: float) -> void:
	var cleans: String = TOOLS[tool]["cleans"]
	var rate := 1.3 if tool == "spray" and upgrades["nozzle"] else 1.0
	if tool == "spray" and rng.randf() < delta * 40.0:
		_mist(at)
	for s in stains.duplicate():
		if s["done"]:
			continue
		var touched: Array = []
		for b in s["blobs"]:
			if b["pos"].distance_to(at) <= TOOL_RADIUS + b["r"] * 0.8:
				touched.append(b)
		if touched.is_empty():
			continue
		if s["kind"] != cleans:
			_smear(s, touched[0], delta)
			continue
		var block := _bag_block_reason(s["kind"])
		if block != "":
			_hint(block)
			for b in touched:
				b["hit"] = 0.15
			continue
		for b in touched:
			b["hp"] -= rate * delta
			b["hit"] = 0.12
			if rng.randf() < delta * 8.0:
				_spark(b["pos"] + s["normal"] * 0.05, Color(1, 1, 1, 0.9))
			if b["hp"] <= 0.0:
				s["blobs"].erase(b)
				b["node"].queue_free()
				_poof(b["pos"] + s["normal"] * 0.05, DIRT[s["kind"]]["color"], 5)
		if s["blobs"].is_empty():
			_finish_stain(s)


## Why the bag can't take this kind of dirt right now ("" = it can).
func _bag_block_reason(kind: String) -> String:
	if bag_kind != "" and bag_kind != kind:
		return "Im Beutel ist schon %s. Ein Beutel fasst nur eine Sorte, also erst %s damit!" % [DIRT[bag_kind]["name"], DIRT[bag_kind]["to_drop"]]
	if bag_count >= bag_cap():
		return "Der Beutel ist voll! Ab %s." % DIRT[bag_kind]["to_drop"]
	return ""


## Wrong tool: the dirt only gets smeared around (a new little blob), no progress.
func _smear(s: Dictionary, b: Dictionary, delta: float) -> void:
	b["hit"] = 0.15
	s["smear_cd"] -= delta
	var right_tool: String = TOOLS[DIRT[s["kind"]]["tool"]]["name"]
	_hint("Verschmiert! Gegen %s hilft nur der %s." % [DIRT[s["kind"]]["name"], right_tool] if s["kind"] == "dust" else "Verschmiert! Gegen %s hilft nur das %s." % [DIRT[s["kind"]]["name"], right_tool])
	if s["smear_cd"] > 0.0:
		return
	s["smear_cd"] = 0.45
	s["smeared"] = true
	if s["smears"] >= MAX_SMEARS:
		return
	s["smears"] += 1
	var local: Vector3 = b["local"]
	var out := Vector3(local.x, 0, local.z)
	if out.length() < 0.05:
		out = Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU)
	out = out.normalized().rotated(Vector3.UP, rng.randf_range(-0.8, 0.8))
	var np := Vector3(local.x, 0, local.z) + out * rng.randf_range(0.12, 0.2)
	if np.length() > 0.62:
		np = np.normalized() * 0.62
	_add_blob(s, np, rng.randf_range(0.06, 0.09))
	_poof(s["root"].to_global(np), DIRT[s["kind"]]["color"], 4)


func _finish_stain(s: Dictionary) -> void:
	s["done"] = true
	bag_kind = s["kind"]
	bag_count += 1
	var p: Vector3 = s["center"] + s["normal"] * 0.15
	if not s.get("smeared", false):
		bag_shine += 1
		_float_text(p + Vector3(0, 0.25, 0), "Glanz!", Color(1.0, 0.95, 0.6))
		for i in 10:
			_spark(p + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, 0.3), rng.randf_range(-0.3, 0.3)), Color(1.0, 0.95, 0.6))
	else:
		_float_text(p + Vector3(0, 0.25, 0), "Sauber", Color(0.9, 0.95, 1.0))
	_poof(p, Color(1, 1, 1, 0.8), 8)
	s["root"].queue_free()
	if bag_count >= bag_cap():
		_hint("Beutel voll! Ab %s." % DIRT[bag_kind]["to_drop"])


func bag_cap() -> int:
	return BAG_SIZE_2 if upgrades["bag"] else BAG_SIZE


func stains_left() -> int:
	var n := 0
	for s in stains:
		if not s["done"]:
			n += 1
	return n


# ---------------------------------------------------------------- shelf, drop-offs, tools

func _use(id: String) -> void:
	if id == "shelf":
		_open_shelf()
	elif DROPS.has(id):
		_deliver(id)


func _deliver(id: String) -> void:
	var accepts: String = DROPS[id]["accepts"]
	if bag_count == 0:
		_hint("Dein Beutel ist noch leer. Hier kommt %s rein." % DIRT[accepts]["name"])
		return
	if bag_kind != accepts:
		_say("Huch, das ist doch das %s! %s gehört %s." % [DROPS[id]["name"], DIRT[bag_kind]["name"], DIRT[bag_kind]["to_drop"]], 5.0)
		return
	var full := bag_count >= bag_cap()
	var gain := bag_count * MANA_PER_UNIT + bag_shine * SHINE_BONUS + (FULL_BAG_BONUS if full else 0)
	mana += gain
	var p: Vector3 = drop_nodes[id].global_position + Vector3(0, 1.2, 0)
	_float_text(p + Vector3(0, 0.4, 0), "+%d Mana" % gain, Color(0.7, 0.9, 1.0), 1.4)
	_poof(p, DIRT[accepts]["color"], 22)
	for i in 14:
		_spark(p + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, 0.6), rng.randf_range(-0.4, 0.4)), Color(0.7, 0.9, 1.0))
	# "Plopp": the drop-off squashes and bounces back
	var node: Node3D = drop_nodes[id]
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(1.15, 0.8, 1.15), 0.08)
	tw.tween_property(node, "scale", Vector3(0.95, 1.1, 0.95), 0.1)
	tw.tween_property(node, "scale", Vector3.ONE, 0.15)
	var detail := "%d × %s" % [bag_count, DIRT[accepts]["name"]]
	if bag_shine > 0:
		detail += ", %d × Glanz" % bag_shine
	if full:
		detail += ", voller Beutel"
	var lines: Array = LINES[id]
	_say("%s\n(+%d Mana: %s)" % [lines[rng.randi() % lines.size()], gain, detail], 6.0)
	bag_kind = ""
	bag_count = 0
	bag_shine = 0
	if stains_left() == 0:
		room_clean = true
		mana += ROOM_BONUS
		_say("Blitzblank! Der ganze Raum glänzt, das Siegel leuchtet wieder. Hier sind %d Mana Bonus.\nDrück R, dann lasse ich den nächsten Helden durch und es gibt neuen Dreck." % ROOM_BONUS, 0.0)
	_save()


func _equip(id: String) -> void:
	if not tools_owned.has(id):
		_hint("Den %s musst du erst am Putzregal holen." % TOOLS[id]["name"] if id == "broom" else "Das %s musst du erst am Putzregal holen." % TOOLS[id]["name"])
		return
	tool = id
	for k in tool_models:
		tool_models[k].visible = k == tool


func _cycle_tool(step: int) -> void:
	if tools_owned.size() < 2:
		return
	var i := TOOL_ORDER.find(tool)
	for n in TOOL_ORDER.size():
		i = posmod(i + step, TOOL_ORDER.size())
		if tools_owned.has(TOOL_ORDER[i]):
			_equip(TOOL_ORDER[i])
			return


func _take_tool(id: String) -> void:
	if not tools_owned.has(id):
		tools_owned.append(id)
		shelf_tools[id].visible = false
	_equip(id)
	_fill_shelf()


func _buy(id: String) -> void:
	for u in UPGRADES:
		if u["id"] == id and not upgrades[id] and mana >= u["cost"]:
			mana -= u["cost"]
			upgrades[id] = true
			_save()
	_fill_shelf()


func _open_shelf() -> void:
	_fill_shelf()
	shelf_panel.visible = true
	set_mouse_look(false)


func _close_shelf() -> void:
	shelf_panel.visible = false
	set_mouse_look(true)


func _fill_shelf() -> void:
	for c in shelf_box.get_children():
		c.queue_free()
	var title := Label.new()
	title.text = "Putzregal"
	title.add_theme_font_size_override("font_size", 24)
	title.add_theme_color_override("font_color", Color(0.98, 0.78, 0.92))
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	shelf_box.add_child(title)
	_shelf_heading("Werkzeug")
	for id in TOOL_ORDER:
		var b := _shelf_button()
		var what: String = "Staub & Schutt" if id == "broom" else "Schleimflecken"
		if tools_owned.has(id):
			b.text = "%s  (hast du schon)\nfür %s · Taste %d" % [TOOLS[id]["name"], what, TOOL_ORDER.find(id) + 1]
			b.pressed.connect(_equip.bind(id))
		else:
			b.text = "%s nehmen\nfür %s · Taste %d" % [TOOLS[id]["name"], what, TOOL_ORDER.find(id) + 1]
			b.pressed.connect(_take_tool.bind(id))
		shelf_box.add_child(b)
	_shelf_heading("Verbesserungen  ·  du hast %d Mana" % mana)
	for u in UPGRADES:
		var b := _shelf_button()
		if upgrades[u["id"]]:
			b.text = "%s  (gekauft)\n%s" % [u["name"], u["desc"]]
			b.disabled = true
		else:
			b.text = "%s  ·  %d Mana\n%s" % [u["name"], u["cost"], u["desc"]]
			b.disabled = mana < u["cost"]
			b.pressed.connect(_buy.bind(u["id"]))
		shelf_box.add_child(b)
	var close := _shelf_button()
	close.text = "Zurück an die Arbeit  (E)"
	close.custom_minimum_size.y = 44
	close.pressed.connect(_close_shelf)
	shelf_box.add_child(close)
	var old := Button.new()
	old.text = "Zum alten 3D-Prototyp wechseln"
	old.flat = true
	old.focus_mode = Control.FOCUS_NONE
	old.add_theme_font_size_override("font_size", 13)
	old.add_theme_color_override("font_color", Color(0.7, 0.66, 0.78))
	old.pressed.connect(func(): get_tree().change_scene_to_file(OLD_PROTOTYPE))
	shelf_box.add_child(old)


func _shelf_heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.78, 0.74, 0.86))
	shelf_box.add_child(l)


func _shelf_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(380, 58)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	return b


# ---------------------------------------------------------------- dirt

func _spawn_dirt() -> void:
	for s in stains:
		if is_instance_valid(s["root"]):
			s["root"].queue_free()
	stains.clear()
	room_clean = false
	var placed: Array = []
	var kinds: Array = []
	for i in DUST_STAINS:
		kinds.append("dust")
	for i in SLIME_FLOOR_STAINS:
		kinds.append("slime")
	for kind in kinds:
		var p := Vector2.ZERO
		for tries in 40:
			p = Vector2(rng.randf_range(ROOM.position.x + 0.8, ROOM.end.x - 0.8), rng.randf_range(ROOM.position.y + 0.8, 1.6))
			var ok := p.distance_to(Vector2(-3, -1.5)) > 1.1 and p.distance_to(Vector2(3, -1.5)) > 1.1
			for q in placed:
				if p.distance_to(q) < 1.2:
					ok = false
			if ok:
				break
		placed.append(p)
		_add_stain(kind, Vector3(p.x, 0.0, p.y), Vector3.UP)
	# Slime also sticks to the walls, so Ysabael has to look up and around.
	var walls := [
		[Vector3(rng.randf_range(-5.0, 5.0), rng.randf_range(0.7, 1.9), ROOM.position.y), Vector3.BACK],
		[Vector3(ROOM.position.x, rng.randf_range(0.7, 1.9), rng.randf_range(-5.0, -0.5)), Vector3.RIGHT],
		[Vector3(ROOM.end.x, rng.randf_range(0.7, 1.9), rng.randf_range(-5.0, 0.5)), Vector3.LEFT],
	]
	for i in SLIME_WALL_STAINS:
		var w: Array = walls[i % walls.size()]
		_add_stain("slime", w[0], w[1])
	if not is_instance_valid(bubble) or not intro_open:
		_say("Und schon ist der nächste Held durch... Ran an den Dreck, Ysabael!", 4.0)


func _add_stain(kind: String, center: Vector3, normal: Vector3) -> void:
	var root := Node3D.new()
	root.basis = _basis_for(normal)
	root.position = center + normal * 0.005
	add_child(root)
	var s := {"kind": kind, "center": center, "normal": normal, "root": root, "blobs": [], "smears": 0, "smear_cd": 0.0, "done": false, "smeared": false}
	stains.append(s)
	var big := rng.randf_range(0.16, 0.21) if kind == "dust" else rng.randf_range(0.19, 0.25)
	_add_blob(s, Vector3.ZERO, big)
	var n := rng.randi_range(4, 6) if kind == "dust" else rng.randi_range(5, 7)
	var a0 := rng.randf() * TAU
	for i in n:
		var a := a0 + i * TAU / n + rng.randf_range(-0.3, 0.3)
		var d := rng.randf_range(0.17, 0.4)
		_add_blob(s, Vector3(cos(a) * d, 0, sin(a) * d), rng.randf_range(0.06, 0.11) if kind == "dust" else rng.randf_range(0.07, 0.13))


func _add_blob(s: Dictionary, local: Vector3, r: float) -> void:
	var root: Node3D = s["root"]
	var node := Node3D.new()
	node.position = local
	node.rotation.y = rng.randf() * TAU
	root.add_child(node)
	if s["kind"] == "dust":
		var col := Color(0.42, 0.36, 0.28).lerp(Color(0.56, 0.48, 0.36), rng.randf())
		_part(node, m_sphere, col, Vector3(0, r * 0.2, 0), Vector3(r * 2.0, r * 0.9, r * 2.0))
		if r > 0.08:
			_part(node, m_box, Color(0.5, 0.5, 0.52), Vector3(r * 0.3, r * 0.45, -r * 0.2), Vector3.ONE * r * 0.7, Vector3(0.4, 0.7, 0.2))
	else:
		var col := Color(0.42, 0.88, 0.38, 0.82).lerp(Color(0.6, 0.98, 0.5, 0.82), rng.randf())
		_part(node, m_sphere, col, Vector3.ZERO, Vector3(r * 2.0, r * 0.55, r * 2.0), Vector3.ZERO, "slime", false)
		if r > 0.15:
			_part(node, m_sphere, Color(0.9, 1.0, 0.85, 0.7), Vector3(-r * 0.3, r * 0.2, -r * 0.25), Vector3(r * 0.4, r * 0.15, r * 0.3), Vector3.ZERO, "glow", false)
	var hp: float = DIRT[s["kind"]]["hp"] * (1.6 if r > 0.15 else 1.0)
	s["blobs"].append({"pos": root.to_global(local), "local": local, "r": r, "hp": hp, "max_hp": hp, "node": node, "hit": 0.0, "grow": 0.0})


func _basis_for(n: Vector3) -> Basis:
	var y := n.normalized()
	var x := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	return Basis(x, y, z)


func _update_stain_visuals(delta: float) -> void:
	for s in stains:
		if s["done"]:
			continue
		for b in s["blobs"]:
			b["hit"] = maxf(0.0, b["hit"] - delta)
			b["grow"] = minf(1.0, b["grow"] + delta * 4.0)
			var k: float = clampf(b["hp"] / b["max_hp"], 0.0, 1.0)
			var sc: float = (0.3 + 0.7 * k) * (0.3 + 0.7 * b["grow"])
			var node: Node3D = b["node"]
			var wob := 0.0
			if b["hit"] > 0.0:
				wob = sin(t * 60.0 + b["r"] * 50.0) * 0.08
			node.scale = Vector3(sc + wob, sc - wob, sc + wob)


# ---------------------------------------------------------------- visuals per frame

func _animate_hand(_delta: float, busy: bool) -> void:
	var sway := sin(walk_phase) * 0.025
	hand.position = Vector3(0.3 + sway, -0.3 + absf(sway), -0.55)
	arm.position = hand.position
	if tool == "broom":
		var tilt := clampf(1.15 - (pitch + 0.35), 1.15, 1.5)
		hand.rotation = Vector3(tilt - 0.1 * working, 0.0, -0.25 + sin(t * 13.0) * 0.32 * working)
	elif tool == "spray":
		# The bottle points at the crosshair and twitches a little while spraying.
		hand.rotation = Vector3(0.05 + (sin(t * 30.0) * 0.03 if busy else 0.0), 0.12, 0.0)
	else:
		hand.rotation = Vector3(0.2, 0.1, 0.0)


func _update_aim_ring() -> void:
	aim_ring.visible = aim_hit and tool != "" and stains_left() > 0
	if not aim_ring.visible:
		return
	aim_ring.global_position = aim_pos + aim_normal * 0.02
	aim_ring.basis = _basis_for(aim_normal).scaled(Vector3.ONE * TOOL_RADIUS)
	# White: nothing here. Green: this tool cleans it. Orange: wrong tool or the bag can't take it.
	var state := "idle"
	var cleans: String = TOOLS[tool]["cleans"]
	for s in stains:
		if s["done"]:
			continue
		for b in s["blobs"]:
			if b["pos"].distance_to(aim_pos) <= TOOL_RADIUS + b["r"] * 0.8:
				state = "good" if s["kind"] == cleans and _bag_block_reason(s["kind"]) == "" else "bad"
				break
		if state != "idle":
			break
	for c in aim_ring.get_children():
		c.material_override = ring_mats[state]


func _update_seal() -> void:
	var total := maxi(1, stains.size())
	var k := 1.0 - float(stains_left()) / float(total)
	var m: StandardMaterial3D = seal_glow.material_override
	m.albedo_color = Color(0.5, 0.45, 0.6).lerp(Color(1.0, 0.92, 0.55), k)
	seal_light.light_energy = 0.2 + 1.6 * k + sin(t * 2.0) * 0.1 * k


func _update_torches() -> void:
	for tr in torches:
		var flick := 0.85 + 0.15 * sin(t * 9.0 + tr["seed"]) * sin(t * 5.3 + tr["seed"] * 0.3)
		tr["light"].light_energy = 1.5 * flick
		tr["flame"].scale = Vector3(1, 1.2, 1) * flick


# ---------------------------------------------------------------- UI

func _update_ui(delta: float) -> void:
	crosshair.visible = mouse_captured() or DisplayServer.get_name() == "headless"
	free_hint.visible = not mouse_captured() and not shelf_panel.visible and not intro_open
	mana_label.text = "%d Mana" % mana
	var left := stains_left()
	room_label.text = "Sortier-Testraum  ·  " + ("alles sauber!" if left == 0 else "noch %d Flecken" % left)
	if bag_count == 0:
		bag_label.text = "Beutel: leer  (0 / %d)" % bag_cap()
	else:
		bag_label.text = "Beutel: %s  (%d / %d)" % [DIRT[bag_kind]["name"], bag_count, bag_cap()]
	bag_bar.max_value = bag_cap()
	bag_bar.value = bag_count
	bag_fill.bg_color = DIRT[bag_kind]["color"] if bag_kind != "" else Color(0.6, 0.6, 0.6)
	bag_shine_label.text = "Glanz-Bonus: %d" % bag_shine if bag_shine > 0 else ""
	for id in tool_slots:
		var slot: PanelContainer = tool_slots[id]
		slot.modulate = Color(1, 1, 1, 1.0 if tools_owned.has(id) else 0.35)
		var sb: StyleBoxFlat = slot.get_theme_stylebox("panel")
		sb.border_color = Color(1.0, 0.85, 0.4) if tool == id else Color(0, 0, 0, 0)
	hands_label.visible = tools_owned.is_empty()
	# Prompt for the shelf or a drop-off
	if aim_use != "" and not shelf_panel.visible:
		prompt_label.visible = true
		if aim_use == "shelf":
			prompt_label.text = "E  ·  Putzregal öffnen"
		else:
			var acc: String = DROPS[aim_use]["accepts"]
			if bag_kind == acc:
				prompt_label.text = "E  ·  %s %s schütten" % [DIRT[acc]["name"], "in die Schuttrutsche" if aim_use == "chute" else "ins Schleimfass"]
			else:
				prompt_label.text = "%s  ·  nur für %s" % [DROPS[aim_use]["name"], DIRT[acc]["name"]]
	else:
		prompt_label.visible = false
	hint_time -= delta
	hint_label.modulate.a = clampf(hint_time / 0.4, 0.0, 1.0)
	if bubble_time > 0.0:
		bubble_time -= delta
		if bubble_time <= 0.0:
			create_tween().tween_property(bubble, "modulate:a", 0.0, 0.5)


func _hint(text: String) -> void:
	if hint_label.text == text and hint_time > 0.8:
		return
	hint_label.text = text
	hint_time = 2.2


## Lumina says something. duration 0 = stays until the next line.
func _say(text: String, duration: float) -> void:
	bubble_label.text = "Göttin Lumina:\n" + text
	bubble.modulate.a = 1.0
	bubble.visible = true
	bubble_time = duration if duration > 0.0 else 0.0
	bubble.reset_size()


func _close_intro() -> void:
	intro_open = false
	bubble.visible = false


func _panel_style(color: Color, radius: int = 14) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _outlined(l: Label, size: int, color: Color) -> void:
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.16))
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	ui = Control.new()
	ui.size = Vector2(1280, 720)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)
	var theme := Theme.new()
	theme.default_font_size = 16
	theme.set_color("font_color", "Label", Color(0.96, 0.93, 1.0))
	theme.set_stylebox("normal", "Button", _panel_style(Color(0.33, 0.26, 0.45), 12))
	theme.set_stylebox("hover", "Button", _panel_style(Color(0.45, 0.35, 0.6), 12))
	theme.set_stylebox("pressed", "Button", _panel_style(Color(0.6, 0.42, 0.7), 12))
	theme.set_stylebox("disabled", "Button", _panel_style(Color(0.24, 0.21, 0.3), 12))
	theme.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	theme.set_color("font_color", "Button", Color(1, 0.97, 1))
	theme.set_color("font_disabled_color", "Button", Color(0.62, 0.58, 0.68))
	ui.theme = theme

	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.position = Vector2(640, 360)
	crosshair.draw.connect(func():
		crosshair.draw_circle(Vector2.ZERO, 3.5, Color(0.1, 0.05, 0.15, 0.7))
		crosshair.draw_circle(Vector2.ZERO, 2.0, Color(1, 1, 1, 0.95)))
	ui.add_child(crosshair)

	room_label = Label.new()
	_outlined(room_label, 20, Color(0.98, 0.78, 0.92))
	room_label.position = Vector2(20, 14)
	ui.add_child(room_label)
	mana_label = Label.new()
	_outlined(mana_label, 26, Color(0.72, 0.9, 1.0))
	mana_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mana_label.position = Vector2(960, 10)
	mana_label.size = Vector2(300, 36)
	ui.add_child(mana_label)

	# Bag (bottom left)
	var bag := PanelContainer.new()
	bag.add_theme_stylebox_override("panel", _panel_style(Color(0.18, 0.15, 0.24, 0.85)))
	bag.position = Vector2(20, 610)
	bag.size = Vector2(300, 90)
	bag.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bag)
	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 4)
	bag.add_child(bv)
	bag_label = Label.new()
	bv.add_child(bag_label)
	bag_bar = ProgressBar.new()
	bag_bar.show_percentage = false
	bag_bar.custom_minimum_size = Vector2(270, 16)
	var bg := _panel_style(Color(0.08, 0.06, 0.12), 8)
	bg.content_margin_top = 0
	bg.content_margin_bottom = 0
	bag_fill = _panel_style(Color(0.6, 0.6, 0.6), 8)
	bag_fill.content_margin_top = 0
	bag_fill.content_margin_bottom = 0
	bag_bar.add_theme_stylebox_override("background", bg)
	bag_bar.add_theme_stylebox_override("fill", bag_fill)
	bv.add_child(bag_bar)
	bag_shine_label = Label.new()
	bag_shine_label.add_theme_font_size_override("font_size", 13)
	bag_shine_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.6))
	bv.add_child(bag_shine_label)

	# Tool slots (bottom center)
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 10)
	slots.position = Vector2(470, 640)
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(slots)
	for i in TOOL_ORDER.size():
		var id: String = TOOL_ORDER[i]
		var p := PanelContainer.new()
		var sb := _panel_style(Color(0.18, 0.15, 0.24, 0.85), 10)
		sb.set_border_width_all(3)
		sb.border_color = Color(0, 0, 0, 0)
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(165, 50)
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l := Label.new()
		l.text = "%d  %s" % [i + 1, TOOLS[id]["name"]]
		l.add_theme_font_size_override("font_size", 15)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		p.add_child(l)
		slots.add_child(p)
		tool_slots[id] = p
	hands_label = Label.new()
	hands_label.text = "Hände frei: hol dir Werkzeug am Putzregal"
	_outlined(hands_label, 15, Color(1, 0.95, 0.8))
	hands_label.position = Vector2(440, 612)
	hands_label.size = Vector2(400, 24)
	hands_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ui.add_child(hands_label)

	prompt_label = Label.new()
	_outlined(prompt_label, 20, Color(1, 1, 1))
	prompt_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	prompt_label.position = Vector2(240, 392)
	prompt_label.size = Vector2(800, 30)
	ui.add_child(prompt_label)
	hint_label = Label.new()
	_outlined(hint_label, 18, Color(1, 0.9, 0.65))
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_label.position = Vector2(290, 430)
	hint_label.size = Vector2(700, 60)
	hint_label.modulate.a = 0.0
	ui.add_child(hint_label)
	free_hint = Label.new()
	free_hint.text = "Klick ins Bild, um weiterzuputzen"
	_outlined(free_hint, 16, Color(1, 0.97, 1, 0.9))
	free_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	free_hint.position = Vector2(240, 330)
	free_hint.size = Vector2(800, 24)
	ui.add_child(free_hint)

	bubble = PanelContainer.new()
	var bsb := _panel_style(Color(1, 0.98, 1, 0.94), 16)
	bsb.content_margin_left = 18
	bsb.content_margin_right = 18
	bsb.content_margin_top = 12
	bsb.content_margin_bottom = 12
	bubble.add_theme_stylebox_override("panel", bsb)
	bubble.position = Vector2(340, 60)
	bubble.custom_minimum_size = Vector2(600, 0)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bubble)
	bubble_label = Label.new()
	bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_label.custom_minimum_size = Vector2(564, 0)
	bubble_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.32))
	bubble_label.add_theme_font_size_override("font_size", 16)
	bubble.add_child(bubble_label)

	shelf_panel = PanelContainer.new()
	shelf_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.18, 0.15, 0.24, 0.97), 16))
	shelf_panel.position = Vector2(430, 70)
	shelf_panel.custom_minimum_size = Vector2(420, 0)
	shelf_panel.visible = false
	ui.add_child(shelf_panel)
	shelf_box = VBoxContainer.new()
	shelf_box.add_theme_constant_override("separation", 8)
	shelf_panel.add_child(shelf_box)


# ---------------------------------------------------------------- particles and floating text

func _poof(p: Vector3, c: Color, n: int) -> void:
	for i in n:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.2), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.6, 2.0)
		particles.append({"pos": p, "vel": v, "life": 0.0, "max": rng.randf_range(0.3, 0.6), "color": c, "size": rng.randf_range(0.03, 0.07), "grow": true})


func _spark(p: Vector3, c: Color) -> void:
	particles.append({"pos": p, "vel": Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.5, 1.4), rng.randf_range(-0.3, 0.3)), "life": 0.0, "max": rng.randf_range(0.4, 0.8), "color": c, "size": rng.randf_range(0.03, 0.06), "grow": false})


## Spray mist flying from the bottle to the aimed spot.
func _mist(at: Vector3) -> void:
	var nozzle: Vector3 = tool_models["spray"].to_global(Vector3(0, 0.13, -0.08))
	var v := (at - nozzle) * rng.randf_range(2.2, 3.0) + Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2))
	particles.append({"pos": nozzle, "vel": v, "life": 0.0, "max": 0.35, "color": Color(0.85, 0.95, 1.0, 0.55), "size": rng.randf_range(0.015, 0.03), "grow": true, "nodrag": true})


func _update_particles(delta: float) -> void:
	if particles.size() > MAX_PARTICLES:
		particles = particles.slice(particles.size() - MAX_PARTICLES)
	var n := 0
	for i in range(particles.size() - 1, -1, -1):
		var p: Dictionary = particles[i]
		p["life"] += delta
		if p["life"] >= p["max"]:
			particles.remove_at(i)
			continue
		var k: float = p["life"] / p["max"]
		p["pos"] += p["vel"] * delta
		if not p.get("nodrag", false):
			p["vel"] *= 0.92
		var c: Color = p["color"]
		c.a *= 1.0 - k
		var size: float = p["size"] * ((1.0 + k * 1.5) if p["grow"] else (1.0 - k * 0.5))
		particle_mm.set_instance_transform(n, Transform3D(Basis.from_scale(Vector3.ONE * size * 2.0), p["pos"]))
		particle_mm.set_instance_color(n, c)
		n += 1
	particle_mm.visible_instance_count = n


func _float_text(p: Vector3, text: String, c: Color, scale_k := 1.0) -> void:
	var l: Label3D = labels[label_next]
	label_next = (label_next + 1) % labels.size()
	l.text = text
	l.position = p
	l.modulate = c
	l.outline_modulate = Color(0.1, 0.05, 0.15, 1)
	l.visible = true
	l.set_meta("life", 0.0)
	l.set_meta("scale", scale_k)


func _update_labels(delta: float) -> void:
	for l in labels:
		if not l.visible:
			continue
		var life: float = l.get_meta("life") + delta
		l.set_meta("life", life)
		if life > 1.2:
			l.visible = false
			continue
		l.position.y += delta * 0.6
		var a := 1.0 - pow(life / 1.2, 2.0)
		l.modulate.a = a
		l.outline_modulate.a = a
		l.pixel_size = 0.0028 * l.get_meta("scale") * (1.0 + 0.3 * minf(1.0, life * 8.0))


# ---------------------------------------------------------------- saving

func _save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify({"mana": mana, "upgrades": upgrades, "version": 1}))


func _load() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY:
		return
	mana = int(data.get("mana", 0))
	var up: Dictionary = data.get("upgrades", {})
	for k in up:
		if upgrades.has(k):
			upgrades[k] = bool(up[k])


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		_save()


# ---------------------------------------------------------------- building blocks

func _make_meshes() -> void:
	m_sphere = SphereMesh.new()
	m_sphere.radius = 0.5
	m_sphere.height = 1.0
	m_sphere.radial_segments = 16
	m_sphere.rings = 8
	m_box = BoxMesh.new()
	m_cyl = CylinderMesh.new()
	m_cyl.top_radius = 0.5
	m_cyl.bottom_radius = 0.5
	m_cyl.height = 1.0
	m_cyl.radial_segments = 16
	m_cyl.rings = 1
	m_cone = CylinderMesh.new()
	m_cone.top_radius = 0.0
	m_cone.bottom_radius = 0.5
	m_cone.height = 1.0
	m_cone.radial_segments = 14
	m_cone.rings = 1
	m_torus = TorusMesh.new()
	m_torus.inner_radius = 0.88
	m_torus.outer_radius = 1.0
	m_torus.rings = 32
	m_torus.ring_segments = 6


## Cached material. flags: "" (matte), "glow" (unshaded), "metal", "slime" (glossy, see-through).
func _mat(c: Color, flags := "") -> StandardMaterial3D:
	var key := c.to_html() + flags
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	match flags:
		"glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		"metal":
			m.metallic = 0.7
			m.roughness = 0.3
		"slime":
			m.roughness = 0.12
			m.metallic_specular = 0.9
			m.emission_enabled = true
			m.emission = Color(c.r, c.g, c.b) * 0.18
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


func _part(parent: Node3D, mesh: Mesh, c: Color, pos: Vector3, size: Vector3, rot := Vector3.ZERO, flags := "", shadow := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = _mat(c, flags)
	mi.position = pos
	mi.rotation = rot
	mi.scale = size
	if not shadow or c.a < 1.0 or flags == "glow":
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Invisible box the crosshair ray and the player bump into. use = id for the E key ("" = just a wall).
func _collider(center: Vector3, size: Vector3, use := "", layer := 1) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.collision_layer = layer
	body.position = center
	if use != "":
		body.set_meta("use", use)
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = size
	cs.shape = sh
	body.add_child(cs)
	add_child(body)
	return body


func _stone(a: Color, b: Color, tile: Vector2, offset_rows: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = StoneShader
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("tile_size", tile)
	m.set_shader_parameter("offset_rows", offset_rows)
	return m


func _box_mesh(mat: Material, center: Vector3, size: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	add_child(mi)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.141, 0.118, 0.188)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.55, 0.75)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_bloom = 0.04
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.85, 0.8, 1.0)
	sun.light_energy = 0.45
	sun.rotation = Vector3(deg_to_rad(-60), deg_to_rad(25), 0)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.5
	sun.directional_shadow_max_distance = 25.0
	add_child(sun)


func _build_room() -> void:
	var floor_mat := _stone(Color(0.38, 0.35, 0.42), Color(0.47, 0.44, 0.5), Vector2(1.1, 1.1), 0.0)
	var wall_mat := _stone(Color(0.30, 0.25, 0.34), Color(0.38, 0.32, 0.42), Vector2(0.8, 0.4), 1.0)
	var w := 0.6
	var x0 := ROOM.position.x
	var x1 := ROOM.end.x
	var z0 := ROOM.position.y
	var z1 := ROOM.end.y
	# Floor: own collision layer 2, so the crosshair ray hits it but the (floating) player ignores it.
	_box_mesh(floor_mat, Vector3(0, -0.1, 0), Vector3(ROOM.size.x + 2 * w, 0.2, ROOM.size.y + 2 * w))
	_collider(Vector3(0, -0.1, 0), Vector3(ROOM.size.x + 2 * w, 0.2, ROOM.size.y + 2 * w), "", 2)
	var ceil_mat := _stone(Color(0.22, 0.19, 0.26), Color(0.28, 0.24, 0.32), Vector2(1.1, 1.1), 0.0)
	_box_mesh(ceil_mat, Vector3(0, WALL_H + 0.1, 0), Vector3(ROOM.size.x + 2 * w, 0.2, ROOM.size.y + 2 * w))
	for wall in [
		[Vector3(0, WALL_H / 2, z0 - w / 2), Vector3(ROOM.size.x + 2 * w, WALL_H, w)],
		[Vector3(0, WALL_H / 2, z1 + w / 2), Vector3(ROOM.size.x + 2 * w, WALL_H, w)],
		[Vector3(x0 - w / 2, WALL_H / 2, 0), Vector3(w, WALL_H, ROOM.size.y)],
		[Vector3(x1 + w / 2, WALL_H / 2, 0), Vector3(w, WALL_H, ROOM.size.y)],
	]:
		_box_mesh(wall_mat, wall[0], wall[1])
		_collider(wall[0], wall[1])
	# wooden ceiling beams
	for x in [-4.5, 0.0, 4.5]:
		_part(self, m_box, Color(0.32, 0.21, 0.13), Vector3(x, WALL_H - 0.12, 0), Vector3(0.3, 0.24, ROOM.size.y))
	# two pillars in the dirty half
	for x in [-3.0, 3.0]:
		var col := Color(0.4, 0.35, 0.45)
		_part(self, m_cyl, col, Vector3(x, WALL_H / 2, -1.5), Vector3(0.9, WALL_H, 0.9))
		_part(self, m_box, col.darkened(0.15), Vector3(x, 0.12, -1.5), Vector3(1.25, 0.24, 1.25))
		_part(self, m_box, col.darkened(0.15), Vector3(x, WALL_H - 0.12, -1.5), Vector3(1.25, 0.24, 1.25))
		_collider(Vector3(x, WALL_H / 2, -1.5), Vector3(0.9, WALL_H, 0.9))
	# Rüstella was here: discarded armor and a sword stuck in the wall (decoration, not cleanable yet)
	_part(self, m_box, Color(0.75, 0.75, 0.8), Vector3(6.3, 0.15, -5.2), Vector3(0.5, 0.3, 0.35), Vector3(0.2, 0.5, 0.3), "metal")
	_part(self, m_sphere, Color(0.75, 0.75, 0.8), Vector3(5.7, 0.14, -5.4), Vector3(0.36, 0.3, 0.36), Vector3.ZERO, "metal")
	_part(self, m_box, Color(0.8, 0.8, 0.85), Vector3(-2.0, 2.3, z0 + 0.35), Vector3(0.06, 0.06, 0.8), Vector3(0.35, 0.2, 0), "metal")
	_part(self, m_box, Color(0.55, 0.35, 0.2), Vector3(-2.0, 2.15, z0 + 0.73), Vector3(0.3, 0.06, 0.06), Vector3(0.35, 0.2, 0))
	# Torches
	for p: Vector3 in [Vector3(-4.5, 2.1, z0 + 0.05), Vector3(4.5, 2.1, z0 + 0.05), Vector3(x0 + 0.05, 2.1, -1.0), Vector3(x1 - 0.05, 2.1, -1.0), Vector3(x1 - 0.05, 2.1, 4.0), Vector3(0.5, 2.1, z1 - 0.05)]:
		var holder := Node3D.new()
		holder.position = p
		add_child(holder)
		_part(holder, m_cyl, Color(0.35, 0.22, 0.12), Vector3(0, -0.15, 0), Vector3(0.1, 0.4, 0.1))
		var flame := Node3D.new()
		holder.add_child(flame)
		_part(flame, m_sphere, Color(1.0, 0.55, 0.15), Vector3(0, 0.12, 0), Vector3(0.22, 0.32, 0.22), Vector3.ZERO, "glow")
		_part(flame, m_sphere, Color(1.0, 0.92, 0.55), Vector3(0, 0.1, 0), Vector3(0.12, 0.18, 0.12), Vector3.ZERO, "glow")
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.62, 0.3)
		light.omni_range = 7.5
		light.omni_attenuation = 1.2
		var inward := Vector3(0, 0, -signf(p.z) * 0.6) if absf(p.z) > 5 else Vector3(-signf(p.x) * 0.6, 0, 0)
		light.position = inward + Vector3(0, 0.2, 0)
		holder.add_child(light)
		torches.append({"light": light, "flame": flame, "seed": p.x * 1.7 + p.z})


## Base camp at the entrance: cleaning shelf, the two drop-offs and Lumina's seal.
func _build_base_camp() -> void:
	var x0 := ROOM.position.x
	var z1 := ROOM.end.y
	# rug marks the base camp
	_part(self, m_box, Color(0.5, 0.22, 0.3), Vector3(-3.4, 0.005, 4.3), Vector3(6.4, 0.01, 3.0), Vector3.ZERO, "", false)
	_part(self, m_box, Color(0.85, 0.65, 0.3), Vector3(-3.4, 0.006, 4.3), Vector3(6.0, 0.01, 2.6), Vector3.ZERO, "", false)
	_part(self, m_box, Color(0.5, 0.22, 0.3), Vector3(-3.4, 0.007, 4.3), Vector3(5.8, 0.01, 2.4), Vector3.ZERO, "", false)

	# Putzregal against the left wall
	var shelf := Node3D.new()
	shelf.position = Vector3(x0 + 0.35, 0, 3.4)
	add_child(shelf)
	var wood := Color(0.52, 0.34, 0.2)
	for dz in [-0.85, 0.85]:
		_part(shelf, m_box, wood.darkened(0.1), Vector3(0, 1.0, dz), Vector3(0.6, 2.0, 0.08))
	for y in [0.35, 1.05, 1.75]:
		_part(shelf, m_box, wood, Vector3(0, y, 0), Vector3(0.6, 0.06, 1.78))
	# broom leaning on the shelf
	var broom := Node3D.new()
	broom.position = Vector3(0.35, 0, -0.5)
	broom.rotation = Vector3(0, 0, 0.18)
	shelf.add_child(broom)
	_part(broom, m_cyl, Color(0.6, 0.42, 0.25), Vector3(0, 0.95, 0), Vector3(0.04, 1.5, 0.04))
	_part(broom, m_cone, Color(0.98, 0.82, 0.45), Vector3(0, 0.17, 0), Vector3(0.3, 0.34, 0.14), Vector3(PI, 0, 0))
	shelf_tools["broom"] = broom
	# spray bottle on the middle board
	var spray := Node3D.new()
	spray.position = Vector3(0, 1.08, 0.35)
	shelf.add_child(spray)
	_spray_model(spray, 1.4)
	shelf_tools["spray"] = spray
	# a bucket and spare bottles as decoration
	_part(shelf, m_cyl, Color(0.55, 0.6, 0.7), Vector3(0, 0.52, -0.4), Vector3(0.3, 0.28, 0.3), Vector3.ZERO, "metal")
	_part(shelf, m_cyl, Color(0.85, 0.55, 0.75), Vector3(0, 1.88, -0.5), Vector3(0.12, 0.2, 0.12))
	_part(shelf, m_cyl, Color(0.55, 0.75, 0.95), Vector3(0, 1.88, -0.25), Vector3(0.12, 0.24, 0.12))
	_sign(Vector3(x0 + 0.4, 2.35, 3.4), "Putzregal", Vector3(0, PI / 2, 0))
	_collider(shelf.position + Vector3(0, 1.0, 0), Vector3(0.7, 2.0, 1.8), "shelf")
	drop_pos["shelf"] = Vector2(shelf.position.x, shelf.position.z)

	# Schuttrutsche in the back (south) wall: stone frame with a dark chute opening
	var chute := Node3D.new()
	chute.position = Vector3(-3.6, 0, z1 - 0.3)
	add_child(chute)
	var stone := Color(0.48, 0.44, 0.42)
	_part(chute, m_box, Color(0.03, 0.02, 0.04), Vector3(0, 0.75, 0.05), Vector3(1.0, 0.7, 0.5), Vector3.ZERO, "glow")
	_part(chute, m_box, stone, Vector3(0, 1.2, 0), Vector3(1.4, 0.2, 0.5))
	_part(chute, m_box, stone, Vector3(0, 0.3, -0.1), Vector3(1.4, 0.2, 0.7), Vector3(-0.25, 0, 0))
	for sx in [-0.6, 0.6]:
		_part(chute, m_box, stone.darkened(0.1), Vector3(sx, 0.7, 0), Vector3(0.2, 1.2, 0.5))
	_part(chute, m_box, Color(0.6, 0.5, 0.4), Vector3(0, 1.5, 0.1), Vector3(0.5, 0.35, 0.05))
	drop_nodes["chute"] = chute
	_sign(Vector3(-3.6, 1.95, z1 - 0.1), "Schuttrutsche\nnur Staub & Schutt", Vector3(0, PI, 0), Color(0.95, 0.85, 0.7))
	_collider(chute.position + Vector3(0, 0.7, 0), Vector3(1.4, 1.4, 0.7), "chute")
	drop_pos["chute"] = Vector2(chute.position.x, chute.position.z)

	# Schleimfass: a barrel with green slime glowing on top
	var barrel := Node3D.new()
	barrel.position = Vector3(-0.6, 0, z1 - 0.9)
	add_child(barrel)
	_part(barrel, m_cyl, Color(0.45, 0.3, 0.17), Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 1.0))
	for y in [0.2, 0.9]:
		_part(barrel, m_cyl, Color(0.3, 0.28, 0.3), Vector3(0, y, 0), Vector3(1.03, 0.07, 1.03), Vector3.ZERO, "metal")
	_part(barrel, m_cyl, Color(0.45, 0.95, 0.4), Vector3(0, 1.1, 0), Vector3(0.9, 0.04, 0.9), Vector3.ZERO, "glow")
	for i in 4:
		var a := i * TAU / 4.0 + 0.4
		_part(barrel, m_sphere, Color(0.6, 1.0, 0.5, 0.85), Vector3(cos(a) * 0.25, 1.13, sin(a) * 0.25), Vector3(0.14, 0.1, 0.14), Vector3.ZERO, "slime", false)
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.5, 1.0, 0.45)
	gl.light_energy = 0.6
	gl.omni_range = 2.5
	gl.position = Vector3(0, 1.4, 0)
	barrel.add_child(gl)
	drop_nodes["barrel"] = barrel
	_sign(Vector3(-0.6, 1.75, z1 - 0.9), "Schleimfass\nnur Schleim", Vector3(0, PI, 0), Color(0.7, 1.0, 0.6))
	_collider(barrel.position + Vector3(0, 0.55, 0), Vector3(1.0, 1.1, 1.0), "barrel")
	drop_pos["barrel"] = Vector2(barrel.position.x, barrel.position.z)

	# Lumina's seal on the back wall: glows brighter the cleaner the room is
	var seal := Node3D.new()
	seal.position = Vector3(2.8, 1.9, z1 - 0.02)
	seal.rotation = Vector3(PI / 2, 0, 0)
	add_child(seal)
	_part(seal, m_torus, Color(0.75, 0.65, 0.4), Vector3.ZERO, Vector3(0.6, 0.6, 0.6), Vector3.ZERO, "metal")
	seal_glow = _part(seal, m_cyl, Color(0.5, 0.45, 0.6), Vector3(0, 0, 0), Vector3(1.0, 0.02, 1.0), Vector3.ZERO, "glow", false)
	seal_glow.material_override = seal_glow.material_override.duplicate()
	_part(seal, m_box, Color(0.95, 0.9, 0.7), Vector3(0, -0.02, 0), Vector3(0.08, 0.01, 0.8), Vector3.ZERO, "glow", false)
	_part(seal, m_box, Color(0.95, 0.9, 0.7), Vector3(0, -0.02, 0), Vector3(0.8, 0.01, 0.08), Vector3.ZERO, "glow", false)
	seal_light = OmniLight3D.new()
	seal_light.light_color = Color(1.0, 0.9, 0.6)
	seal_light.omni_range = 4.0
	seal_light.position = Vector3(2.8, 1.9, z1 - 0.6)
	add_child(seal_light)
	_sign(Vector3(2.8, 2.75, z1 - 0.05), "Siegel der Göttin", Vector3(0, PI, 0), Color(1.0, 0.92, 0.6))


func _sign(p: Vector3, text: String, rot: Vector3, c := Color(1, 0.95, 0.85)) -> void:
	var l := Label3D.new()
	l.text = text
	l.position = p
	l.rotation = rot
	l.font_size = 44
	l.outline_size = 12
	l.pixel_size = 0.005
	l.modulate = c
	l.outline_modulate = Color(0.1, 0.05, 0.15)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(l)


func _spray_model(parent: Node3D, s: float) -> void:
	_part(parent, m_cyl, Color(0.45, 0.85, 0.75, 0.85), Vector3(0, 0, 0), Vector3(0.09, 0.16, 0.09) * s, Vector3.ZERO, "slime", false)
	_part(parent, m_box, Color(0.95, 0.95, 1.0), Vector3(0, 0.01, 0.046 * s), Vector3(0.06, 0.06, 0.005) * s, Vector3.ZERO, "", false)
	_part(parent, m_cyl, Color(0.95, 0.95, 0.98), Vector3(0, 0.1 * s, 0), Vector3(0.05, 0.05, 0.05) * s, Vector3.ZERO, "", false)
	_part(parent, m_box, Color(0.95, 0.4, 0.55), Vector3(0, 0.13 * s, -0.03 * s), Vector3(0.04, 0.035, 0.09) * s, Vector3.ZERO, "", false)
	_part(parent, m_box, Color(0.95, 0.4, 0.55), Vector3(0, 0.09 * s, -0.04 * s), Vector3(0.015, 0.05, 0.015) * s, Vector3(0.3, 0, 0), "", false)


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.collision_mask = 1
	player.position = Vector3(-3.0, 0, 3.6)
	add_child(player)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.35
	sh.height = 1.4
	cs.shape = sh
	cs.position = Vector3(0, 0.75, 0)
	player.add_child(cs)
	camera = Camera3D.new()
	camera.position = Vector3(0, EYE_H, 0)
	camera.fov = 70.0
	camera.near = 0.03
	player.add_child(camera)
	# Ysabael's arm: dark witch sleeve with a golden cuff, coming from the lower right of the view.
	# It follows the hand but does not tilt with the tool.
	arm = Node3D.new()
	camera.add_child(arm)
	var axis := Vector3(0.25, -0.45, 0.85).normalized()
	var arm_rot := Basis(Quaternion(Vector3.UP, axis)).get_euler()
	_part(arm, m_cyl, Color(0.24, 0.15, 0.34), axis * 0.24, Vector3(0.12, 0.36, 0.12), arm_rot, "", false)
	_part(arm, m_cyl, Color(0.95, 0.78, 0.38), axis * 0.06, Vector3(0.13, 0.035, 0.13), arm_rot, "", false)
	_part(arm, m_cyl, Color(0.24, 0.15, 0.34), axis * 0.075, Vector3(0.15, 0.03, 0.15), arm_rot, "", false)
	# The hand holds the tool.
	hand = Node3D.new()
	camera.add_child(hand)
	_part(hand, m_sphere, Color(1.0, 0.86, 0.76), Vector3(0, 0, 0), Vector3(0.07, 0.085, 0.075), Vector3.ZERO, "", false)
	var broom := Node3D.new()
	hand.add_child(broom)
	_part(broom, m_cyl, Color(0.6, 0.42, 0.25), Vector3(0, -0.35, 0), Vector3(0.035, 1.3, 0.035), Vector3.ZERO, "", false)
	_part(broom, m_cyl, Color(0.55, 0.3, 0.7), Vector3(0, -0.98, 0), Vector3(0.08, 0.04, 0.08), Vector3.ZERO, "", false)
	_part(broom, m_cone, Color(0.98, 0.82, 0.45), Vector3(0, -1.14, 0), Vector3(0.24, 0.3, 0.12), Vector3.ZERO, "", false)
	tool_models["broom"] = broom
	var spray := Node3D.new()
	spray.position = Vector3(0, 0.02, -0.03)
	hand.add_child(spray)
	_spray_model(spray, 1.0)
	tool_models["spray"] = spray
	for k in tool_models:
		tool_models[k].visible = false


func _build_effects() -> void:
	# Small aim circle where the crosshair meets floor or wall (radius = TOOL_RADIUS)
	aim_ring = Node3D.new()
	add_child(aim_ring)
	for state in ["idle", "good", "bad"]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = {"idle": Color(1, 1, 1, 0.5), "good": Color(0.55, 1.0, 0.6, 0.85), "bad": Color(1.0, 0.6, 0.3, 0.85)}[state]
		m.no_depth_test = true
		ring_mats[state] = m
	var ring := MeshInstance3D.new()
	ring.mesh = m_torus
	ring.scale = Vector3(1, 0.3, 1)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	aim_ring.add_child(ring)
	# Particles: one MultiMesh of little spheres
	var mmi := MultiMeshInstance3D.new()
	particle_mm = MultiMesh.new()
	particle_mm.transform_format = MultiMesh.TRANSFORM_3D
	particle_mm.use_colors = true
	var pm := SphereMesh.new()
	pm.radius = 0.5
	pm.height = 1.0
	pm.radial_segments = 8
	pm.rings = 4
	particle_mm.mesh = pm
	particle_mm.instance_count = MAX_PARTICLES
	particle_mm.visible_instance_count = 0
	mmi.multimesh = particle_mm
	var pmat := StandardMaterial3D.new()
	pmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pmat.vertex_color_use_as_albedo = true
	pmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmi.material_override = pmat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-20, -5, -20), Vector3(40, 20, 40))
	add_child(mmi)
	for i in 16:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.font_size = 48
		l.outline_size = 14
		l.pixel_size = 0.0028
		l.visible = false
		l.render_priority = 2
		l.outline_render_priority = 1
		add_child(l)
		labels.append(l)
