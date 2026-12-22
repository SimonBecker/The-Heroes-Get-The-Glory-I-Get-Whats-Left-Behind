extends Node3D
## Dungeon 1: the sorting test room grown into a whole first-person dungeon.
##
## The map (scripts/dungeon_data.gd) is drawn as text and turned into floors, walls, ceilings and pillars here.
## Lumina's sealed doors split it into eleven small sections (D.SECTIONS). Her seal in the base camp glows brighter
## the cleaner the dungeon gets, and she opens the next doors once the current section is mostly clean (D.SEALS). Hero footprints lead to secret walls, and every secret room holds a find for
## the album (the golden pan is the dungeon's one legendary item). The sorting loop is the same as in the test
## room: aim at one stain, the right tool cleans it, one bag holds one kind of dirt, bring it to the matching
## drop-off for mana. Everything is built from Godot primitives, like the other prototypes.

const D := preload("res://scripts/dungeon_data.gd")
const StoneShader := preload("res://scripts/stone.gdshader")
const GlowShader := preload("res://scripts/glow_sprite.gdshader")
const VignetteShader := preload("res://scripts/vignette.gdshader")
const LuminaModel := preload("res://scripts/lumina_model.gd")
const HeroBook := preload("res://scripts/hero_book.gd")
const SAVE_PATH := "user://dungeon_1.json"
const OLD_PROTOTYPE := "res://main_3d.tscn"

const EYE_H := 1.5
const REACH := 3.2  # how far the crosshair reaches for cleaning
const USE_REACH := 2.6  # how far away shelf, drop-offs, doors and finds can be used
const TOOL_RADIUS := 0.3  # the tool only works in this small circle around the aimed spot
const BROOM_RADIUS_2 := 0.42  # with the "Breiter Besenkopf" upgrade
const PLAYER_SPEED := 4.2
const MOUSE_SENS := 0.0025
const TURN_SPEED := 2.2
const PITCH_MIN := -1.45
const PITCH_MAX := 1.2
const MAX_PARTICLES := 600
const MAX_SMEARS := 4  # a stain can grow at most this many extra blobs from wrong tools
const CHUNK := 6  # floors and walls are built in blocks of 6 x 6 m, so each block only gets the torches near it
const TORCH_SPACING := 5.5
const LIGHT_DIST := 22.0  # torches further away than this are switched off
const DRAW_DIST := 30.0  # dirt further away than this is hidden

# Balancing (start values from the game design doc, to be tuned while testing)
const BAG_SIZE := 6
const BAG_SIZE_2 := 10
const BAG_SIZE_3 := 14
const MANA_PER_UNIT := 2
const SHINE_BONUS := 1  # per stain that was cleaned without smearing it first
const FULL_BAG_BONUS := 3
const ROOM_BONUS := 10
const SEAL_BONUS := 10  # each time Lumina opens the next section
const DUNGEON_BONUS := 60

const TOOLS := {
	"broom": {"name": "Besen", "cleans": "dust", "what": "Staub, Glitzer & Krümel"},
	"spray": {"name": "Anti-Schleim-Spray", "cleans": "slime", "what": "Schleimflecken"},
	"tongs": {"name": "Greifzange", "cleans": "loot", "what": "Heldenkram"},
}
const TOOL_ORDER := ["broom", "spray", "tongs"]
const DIRT := {
	"dust": {"name": "Staub", "tool": "broom", "to_drop": "zur Schuttrutsche", "hp": 0.45, "color": Color(0.85, 0.75, 0.6)},
	"slime": {"name": "Schleim", "tool": "spray", "to_drop": "zum Schleimfass", "hp": 0.65, "color": Color(0.5, 0.95, 0.45)},
	"loot": {"name": "Heldenkram", "tool": "tongs", "to_drop": "zur Schatztruhe in der Schatzkammer", "hp": 0.45, "color": Color(1.0, 0.85, 0.4)},
}
const DROPS := {
	"chute": {"name": "Schuttrutsche", "accepts": ["dust"], "into": "in die Schuttrutsche"},
	"barrel": {"name": "Schleimfass", "accepts": ["slime"], "into": "ins Schleimfass"},
	"chest": {"name": "Schatztruhe", "accepts": ["loot"], "into": "in die Schatztruhe"},
	"portal": {"name": "Abgabe-Portal", "accepts": ["dust", "slime"], "into": "ins Abgabe-Portal"},
	"portal2": {"name": "Abgabe-Portal", "accepts": ["dust", "slime", "loot"], "into": "ins Abgabe-Portal"},
}
const DIRS := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]
const DIRS8 := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0), Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]

const LUMINA_HOME := Vector3(4.4, 0, 4.5)  # in the base camp, right next to her seal
const SUMMON_POS := Vector3(4.8, 0, -0.5)  # the heroes' summoning circle in the base camp
const HERO_ROUTE := ["Z", "V", "G", "K", "F", "J", "T", "L", "W", "Y", "R", "M", "X"]  # rooms a hero storms through, in this order
const HERO_REVEAL := 3.6  # dirt appears where the hero runs past
const HELM_SPOT := Vector3(15.3, 0, -46.6)  # Rüstella's old helmet in the boss room, left of the throne: the Helm-Schleim lives in it
const HELPER_RATE := [0.0, 0.45, 0.7, 1.0]  # per helper level: how fast he cleans (the player's tool does 1.0)
const HELPER_BAG := [0, 3, 5, 8]  # per helper level: stains in his little bag
const HELPER_SPEED := [0.0, 4.6, 5.0, 5.6]
const HELPER_RANGE := 6.0  # he only cleans stains this close to Ysabael

var rng := RandomNumberGenerator.new()  # effects, smearing, monsters
var gen := RandomNumberGenerator.new()  # dirt placement, seeded so a saved game gets the same dirt back
var t := 0.0

# progress (saved)
var mana := 0
var upgrades := {"bag": false, "nozzle": false, "shoes": false, "broomhead": false, "bag3": false, "portal": false, "finder": false, "portal2": false, "helm2": false, "helm3": false}
var tools_owned: Array = []
var tool := ""  # tool in hand, "" = empty hands
var bag_kind := ""  # "" while the bag is empty
var bag_count := 0
var bag_shine := 0
var dirt_seed := 0
var run := 1  # how many heroes went through so far
var done_ids := {}  # ids of cleaned stains (from the save file)
var album: Array = []
var has_save := false
var start_pos := Vector3(-3.0, 0, 1.0)
var start_yaw := -PI / 2  # looking at Lumina and the summoning circle
var all_clean := false
var first_run_pending := false  # a brand new game starts with Rüstella storming through

# map
var cell_room := {}  # Vector2i -> room letter (pillars and doors belong to a neighboring room, secret walls to their secret room)
var cell_h := {}  # Vector2i -> ceiling height
var rooms := {}  # letter -> {cells, inner, center, visited, clean, area}
var cell_section := {}  # Vector2i -> section number (sealed doors and secret rooms have none)
var gate_cells := {}  # door number -> Array[Vector2i]
var gate_at := {}  # Vector2i -> door number
var secret_cells := {}  # secret room letter -> Array[Vector2i]
var map_w := 0
var map_h := 0
var blocked: Array = []  # Vector3(x, z, radius): props that dirt and torches keep away from

# stains: {id, kind, room, center: Vector3, normal: Vector3, root: Node3D, blobs: Array, smears, smear_cd, done, smeared, item}
# blob:   {pos: Vector3 (world), local: Vector3, r: float, hp: float, max_hp: float, node: Node3D, hit: float}
var stains: Array = []

# first person
var player: CharacterBody3D
var camera: Camera3D
var hand: Node3D
var arm: Node3D
var tool_models := {}
var tong_arms: Array = []
var yaw := PI / 2
var pitch := -0.3
var walk_phase := 0.0
var clean_held := false  # left mouse button held while looking around
var working := 0.0  # 0..1, how much the tool is in use (for the animation)
var current_room := ""

# what the crosshair points at (updated in _physics_process)
var aim_hit := false
var aim_pos := Vector3.ZERO
var aim_normal := Vector3.UP
var aim_use := ""  # id of the thing under the crosshair or right next to Ysabael (shelf, drop-off, door, ...)

# world objects
var drop_nodes := {}
var drop_pos := {}
var shelf_tools := {}
var gates := {}  # door number -> {open, section (behind the door), body, mesh, label}
var section_total := {}  # section -> stains in it (without hero loot)
var section_done := {}  # section -> cleaned ones of these
var secrets := {}  # letter -> {open, body, nodes}
var collect_nodes := {}  # secret room letter -> Node3D of the find
var tongs_pickup: Node3D
var seal_glow: MeshInstance3D
var seal_light: OmniLight3D
var seal_gems := {}  # section -> MeshInstance3D
var aim_ring: Node3D
var ring_mats := {}
var torches: Array = []
var monsters: Array = []
var boss: Node3D
var boss_body: Node3D
var boss_stars: Node3D
var boss_label: Label3D
var boss_up := false
var boss_talk := 0.0
var particles: Array = []
var particle_mm: MultiMesh
var labels: Array = []
var label_next := 0
var cull_timer := 0.0
var save_timer := 0.0

# Lumina in person, and the hero who is storming through right now
var lumina: Node3D
var lumina_body: Node3D
var lumina_name: Label3D
var lumina_away := 0.0  # > 0: she is visiting Ysabael somewhere, then she goes home
var summon_ring: Node3D
var summon_light: OmniLight3D
var hero := {}  # empty while no hero is in the dungeon
var camp_mess: Array = []  # Rüstella's armor and sword in the base camp, they appear when she runs through
var hero_banner: Label
var talk_panel: PanelContainer
var talk_title: Label
var talk_text: Label
var talk_box: VBoxContainer
var hero_book: Control
var gossip_next := 0

# Helm-Schleim, the helper (found in the boss room)
var helper_found := false
var helper_bag_kind := ""
var helper_bag_count := 0
var helper := {}  # empty until he is found
var helm_spot: Node3D  # his helmet lying in the boss room before that
var helm_wobble := 2.0

# UI
var ui: Control
var crosshair: Control
var mana_label: Label
var room_label: Label
var seal_label: Label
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
var reset_armed := false
var minimap: Control
var map_img: Image
var map_tex: ImageTexture
var bigmap_open := false

var _mats := {}
var m_sphere: SphereMesh
var m_quad := QuadMesh.new()
var m_box: BoxMesh
var m_cyl: CylinderMesh
var m_cone: CylinderMesh
var m_torus: TorusMesh


func _ready() -> void:
	rng.randomize()
	_load()
	_make_meshes()
	_index_map()
	_build_environment()
	_build_level()
	_build_base_camp()
	_build_lumina()
	_build_summon_circle()
	_build_decor()
	_build_gates()
	_build_secrets()
	_build_boss()
	_build_helm_spot()
	_place_torches()
	_build_player()
	_build_effects()
	_build_ui()
	_build_talk_ui()
	_spawn_dirt()
	_apply_progress()
	first_run_pending = not has_save
	if first_run_pending:
		_prepare_first_run()
	if dungeon_rebuilt:
		_say(D.REBUILT, 0.0)
	elif has_save:
		_say("Willkommen zurück, Ysabael! Der Dungeon wartet. (Held Nummer %d war zuletzt hier.)\n\n(Klick ins Bild, um weiterzuputzen. M zeigt die große Karte.)" % run, 0.0)
	else:
		_say(D.INTRO, 0.0)
	_update_camera(0.0)
	_redraw_map()


# ---------------------------------------------------------------- input

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_captured():
		yaw = wrapf(yaw - event.relative.x * MOUSE_SENS, -PI, PI)
		pitch = clampf(pitch - event.relative.y * MOUSE_SENS, PITCH_MIN, PITCH_MAX)
	elif event is InputEventMouseButton and event.pressed:
		match event.button_index:
			MOUSE_BUTTON_LEFT:
				if _menu_open():
					return
				if intro_open:
					_close_intro()
				if bigmap_open:
					bigmap_open = false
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
				if talk_panel.visible:
					_close_talk()
				elif shelf_panel.visible:
					_close_shelf()
				elif bigmap_open:
					bigmap_open = false
				else:
					set_mouse_look(false)
			KEY_E, KEY_F:
				if talk_panel.visible:
					_close_talk()
				elif shelf_panel.visible:
					_close_shelf()
				elif aim_use != "":
					_use(aim_use)
			KEY_1:
				_equip("broom")
			KEY_2:
				_equip("spray")
			KEY_3:
				_equip("tongs")
			KEY_M, KEY_TAB:
				bigmap_open = not bigmap_open
			KEY_R:
				if all_clean and hero.is_empty():
					_next_hero()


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
	if not _menu_open():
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


## Ray from the eyes through the crosshair: finds the aimed spot on floor or wall, and usable things.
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
	_update_room()
	var can_work := clean_held and mouse_captured() and not _menu_open() and tool != "" and aim_hit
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
	_update_gate_labels()
	_update_monsters(delta)
	_update_boss(delta)
	_update_lumina(delta)
	_update_hero(delta)
	_update_helper(delta)
	_update_particles(delta)
	_update_labels(delta)
	_update_ui(delta)
	minimap.queue_redraw()
	cull_timer -= delta
	if cull_timer <= 0.0:
		cull_timer = 0.4
		_cull()
	save_timer += delta
	if save_timer > 15.0:
		_save()


func _update_camera(delta: float) -> void:
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.1
	if moving:
		walk_phase += delta * 9.0
	else:
		walk_phase = lerpf(walk_phase, roundf(walk_phase / PI) * PI, minf(1.0, delta * 10.0))
	player.rotation.y = yaw
	camera.rotation.x = pitch
	camera.position.y = EYE_H + absf(sin(walk_phase)) * 0.04


## Notices when Ysabael walks into a room for the first time.
func _update_room() -> void:
	var c := _to_cell(player.position)
	var r: String = cell_room.get(c, "")
	if r == "" or r == current_room:
		return
	current_room = r
	var room: Dictionary = rooms[r]
	if not room["visited"]:
		room["visited"] = true
		_redraw_map()
		if D.ROOM_LINES.has(r) and not intro_open:
			_say(D.ROOM_LINES[r].replace("{held}", _hero_for_run(run)["name"]), 8.0)


## Hides dirt far away and switches off far torches (keeps the browser version smooth).
func _cull() -> void:
	var pp := player.position
	for s in stains:
		if not s["done"] and not s.get("pending", false) and is_instance_valid(s["root"]):
			s["root"].visible = pp.distance_to(s["center"]) < DRAW_DIST
	for m in monsters:
		m["node"].visible = pp.distance_to(m["node"].position) < DRAW_DIST


# ---------------------------------------------------------------- cleaning and sorting

func tool_radius() -> float:
	return BROOM_RADIUS_2 if tool == "broom" and upgrades["broomhead"] else TOOL_RADIUS


## Works the tool on every blob of dirt inside the small circle around the aimed spot.
func _use_tool(at: Vector3, delta: float) -> void:
	var cleans: String = TOOLS[tool]["cleans"]
	var rate := 1.3 if tool == "spray" and upgrades["nozzle"] else 1.0
	var radius := tool_radius()
	if tool == "spray" and rng.randf() < delta * 40.0:
		_mist(at)
	for s in stains.duplicate():
		if s["done"] or s.get("pending", false):
			continue
		var touched: Array = []
		for b in s["blobs"]:
			if b["pos"].distance_to(at) <= radius + b["r"] * 0.8:
				touched.append(b)
		if touched.is_empty():
			continue
		if s["kind"] != cleans:
			if s["kind"] == "loot" or tool == "tongs":
				_wrong_tool_hint(s)
				for b in touched:
					b["hit"] = 0.15
			else:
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
				if s["kind"] == "loot":
					_fly_to_bag(b["node"])
				else:
					b["node"].queue_free()
					_poof(b["pos"] + s["normal"] * 0.05, DIRT[s["kind"]]["color"], 5)
		if s["blobs"].is_empty():
			_finish_stain(s)


func _wrong_tool_hint(s: Dictionary) -> void:
	if s["kind"] == "loot":
		if tools_owned.has("tongs"):
			_hint("Damit schiebst du den Kram nur herum. Heldenkram sammelst du mit der Greifzange (Taste 3).")
		else:
			_hint("Damit schiebst du den Kram nur herum. Du brauchst eine Greifzange. Vielleicht im Wachraum?")
	else:
		_hint("Die Greifzange greift ins Leere. Für %s nimm %s." % [DIRT[s["kind"]]["name"], "den Besen" if s["kind"] == "dust" else "das Anti-Schleim-Spray"])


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
	_add_blob(s, np, rng.randf_range(0.06, 0.09), rng)
	_poof(s["root"].to_global(np), _stain_color(s), 4)


func _finish_stain(s: Dictionary) -> void:
	s["done"] = true
	done_ids[s["id"]] = true
	bag_kind = s["kind"]
	bag_count += 1
	var p: Vector3 = s["center"] + s["normal"] * 0.15
	if s["kind"] == "loot":
		bag_shine += 1
		_float_text(p + Vector3(0, 0.35, 0), s["item"]["name"], Color(1.0, 0.88, 0.5))
	elif not s.get("smeared", false):
		bag_shine += 1
		_float_text(p + Vector3(0, 0.25, 0), "Perfekt!", Color(1.0, 0.95, 0.6))
		for i in 10:
			_spark(p + Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, 0.3), rng.randf_range(-0.3, 0.3)), Color(1.0, 0.95, 0.6))
	else:
		_float_text(p + Vector3(0, 0.25, 0), "Sauber", Color(0.9, 0.95, 1.0))
	_poof(p, Color(1, 1, 1, 0.8), 8)
	s["root"].queue_free()
	if bag_count >= bag_cap():
		_hint("Beutel voll! Ab %s." % DIRT[bag_kind]["to_drop"])
	_check_room(s["room"], true)
	_check_gates(true)
	_save()


## Loot flies from the floor into Ysabael's bag.
func _fly_to_bag(node: Node3D) -> void:
	var gt := node.global_transform
	node.get_parent().remove_child(node)
	add_child(node)
	node.global_transform = gt
	var target := camera.global_position + camera.global_basis * Vector3(0.25, -0.45, -0.3)
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(node, "global_position", target, 0.28).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_property(node, "scale", Vector3.ONE * 0.15, 0.28)
	tw.chain().tween_callback(node.queue_free)


func bag_cap() -> int:
	if upgrades["bag3"]:
		return BAG_SIZE_3
	return BAG_SIZE_2 if upgrades["bag"] else BAG_SIZE


func stains_left() -> int:
	var n := 0
	for s in stains:
		if not s["done"]:
			n += 1
	return n


func room_left(letter: String) -> int:
	var n := 0
	for s in stains:
		if s["room"] == letter and not s["done"]:
			n += 1
	return n


## Counts the stains per section. Hero loot is left out: the seals must not wait for the Greifzange.
func _count_sections() -> void:
	for n in D.SECTIONS:
		section_total[n] = 0
		section_done[n] = 0
	for s in stains:
		if s["kind"] == "loot":
			continue
		section_total[s["section"]] += 1
		if s["done"]:
			section_done[s["section"]] += 1


## 0..1: how clean a section is.
func section_ratio(n: int) -> float:
	return 1.0 if section_total[n] == 0 else float(section_done[n]) / float(section_total[n])


func section_open(n: int) -> bool:
	for g in gates:
		if gates[g]["section"] == n:
			return gates[g]["open"]
	return true


## The entry of D.SEALS that opens a section.
func _seal_for(section: int) -> Dictionary:
	for seal: Dictionary in D.SEALS:
		if seal["opens"].has(section):
			return seal
	return {}


## How many stains are missing in a section before its part of the seal is done.
func _seal_missing(seal: Dictionary, section: int) -> int:
	return maxi(0, ceili(section_total[section] * float(seal["at"]) - 0.001) - section_done[section])


## "Pilzgrotte: noch 8 Flecken" for every section the seal is still waiting for.
func _seal_parts(seal: Dictionary) -> Array:
	var parts: Array = []
	for n in seal["needs"]:
		var left := _seal_missing(seal, n)
		if left > 0:
			parts.append("%s: noch %d %s" % [D.SECTIONS[n]["name"], left, "Fleck" if left == 1 else "Flecken"])
	return parts


## The next seal that is still closed, {} when all are open.
func _next_seal() -> Dictionary:
	for seal: Dictionary in D.SEALS:
		if not section_open(seal["opens"][0]):
			return seal
	return {}


## A room with no dirt left gets its monsters back (and a little bonus, unless we are just loading).
func _check_room(letter: String, announce: bool) -> void:
	var room: Dictionary = rooms[letter]
	if room["clean"] or room_left(letter) > 0:
		return
	room["clean"] = true
	var info: Dictionary = D.ROOMS[letter]
	var names: Array = []
	for m in info["monsters"]:
		for i in m[1]:
			_spawn_monster(m[0], letter, announce)
		names.append(D.MONSTER_NAMES[m[0]])
	if letter == "X":
		_boss_stand_up(announce)
	_redraw_map()
	if not announce:
		return
	mana += ROOM_BONUS
	var who := ""
	if names.size() == 1:
		who = " Die %s ziehen wieder ein." % names[0]
	elif names.size() > 1:
		who = " %s und %s ziehen wieder ein." % [", ".join(names.slice(0, names.size() - 1)), names[-1]]
	_say("%s ist blitzblank!%s\n(+%d Mana Raum-Bonus)" % [info["name"], who, ROOM_BONUS], 6.0)
	if stains_left() == 0:
		all_clean = true
		mana += DUNGEON_BONUS
		_lumina_visit_player()
		_say(D.ALL_CLEAN + "\n(+%d Mana Dungeon-Bonus)" % DUNGEON_BONUS, 0.0)


func _check_gates(announce: bool) -> void:
	_count_sections()
	for seal: Dictionary in D.SEALS:
		if section_open(seal["opens"][0]) or not section_open(seal["needs"][0]) or not _seal_parts(seal).is_empty():
			continue
		var nearest := -1
		for n in gates:
			if not seal["opens"].has(gates[n]["section"]):
				continue
			_open_gate(n, announce)
			if nearest < 0 or player.position.distance_to(gates[n]["center"]) < player.position.distance_to(gates[nearest]["center"]):
				nearest = n
		if announce:
			_lumina_visit_gate(nearest)
			mana += SEAL_BONUS
			_say(seal["line"] + "\n(+%d Mana Siegel-Bonus)" % SEAL_BONUS, 8.0)


# ---------------------------------------------------------------- shelf, drop-offs, doors, secrets

func _use(id: String) -> void:
	if id == "shelf":
		_open_shelf()
	elif id == "lumina":
		_open_talk()
	elif DROPS.has(id):
		_deliver(id)
	elif id.begins_with("gate:"):
		var n := int(id.substr(5))
		_hint("Lumina öffnet diese Tür, wenn genug geputzt ist.  " + "  ·  ".join(_seal_parts(_seal_for(gates[n]["section"]))))
	elif id.begins_with("secret:"):
		var letter := id.substr(7)
		var locked := _secret_locked(letter)
		if locked > 0:
			_hint(D.SECRET_SEALED % D.SECTIONS[locked]["name"])
		else:
			_open_secret(letter, true)
	elif id.begins_with("collect:"):
		_collect(id.substr(8))
	elif id == "pickup:tongs":
		_take_tongs()
	elif id == "helm":
		_use_helm()


func _deliver(id: String) -> void:
	var accepts: Array = DROPS[id]["accepts"]
	if bag_count == 0:
		_hint("Dein Beutel ist noch leer. Hier kommt %s rein." % " und ".join(accepts.map(func(k): return DIRT[k]["name"])))
		return
	if not accepts.has(bag_kind):
		_say("Huch, das ist doch das %s! %s gehört %s." % [DROPS[id]["name"], DIRT[bag_kind]["name"], DIRT[bag_kind]["to_drop"]] if id != "chute" and id != "chest" else "Huch, das ist doch die %s! %s gehört %s." % [DROPS[id]["name"], DIRT[bag_kind]["name"], DIRT[bag_kind]["to_drop"]], 5.0)
		return
	var full := bag_count >= bag_cap()
	var gain := bag_count * MANA_PER_UNIT + bag_shine * SHINE_BONUS + (FULL_BAG_BONUS if full else 0)
	mana += gain
	var p: Vector3 = drop_nodes[id].global_position + Vector3(0, 1.2, 0)
	_float_text(p + Vector3(0, 0.4, 0), "+%d Mana" % gain, Color(0.7, 0.9, 1.0), 1.4)
	_poof(p, DIRT[bag_kind]["color"], 22)
	for i in 14:
		_spark(p + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, 0.6), rng.randf_range(-0.4, 0.4)), Color(0.7, 0.9, 1.0))
	# "Plopp": the drop-off squashes and bounces back
	var node: Node3D = drop_nodes[id]
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(1.15, 0.8, 1.15), 0.08)
	tw.tween_property(node, "scale", Vector3(0.95, 1.1, 0.95), 0.1)
	tw.tween_property(node, "scale", Vector3.ONE, 0.15)
	var detail := "%d × %s" % [bag_count, DIRT[bag_kind]["name"]]
	if bag_shine > 0:
		detail += ", %d × perfekt" % bag_shine
	if full:
		detail += ", voller Beutel"
	var lines: Array = D.DELIVER_LINES[bag_kind]
	if not (all_clean and stains_left() == 0 and bubble_time <= 0.0 and bubble.visible):
		_say("%s\n(+%d Mana: %s)" % [lines[rng.randi() % lines.size()], gain, detail], 6.0)
	bag_kind = ""
	bag_count = 0
	bag_shine = 0
	_helper_copy_deliver(id)
	_save()


func _equip(id: String) -> void:
	if not tools_owned.has(id):
		if id == "tongs":
			_hint("Eine Greifzange hast du noch nicht. Lumina meint, im Wachraum hängt eine.")
		else:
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
	_save()


func _take_tongs() -> void:
	if tools_owned.has("tongs"):
		return
	tools_owned.append("tongs")
	tongs_pickup.visible = false
	for c in tongs_pickup.get_children():
		if c is StaticBody3D:
			c.queue_free()
	_equip("tongs")
	_say("Die Greifzange! Damit sammelst du Heldenkram ein: leere Tränke, alte Rüstungen, Selfie-Stäbe... Alles kommt in die Schatztruhe in der Schatzkammer. (Taste 3)", 8.0)
	_save()


func _buy(id: String) -> void:
	for u in D.UPGRADES:
		if u["id"] == id and not upgrades[id] and mana >= u["cost"] and _needs_ok(u):
			mana -= u["cost"]
			upgrades[id] = true
			if id == "portal":
				_build_portal()
				_say("Ich habe dir ein Abgabe-Portal an die Kreuzung gezaubert. Staub und Schleim kannst du jetzt auch dort abgeben!", 6.0)
			elif id == "portal2":
				_build_portal2()
				_say("Ein Abgabe-Portal in der Rüstkammer! Da passt alles rein: Staub, Schleim und Heldenkram. Der Weg vom Bossraum wird viel kürzer.", 7.0)
			_save()
	_fill_shelf()


func _open_shelf() -> void:
	reset_armed = false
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
		var what: String = TOOLS[id]["what"]
		var key := TOOL_ORDER.find(id) + 1
		if tools_owned.has(id):
			b.text = "%s  (hast du schon)\nfür %s · Taste %d" % [TOOLS[id]["name"], what, key]
			b.pressed.connect(_equip.bind(id))
		elif id == "tongs":
			b.text = "%s  (nicht im Regal)\nLumina sagt, im Wachraum hängt eine." % TOOLS[id]["name"]
			b.disabled = true
		else:
			b.text = "%s nehmen\nfür %s · Taste %d" % [TOOLS[id]["name"], what, key]
			b.pressed.connect(_take_tool.bind(id))
		shelf_box.add_child(b)
	_shelf_heading("Verbesserungen  ·  du hast %d Mana" % mana)
	for u in D.UPGRADES:
		var b := _shelf_button()
		if upgrades[u["id"]]:
			b.text = "%s  (gekauft)\n%s" % [u["name"], u["desc"]]
			b.disabled = true
		elif u.get("needs", "") == "helper" and not helper_found:
			b.text = "???  ·  %d Mana\nIrgendwo im Dungeon versteckt sich jemand, der dir helfen will..." % u["cost"]
			b.disabled = true
		elif not _needs_ok(u):
			b.text = "%s  ·  %d Mana\nerst %s kaufen" % [u["name"], u["cost"], _upgrade_name(u["needs"])]
			b.disabled = true
		else:
			b.text = "%s  ·  %d Mana\n%s" % [u["name"], u["cost"], u["desc"]]
			b.disabled = mana < u["cost"]
			b.pressed.connect(_buy.bind(u["id"]))
		shelf_box.add_child(b)
	_shelf_heading("Sammelalbum  ·  %d von %d" % [album.size(), D.COLLECTIBLES.size()])
	for letter in D.COLLECTIBLES:
		var c: Dictionary = D.COLLECTIBLES[letter]
		var l := Label.new()
		l.text = ("•  " + c["name"]) if album.has(c["id"]) else "•  ???  (irgendwo versteckt)"
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Color(1.0, 0.9, 0.6) if album.has(c["id"]) else Color(0.6, 0.56, 0.68))
		shelf_box.add_child(l)
	var close := _shelf_button()
	close.text = "Zurück an die Arbeit  (E)"
	close.custom_minimum_size.y = 44
	close.pressed.connect(_close_shelf)
	shelf_box.add_child(close)
	var old := _small_button("Zum alten 3D-Prototyp wechseln")
	old.pressed.connect(func(): get_tree().change_scene_to_file(OLD_PROTOTYPE))
	shelf_box.add_child(old)
	var reset := _small_button("Wirklich ALLES zurücksetzen? Nochmal klicken." if reset_armed else "Spielstand zurücksetzen")
	reset.pressed.connect(_reset_pressed)
	shelf_box.add_child(reset)


func _needs_ok(u: Dictionary) -> bool:
	if not u.has("needs"):
		return true
	return helper_found if u["needs"] == "helper" else upgrades[u["needs"]]


func _upgrade_name(id: String) -> String:
	for u in D.UPGRADES:
		if u["id"] == id:
			return u["name"]
	return id


func _reset_pressed() -> void:
	if not reset_armed:
		reset_armed = true
		_fill_shelf()
		return
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
	set_mouse_look(false)
	get_tree().reload_current_scene()


func _shelf_heading(text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 15)
	l.add_theme_color_override("font_color", Color(0.78, 0.74, 0.86))
	shelf_box.add_child(l)


func _shelf_button() -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(400, 54)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 15)
	return b


func _small_button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.flat = true
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", Color(0.7, 0.66, 0.78))
	return b


## A random spot on a sealed door, seen from its middle.
func _gate_offset(n: int) -> Vector3:
	var along := rng.randf_range(-1.4, 1.4)
	var across := rng.randf_range(-0.25, 0.25)
	var up := rng.randf_range(-1.2, 1.2)
	return Vector3(along, up, across) if gates[n]["along_x"] else Vector3(across, up, along)


func _open_gate(n: int, animate: bool) -> void:
	var g: Dictionary = gates[n]
	g["open"] = true
	if is_instance_valid(g["body"]):
		g["body"].queue_free()
	g["label"].visible = false
	var mesh: MeshInstance3D = g["mesh"]
	if animate:
		var p := mesh.global_position
		for i in 30:
			_spark(p + _gate_offset(n), Color(0.85, 0.6, 1.0))
		var tw := create_tween()
		tw.tween_property(mesh, "scale", Vector3(1, 0.02, 1), 0.8).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
		tw.tween_callback(mesh.hide)
	else:
		mesh.hide()
	_redraw_map()


## A secret wall must not lead around a seal (the shortcut from the Wachraum to the boss room).
## Returns the still sealed section behind it, 0 if it may be opened.
func _secret_locked(letter: String) -> int:
	for c: Vector2i in secret_cells[letter]:
		for d: Vector2i in DIRS:
			var n: int = cell_section.get(c + d, 0)
			if n > 0 and not section_open(n):
				return n
	return 0


func _open_secret(letter: String, animate: bool) -> void:
	var sc: Dictionary = secrets[letter]
	if sc["open"]:
		return
	sc["open"] = true
	if is_instance_valid(sc["body"]):
		sc["body"].queue_free()
	for node: Node3D in sc["nodes"]:
		if animate:
			var tw := create_tween()
			tw.tween_property(node, "position:y", -float(node.get_meta("h")) / 2.0 - 0.1, 1.4).set_trans(Tween.TRANS_SINE)
			tw.tween_callback(node.hide)
			for i in 26:
				_poof(node.global_position + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(-1.2, 0.6), rng.randf_range(-0.5, 0.5)), Color(0.6, 0.55, 0.6), 1)
		else:
			node.hide()
	if animate:
		_float_text(sc["nodes"][0].global_position + Vector3(0, 0.6, 0), "Geheimgang!", Color(1.0, 0.85, 0.5), 1.4)
		_say(D.SECRET_LINES[letter], 7.0)
		_save()
	_redraw_map()


func _collect(letter: String) -> void:
	var c: Dictionary = D.COLLECTIBLES[letter]
	if album.has(c["id"]):
		return
	album.append(c["id"])
	var node: Node3D = collect_nodes[letter]
	for i in 24:
		_spark(node.global_position + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(0, 0.8), rng.randf_range(-0.4, 0.4)), Color(1.0, 0.9, 0.5))
	_float_text(node.global_position + Vector3(0, 0.6, 0), c["name"], Color(1.0, 0.88, 0.5), 1.2)
	node.queue_free()
	_say(c["line"], 9.0)
	_save()


# ---------------------------------------------------------------- dirt

## Puts all dirt into the dungeon. The same seed always gives the same dirt, so a saved game only needs the ids
## of the cleaned stains.
func _spawn_dirt() -> void:
	for s in stains:
		if is_instance_valid(s["root"]):
			s["root"].queue_free()
	stains.clear()
	gen.seed = dirt_seed
	var h := _hero_for_run(run)
	for letter in D.ROOM_ORDER:
		var info: Dictionary = D.ROOMS[letter]
		var dirt: Dictionary = info["dirt"].duplicate()
		dirt["dust"] = maxi(1, roundi(dirt.get("dust", 0) * float(h["dust"])))
		dirt["slime"] = maxi(1, roundi(dirt.get("slime", 0) * float(h["slime"])))
		dirt["wall"] = roundi(dirt.get("wall", 0) * float(h["slime"]))
		var inner: Array = rooms[letter]["inner"]
		var placed: Array = []
		var kinds: Array = []
		for k in ["dust", "slime", "loot"]:
			for i in dirt.get(k, 0):
				kinds.append(k)
		for kind in kinds:
			var p := Vector3.ZERO
			for tries in 40:
				var c: Vector2i = inner[gen.randi() % inner.size()]
				p = _cell_center(c) + Vector3(gen.randf_range(-0.35, 0.35), 0, gen.randf_range(-0.35, 0.35))
				var ok := not _is_blocked(p, 0.7)
				for q in placed:
					if p.distance_to(q) < (0.9 if kind == "loot" else 1.2):
						ok = false
				if ok:
					break
			placed.append(p)
			if kind == "loot":
				_add_loot(letter, p, Vector3.UP, D.LOOT[gen.randi() % D.LOOT.size()])
			else:
				var looks: Array = h["looks"] if not h["looks"].is_empty() else info["dust_look"]
				_add_stain(kind, letter, p, Vector3.UP, looks[gen.randi() % looks.size()])
		# Slime sticks to the walls (and Rüstella's swords stick in them), so Ysabael has to look up and around.
		var faces: Array = _wall_faces(letter)
		var tall: bool = info["h"] > 4.0
		for i in dirt.get("wall", 0) + dirt.get("wall_loot", 0):
			if faces.is_empty():
				break
			var f: Array = faces.pop_at(gen.randi() % faces.size())
			var c: Vector2i = f[0]
			var d: Vector2i = f[1]
			var side := Vector3(-d.y, 0, d.x)
			var p := _cell_center(c) + Vector3(d.x, 0, d.y) * 0.5 + side * gen.randf_range(-0.2, 0.2)
			p.y = gen.randf_range(0.7, 2.8 if tall else 1.9)
			var normal := Vector3(-d.x, 0, -d.y)
			if i < dirt.get("wall", 0):
				_add_stain("slime", letter, p, normal, "")
			else:
				_add_loot(letter, p, normal, {"id": "schwert_wand", "name": "Schwert in der Wand"})
	for letter in rooms:
		rooms[letter]["total"] = 0
	for s in stains:
		rooms[s["room"]]["total"] += 1
		if done_ids.has(s["id"]):
			s["done"] = true
			s["root"].queue_free()
	_count_sections()


## Wall spots facing into a room: [cell, direction to the wall]. Only straight wall pieces (no corners or doors).
func _wall_faces(letter: String) -> Array:
	var faces: Array = []
	for c: Vector2i in rooms[letter]["cells"]:
		if _ch(c) != letter:
			continue
		for d: Vector2i in DIRS:
			if _ch(c + d) != " ":
				continue
			var side := Vector2i(-d.y, d.x)
			if _ch(c + d + side) == " " and _ch(c + d - side) == " " and D.ROOMS.has(_ch(c + side)) and D.ROOMS.has(_ch(c - side)):
				if not _is_blocked(_cell_center(c) + Vector3(d.x, 0, d.y) * 0.5, 0.6):
					faces.append([c, d])
	return faces


func _stain_color(s: Dictionary) -> Color:
	if s["kind"] == "dust" and D.DUST_LOOKS.has(s.get("look", "")):
		return D.DUST_LOOKS[s["look"]]["a"].lerp(Color.WHITE, 0.3)
	return DIRT[s["kind"]]["color"]


func _new_stain(kind: String, letter: String, center: Vector3, normal: Vector3) -> Dictionary:
	var root := Node3D.new()
	root.basis = _basis_for(normal)
	root.position = center + normal * 0.005
	add_child(root)
	var s := {"id": stains.size(), "kind": kind, "room": letter, "section": cell_section[_to_cell(center + normal * 0.2)], "center": center, "normal": normal, "root": root, "blobs": [], "smears": 0, "smear_cd": 0.0, "done": false, "smeared": false, "look": "", "item": {}}
	stains.append(s)
	return s


func _add_stain(kind: String, letter: String, center: Vector3, normal: Vector3, look: String) -> void:
	var s := _new_stain(kind, letter, center, normal)
	s["look"] = look if kind == "dust" else ""
	var big := gen.randf_range(0.16, 0.21) if kind == "dust" else gen.randf_range(0.19, 0.25)
	_add_blob(s, Vector3.ZERO, big, gen)
	var n := gen.randi_range(4, 6) if kind == "dust" else gen.randi_range(5, 7)
	var a0 := gen.randf() * TAU
	for i in n:
		var a := a0 + i * TAU / n + gen.randf_range(-0.3, 0.3)
		var d := gen.randf_range(0.17, 0.4)
		_add_blob(s, Vector3(cos(a) * d, 0, sin(a) * d), gen.randf_range(0.06, 0.11) if kind == "dust" else gen.randf_range(0.07, 0.13), gen)


func _add_blob(s: Dictionary, local: Vector3, r: float, rr: RandomNumberGenerator) -> void:
	var root: Node3D = s["root"]
	var node := Node3D.new()
	node.position = local
	node.rotation.y = rr.randf() * TAU
	root.add_child(node)
	if s["kind"] == "dust":
		_dust_blob(node, s["look"], r, rr)
	else:
		# Slime: glossy, see-through puddle with a shine and a few bubbles, so it never looks like dry dirt.
		var col := Color(0.42, 0.88, 0.38, 0.8).lerp(Color(0.6, 0.98, 0.5, 0.8), rr.randf())
		_part(node, m_sphere, col, Vector3.ZERO, Vector3(r * 2.0, r * 0.55, r * 2.0), Vector3.ZERO, "slime", false)
		_part(node, m_sphere, Color(0.92, 1.0, 0.88, 0.75), Vector3(-r * 0.3, r * 0.2, -r * 0.25), Vector3(r * 0.45, r * 0.12, r * 0.3), Vector3.ZERO, "glow", false)
		for i in (2 if r > 0.12 else 1):
			var bp := Vector3(rr.randf_range(-0.5, 0.5) * r, r * 0.22, rr.randf_range(-0.5, 0.5) * r)
			_part(node, m_sphere, Color(0.75, 1.0, 0.7, 0.55), bp, Vector3.ONE * r * rr.randf_range(0.22, 0.38), Vector3.ZERO, "slime", false)
	var hp: float = DIRT[s["kind"]]["hp"] * (1.6 if r > 0.15 else 1.0)
	s["blobs"].append({"pos": root.to_global(local), "local": local, "r": r, "hp": hp, "max_hp": hp, "node": node, "hit": 0.0, "grow": 0.0})


## Dry dirt the broom sweeps up. Every look has its own shapes (rubble, glitter flakes, crumbs, noodles, fur),
## all matte and lying flat on a dusty patch, so it can't be mistaken for shiny slime.
func _dust_blob(node: Node3D, look_id: String, r: float, rr: RandomNumberGenerator) -> void:
	var look: Dictionary = D.DUST_LOOKS.get(look_id, D.DUST_LOOKS["staub"])
	var a: Color = look["a"]
	var b: Color = look["b"]
	# thin grey dust film on the floor, then the pieces on top
	_part(node, m_cyl, Color(0.3, 0.27, 0.27, 0.32), Vector3(0, 0.004, 0), Vector3(r * 1.9, 0.01, r * 1.7), Vector3(0, rr.randf() * TAU, 0), "", false)
	var n := 3 + int(r * 22.0)
	if r > 0.14 and look["rock"]:
		# the big piece in the middle is a small rubble heap
		var heap := a.lerp(Color(0.5, 0.48, 0.5), 0.4)
		_part(node, m_cone, heap.darkened(0.1), Vector3(0, r * 0.3, 0), Vector3(r * 1.5, r * 0.6, r * 1.4), Vector3(0, rr.randf() * TAU, 0), "", false)
		for i in 4:
			var ang := i * TAU / 4.0 + rr.randf_range(-0.4, 0.4)
			_part(node, m_box, heap.lerp(b, rr.randf()), Vector3(cos(ang) * r * 0.3, r * 0.35, sin(ang) * r * 0.3), Vector3.ONE * r * rr.randf_range(0.35, 0.55), Vector3(rr.randf(), rr.randf() * TAU, rr.randf()), "", false)
	if look_id == "glitzer":
		n *= 2
	for i in n:
		var ang := rr.randf() * TAU
		var d := rr.randf_range(0.0, 0.75) * r
		var p := Vector3(cos(ang) * d, 0, sin(ang) * d)
		var col := a.lerp(b, rr.randf())
		var rot := Vector3(rr.randf_range(-0.5, 0.5), rr.randf() * TAU, rr.randf_range(-0.5, 0.5))
		match look_id:
			"glitzer":
				var sz := rr.randf_range(0.035, 0.07)
				_part(node, m_box, col, p + Vector3(0, 0.02, 0), Vector3(sz, 0.008, sz), rot * 2.0, "glow" if rr.randf() < 0.5 else "metal", false)
			"kuchen":
				var sz := r * rr.randf_range(0.25, 0.45)
				_part(node, m_box, Color(0.98, 0.88, 0.68).lerp(Color(1.0, 0.95, 0.9), rr.randf()), p + Vector3(0, sz * 0.4, 0), Vector3(sz, sz * 0.8, sz), rot, "", false)
				if rr.randf() < 0.3:
					_part(node, m_sphere, Color(0.95, 0.25, 0.35), p + Vector3(0, sz, 0), Vector3.ONE * sz * 0.6)
			"nudeln":
				_part(node, m_torus, col, p + Vector3(0, 0.012, 0), Vector3.ONE * r * rr.randf_range(0.3, 0.5), Vector3(rr.randf_range(-0.2, 0.2), rr.randf() * TAU, 0), "", false)
			"fell":
				var sz := r * rr.randf_range(0.35, 0.6)
				_part(node, m_sphere, col, p + Vector3(0, sz * 0.25, 0), Vector3(sz * 1.4, sz * 0.5, sz), rot, "", false)
			_:
				# rubble: sharp stone chips and pebbles in the dust
				var sz := r * rr.randf_range(0.4, 0.8)
				var stone := col.lerp(Color(0.5, 0.48, 0.5), 0.45)
				if rr.randf() < 0.65:
					_part(node, m_box, stone, p + Vector3(0, sz * 0.3, 0), Vector3(sz, sz * rr.randf_range(0.5, 0.8), sz * rr.randf_range(0.6, 1.0)), rot, "", false)
				else:
					_part(node, m_sphere, stone.darkened(0.1), p + Vector3(0, sz * 0.2, 0), Vector3(sz, sz * 0.6, sz * 0.85), rot, "", false)


## A single thing the hero left behind. It is one "blob" that the Greifzange picks up.
func _add_loot(letter: String, center: Vector3, normal: Vector3, item: Dictionary) -> void:
	var s := _new_stain("loot", letter, center, normal)
	s["item"] = item
	var node := Node3D.new()
	node.rotation.y = gen.randf() * TAU
	s["root"].add_child(node)
	_loot_model(node, item["id"])
	var hp: float = DIRT["loot"]["hp"]
	var p := center + normal * 0.1
	s["blobs"].append({"pos": p, "local": Vector3.ZERO, "r": 0.25, "hp": hp, "max_hp": hp, "node": node, "hit": 0.0, "grow": 0.0})


func _loot_model(n: Node3D, id: String) -> void:
	var steel := Color(0.78, 0.78, 0.84)
	match id:
		"flasche":
			var b := Node3D.new()
			b.rotation = Vector3(0, 0, PI / 2)
			b.position = Vector3(0, 0.07, 0)
			n.add_child(b)
			_part(b, m_cyl, Color(0.45, 0.6, 1.0, 0.7), Vector3.ZERO, Vector3(0.13, 0.2, 0.13), Vector3.ZERO, "slime", false)
			_part(b, m_cyl, Color(0.45, 0.6, 1.0, 0.7), Vector3(0, 0.14, 0), Vector3(0.05, 0.1, 0.05), Vector3.ZERO, "slime", false)
			_part(b, m_cyl, Color(0.6, 0.42, 0.25), Vector3(0, 0.2, 0), Vector3(0.055, 0.04, 0.055))
		"helm":
			_part(n, m_sphere, steel, Vector3(0, 0.08, 0), Vector3(0.32, 0.28, 0.34), Vector3(0.3, 0, 0.2), "metal")
			_part(n, m_box, Color(0.85, 0.15, 0.2), Vector3(0, 0.25, 0), Vector3(0.05, 0.12, 0.26), Vector3(0.3, 0, 0.2))
			_part(n, m_box, Color(0.2, 0.2, 0.25), Vector3(0, 0.1, 0.16), Vector3(0.2, 0.03, 0.02), Vector3(0.3, 0, 0.2))
		"schild":
			_part(n, m_cyl, Color(0.75, 0.18, 0.22), Vector3(0, 0.04, 0), Vector3(0.48, 0.05, 0.48), Vector3(0.12, 0, 0.08))
			_part(n, m_torus, Color(0.95, 0.78, 0.35), Vector3(0, 0.06, 0), Vector3(0.24, 0.3, 0.24), Vector3(0.12, 0, 0.08), "metal")
			_part(n, m_sphere, Color(0.95, 0.78, 0.35), Vector3(0, 0.09, 0), Vector3(0.1, 0.06, 0.1), Vector3.ZERO, "metal")
		"schwert":
			_part(n, m_box, steel, Vector3(0, 0.03, -0.12), Vector3(0.07, 0.02, 0.36), Vector3.ZERO, "metal")
			_part(n, m_box, steel, Vector3(0.08, 0.02, -0.42), Vector3(0.07, 0.02, 0.16), Vector3(0, 0.5, 0), "metal")
			_part(n, m_box, Color(0.95, 0.78, 0.35), Vector3(0, 0.035, 0.08), Vector3(0.24, 0.04, 0.04), Vector3.ZERO, "metal")
			_part(n, m_cyl, Color(0.4, 0.22, 0.12), Vector3(0, 0.035, 0.18), Vector3(0.04, 0.18, 0.04), Vector3(PI / 2, 0, 0))
		"kuchen":
			_part(n, m_box, Color(1.0, 0.75, 0.85), Vector3(0, 0.07, 0), Vector3(0.32, 0.14, 0.32))
			_part(n, m_box, Color(1.0, 0.82, 0.9), Vector3(0, 0.2, -0.2), Vector3(0.32, 0.02, 0.32), Vector3(-1.1, 0, 0))
			_part(n, m_box, Color(0.95, 0.3, 0.4), Vector3(0, 0.15, 0), Vector3(0.12, 0.01, 0.33))
			_part(n, m_sphere, Color(0.95, 0.25, 0.35), Vector3(0.05, 0.15, 0.05), Vector3(0.06, 0.05, 0.06))
		"selfie":
			_part(n, m_cyl, Color(0.15, 0.15, 0.18), Vector3(0, 0.025, 0), Vector3(0.025, 0.6, 0.025), Vector3(PI / 2, 0, 0))
			_part(n, m_box, Color(0.2, 0.2, 0.25), Vector3(0, 0.03, -0.32), Vector3(0.09, 0.02, 0.16))
			_part(n, m_box, Color(0.55, 0.8, 1.0), Vector3(0, 0.042, -0.32), Vector3(0.075, 0.005, 0.14), Vector3.ZERO, "glow")
		"schwert_wand":
			# Rüstella's sword stuck in the wall: the root's y axis points out of the wall.
			_part(n, m_box, steel, Vector3(0, 0.25, 0), Vector3(0.07, 0.5, 0.02), Vector3.ZERO, "metal")
			_part(n, m_box, Color(0.95, 0.78, 0.35), Vector3(0, 0.5, 0), Vector3(0.26, 0.04, 0.05), Vector3.ZERO, "metal")
			_part(n, m_cyl, Color(0.55, 0.1, 0.15), Vector3(0, 0.62, 0), Vector3(0.045, 0.2, 0.045))
			_part(n, m_sphere, Color(0.95, 0.78, 0.35), Vector3(0, 0.73, 0), Vector3(0.06, 0.06, 0.06), Vector3.ZERO, "metal")
			for i in 3:
				_part(n, m_box, Color(0.18, 0.14, 0.2), Vector3(rng.randf_range(-0.15, 0.15), 0.0, rng.randf_range(-0.15, 0.15)), Vector3(0.02, 0.01, 0.2), Vector3(0, rng.randf() * PI, 0), "", false)


func _basis_for(n: Vector3) -> Basis:
	var y := n.normalized()
	var x := Vector3.RIGHT if absf(y.dot(Vector3.RIGHT)) < 0.9 else Vector3.FORWARD
	var z := x.cross(y).normalized()
	x = y.cross(z).normalized()
	return Basis(x, y, z)


func _update_stain_visuals(delta: float) -> void:
	for s in stains:
		if s["done"] or not s["root"].visible:
			continue
		for b in s["blobs"]:
			if b["hit"] <= 0.0 and b["grow"] >= 1.0 and b["hp"] >= b["max_hp"]:
				continue
			b["hit"] = maxf(0.0, b["hit"] - delta)
			b["grow"] = minf(1.0, b["grow"] + delta * 4.0)
			var k: float = clampf(b["hp"] / b["max_hp"], 0.0, 1.0)
			var node: Node3D = b["node"]
			var wob := 0.0
			if b["hit"] > 0.0:
				wob = sin(t * 60.0 + b["r"] * 50.0) * 0.08
			if s["kind"] == "loot":
				# The tongs wiggle the thing loose and lift it a little.
				node.scale = Vector3(1.0 + wob, 1.0 - wob, 1.0 + wob)
				node.position.y = (1.0 - k) * 0.15
				continue
			var sc: float = (0.3 + 0.7 * k) * (0.3 + 0.7 * b["grow"])
			node.scale = Vector3(sc + wob, sc - wob, sc + wob)


# ---------------------------------------------------------------- monsters and the boss

func _spawn_monster(kind: String, letter: String, announce: bool) -> void:
	var inner: Array = rooms[letter]["inner"]
	var c: Vector2i = inner[rng.randi() % inner.size()]
	var node := Node3D.new()
	node.position = _cell_center(c)
	add_child(node)
	var body := Node3D.new()
	node.add_child(body)
	var eye_y := 0.3
	var eye_z := 0.28
	match kind:
		"slime":
			_part(body, m_sphere, Color(0.45, 0.92, 0.45, 0.85), Vector3(0, 0.25, 0), Vector3(0.62, 0.5, 0.62), Vector3.ZERO, "slime", false)
			_part(body, m_sphere, Color(0.9, 1.0, 0.9, 0.7), Vector3(-0.13, 0.4, 0.12), Vector3(0.14, 0.08, 0.1), Vector3.ZERO, "glow", false)
		"golem":
			var stone := Color(0.55, 0.52, 0.5)
			_part(body, m_box, stone, Vector3(0, 0.45, 0), Vector3(0.6, 0.55, 0.45), Vector3.ZERO)
			_part(body, m_box, stone.lightened(0.1), Vector3(0, 0.88, 0), Vector3(0.4, 0.32, 0.36))
			for sx in [-0.4, 0.4]:
				_part(body, m_box, stone.darkened(0.1), Vector3(sx, 0.45, 0), Vector3(0.18, 0.5, 0.2))
			for sx in [-0.16, 0.16]:
				_part(body, m_box, stone.darkened(0.15), Vector3(sx, 0.1, 0), Vector3(0.2, 0.2, 0.25))
			eye_y = 0.9
			eye_z = 0.19
		"bat":
			_part(body, m_sphere, Color(0.45, 0.3, 0.6), Vector3(0, 0, 0), Vector3(0.3, 0.28, 0.28))
			for sx in [-1.0, 1.0]:
				var wing := Node3D.new()
				wing.position = Vector3(sx * 0.12, 0.02, 0)
				wing.set_meta("side", sx)
				body.add_child(wing)
				_part(wing, m_box, Color(0.35, 0.22, 0.5), Vector3(sx * 0.2, 0, 0), Vector3(0.38, 0.02, 0.22))
			for sx in [-0.08, 0.08]:
				_part(body, m_cone, Color(0.45, 0.3, 0.6), Vector3(sx, 0.16, 0), Vector3(0.07, 0.1, 0.07))
			eye_y = 0.03
			eye_z = 0.13
		"mimic":
			var wood := Color(0.55, 0.34, 0.18)
			_part(body, m_box, wood, Vector3(0, 0.22, 0), Vector3(0.7, 0.42, 0.48))
			_part(body, m_box, wood.lightened(0.08), Vector3(0, 0.5, -0.05), Vector3(0.72, 0.14, 0.5), Vector3(-0.35, 0, 0))
			_part(body, m_box, Color(0.95, 0.78, 0.35), Vector3(0, 0.22, 0.245), Vector3(0.1, 0.12, 0.02), Vector3.ZERO, "metal")
			for i in 5:
				_part(body, m_cone, Color(1, 1, 0.95), Vector3(-0.24 + i * 0.12, 0.42, 0.2), Vector3(0.06, 0.08, 0.06), Vector3(PI, 0, 0))
			_part(body, m_box, Color(0.9, 0.35, 0.45), Vector3(0, 0.44, 0.12), Vector3(0.25, 0.03, 0.2))
			eye_y = 0.58
			eye_z = 0.15
	for sx in [-0.09, 0.09]:
		_part(body, m_sphere, Color(0.08, 0.06, 0.1), Vector3(sx, eye_y, eye_z), Vector3(0.07, 0.09, 0.05), Vector3.ZERO, "", false)
		_part(body, m_sphere, Color(1, 1, 1), Vector3(sx + 0.015, eye_y + 0.025, eye_z + 0.02), Vector3(0.025, 0.025, 0.02), Vector3.ZERO, "glow", false)
	var m := {"node": node, "body": body, "kind": kind, "room": letter, "target": Vector3(node.position), "wait": rng.randf_range(0.5, 3.0), "phase": rng.randf() * TAU}
	monsters.append(m)
	if announce:
		body.scale = Vector3.ONE * 0.05
		create_tween().tween_property(body, "scale", Vector3.ONE, 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_poof(node.position + Vector3(0, 0.4, 0), Color(0.85, 0.7, 1.0), 14)


func _update_monsters(delta: float) -> void:
	for m in monsters:
		var node: Node3D = m["node"]
		if not node.visible:
			continue
		var body: Node3D = m["body"]
		m["phase"] += delta
		var ph: float = m["phase"]
		var to: Vector3 = m["target"] - node.position
		to.y = 0
		var moving := false
		if to.length() > 0.1:
			moving = true
			var speed := 1.1 if m["kind"] == "bat" else 0.6
			node.position += to.normalized() * minf(speed * delta, to.length())
			node.rotation.y = lerp_angle(node.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 5.0))
		else:
			m["wait"] -= delta
			if m["wait"] <= 0.0:
				m["wait"] = rng.randf_range(1.5, 5.0)
				var inner: Array = rooms[m["room"]]["inner"]
				m["target"] = _cell_center(inner[rng.randi() % inner.size()]) + Vector3(rng.randf_range(-0.3, 0.3), 0, rng.randf_range(-0.3, 0.3))
			# idle: look around a little
			node.rotation.y += sin(ph * 0.7) * delta * 0.3
		match m["kind"]:
			"slime":
				var hop := absf(sin(ph * (6.0 if moving else 2.5)))
				body.position.y = hop * (0.18 if moving else 0.05)
				body.scale = Vector3(1.0 + (1.0 - hop) * 0.12, 1.0 - (1.0 - hop) * 0.12, 1.0 + (1.0 - hop) * 0.12) * body.scale.x if body.scale.x < 0.99 else Vector3(1.0 + (1.0 - hop) * 0.12, 1.0 - (1.0 - hop) * 0.12, 1.0 + (1.0 - hop) * 0.12)
			"golem":
				body.rotation.z = sin(ph * 4.0) * (0.08 if moving else 0.02)
			"bat":
				body.position.y = 2.0 + sin(ph * 2.0) * 0.15
				for w in body.get_children():
					if w.has_meta("side"):
						w.rotation.z = sin(ph * 18.0) * 0.6 * w.get_meta("side")
			"mimic":
				body.position.y = maxf(0.0, sin(ph * 1.3)) * 0.12 if moving else 0.0


## King Wabbel, the boss slime: flattened by Rüstella, back on his feet once the boss room is clean.
func _build_boss() -> void:
	boss = Node3D.new()
	boss.position = _room_center("X") + Vector3(0, 0, 0.5)
	add_child(boss)
	boss_body = Node3D.new()
	boss.add_child(boss_body)
	_part(boss_body, m_sphere, Color(0.4, 0.85, 0.5, 0.88), Vector3(0, 1.0, 0), Vector3(3.0, 2.1, 3.0), Vector3.ZERO, "slime", false)
	_part(boss_body, m_sphere, Color(0.92, 1.0, 0.92, 0.7), Vector3(-0.6, 1.6, 0.7), Vector3(0.6, 0.3, 0.4), Vector3.ZERO, "glow", false)
	for sx in [-0.45, 0.45]:
		_part(boss_body, m_sphere, Color(0.08, 0.06, 0.1), Vector3(sx, 1.35, 1.38), Vector3(0.28, 0.38, 0.12), Vector3.ZERO, "", false)
		_part(boss_body, m_sphere, Color(1, 1, 1), Vector3(sx + 0.06, 1.45, 1.44), Vector3(0.1, 0.1, 0.05), Vector3.ZERO, "glow", false)
	_part(boss_body, m_box, Color(0.95, 0.4, 0.5), Vector3(0, 0.95, 1.43), Vector3(0.5, 0.06, 0.05))
	# crown and a plaster on the head
	var crown := Color(1.0, 0.8, 0.3)
	_part(boss_body, m_cyl, crown, Vector3(0, 2.15, 0), Vector3(0.9, 0.3, 0.9), Vector3.ZERO, "metal")
	for i in 5:
		var a := i * TAU / 5.0
		_part(boss_body, m_cone, crown, Vector3(cos(a) * 0.38, 2.42, sin(a) * 0.38), Vector3(0.16, 0.3, 0.16), Vector3.ZERO, "metal")
	_part(boss_body, m_box, Color(1.0, 0.92, 0.8), Vector3(0.55, 1.85, 0.6), Vector3(0.5, 0.04, 0.14), Vector3(0.5, 0.6, 0.3))
	_part(boss_body, m_box, Color(1.0, 0.92, 0.8), Vector3(0.55, 1.85, 0.6), Vector3(0.14, 0.04, 0.5), Vector3(0.5, 0.6, 0.3))
	# dizzy stars while he is knocked out
	boss_stars = Node3D.new()
	boss_stars.position = Vector3(0, 1.4, 0)
	boss.add_child(boss_stars)
	for i in 4:
		var a := i * TAU / 4.0
		_part(boss_stars, m_sphere, Color(1.0, 0.95, 0.4), Vector3(cos(a) * 1.0, 0, sin(a) * 1.0), Vector3(0.14, 0.14, 0.14), Vector3.ZERO, "glow", false)
	boss_label = Label3D.new()
	boss_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	boss_label.position = Vector3(0, 3.4, 0)
	boss_label.font_size = 40
	boss_label.outline_size = 12
	boss_label.pixel_size = 0.006
	boss_label.modulate = Color(0.8, 1.0, 0.8)
	boss_label.outline_modulate = Color(0.1, 0.05, 0.15)
	boss_label.text = "König Wabbel\n*ächz*"
	boss.add_child(boss_label)
	_collider(boss.position + Vector3(0, 1.0, 0), Vector3(2.6, 2.0, 2.6))
	blocked.append(Vector3(boss.position.x, boss.position.z, 2.2))
	boss_body.scale = Vector3(1.15, 0.38, 1.15)


func _boss_stand_up(announce: bool) -> void:
	boss_up = true
	boss_stars.visible = false
	boss_label.text = "König Wabbel"
	if announce:
		var tw := create_tween()
		tw.tween_property(boss_body, "scale", Vector3(0.9, 1.2, 0.9), 0.5).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(boss_body, "scale", Vector3.ONE, 0.3)
		_poof(boss.position + Vector3(0, 1.5, 0), Color(0.6, 1.0, 0.6), 30)
		boss_label.text = "König Wabbel:\nDanke! Jetzt fühl ich mich\nwieder richtig bossig!"
		boss_talk = 7.0
	else:
		boss_body.scale = Vector3.ONE


func _boss_knock_out() -> void:
	boss_up = false
	boss_stars.visible = true
	boss_label.text = "König Wabbel\n*ächz*"
	boss_body.scale = Vector3(1.15, 0.38, 1.15)


func _update_boss(delta: float) -> void:
	if boss_up:
		var k := sin(t * 1.6)
		if boss_body.scale.y > 0.95:
			boss_body.scale = Vector3(1.0 - k * 0.03, 1.0 + k * 0.04, 1.0 - k * 0.03)
		if boss_talk > 0.0:
			boss_talk -= delta
			if boss_talk <= 0.0:
				boss_label.text = "König Wabbel"
	else:
		boss_stars.rotation.y += delta * 2.0
		boss_stars.position.y = 1.1 + sin(t * 3.0) * 0.05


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
	elif tool == "tongs":
		hand.rotation = Vector3(-0.25 + 0.15 * working, 0.1, 0.0)
		for a: Node3D in tong_arms:
			a.rotation.y = a.get_meta("side") * 0.14 * (1.0 - working)
	else:
		hand.rotation = Vector3(0.2, 0.1, 0.0)


func _update_aim_ring() -> void:
	aim_ring.visible = aim_hit and tool != "" and stains_left() > 0
	if not aim_ring.visible:
		return
	var radius := tool_radius()
	aim_ring.global_position = aim_pos + aim_normal * 0.02
	aim_ring.basis = _basis_for(aim_normal).scaled(Vector3.ONE * radius)
	# White: nothing here. Green: this tool cleans it. Orange: wrong tool or the bag can't take it.
	var state := "idle"
	var cleans: String = TOOLS[tool]["cleans"]
	for s in stains:
		if s["done"]:
			continue
		for b in s["blobs"]:
			if b["pos"].distance_to(aim_pos) <= radius + b["r"] * 0.8:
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
	seal_light.light_energy = 0.2 + 1.8 * k + sin(t * 2.0) * 0.1 * k
	for n in seal_gems:
		var a := section_ratio(n)
		var gm: StandardMaterial3D = seal_gems[n].material_override
		gm.albedo_color = Color(0.35, 0.3, 0.45).lerp(Color(1.0, 0.85, 0.4), a) if a < 1.0 else Color(1.0, 0.97, 0.75)


func _update_torches() -> void:
	var pp := player.position
	for tr in torches:
		var near: bool = pp.distance_to(tr["pos"]) < LIGHT_DIST
		tr["light"].visible = near
		if not near:
			continue
		var flick := 0.85 + 0.15 * sin(t * 9.0 + tr["seed"]) * sin(t * 5.3 + tr["seed"] * 0.3)
		tr["light"].light_energy = tr["energy"] * flick
		tr["flame"].scale = Vector3(1, 1.2, 1) * flick


func _update_gate_labels() -> void:
	for n in gates:
		var g: Dictionary = gates[n]
		if g["open"]:
			continue
		var txt := "%s\n%s" % [D.SECTIONS[g["section"]]["name"], "\n".join(_seal_parts(_seal_for(g["section"])))]
		if g["label"].text != txt:
			g["label"].text = txt
		g["label"].visible = player.position.distance_to(g["label"].position) < 9.0
		var mesh: MeshInstance3D = g["mesh"]
		mesh.material_override.albedo_color.a = 0.42 + sin(t * 2.0 + n) * 0.08


# ---------------------------------------------------------------- UI

func _update_ui(delta: float) -> void:
	crosshair.visible = mouse_captured() or DisplayServer.get_name() == "headless"
	free_hint.visible = not mouse_captured() and not _menu_open() and not intro_open and not bigmap_open
	bubble.self_modulate.a = 0.0 if bigmap_open else 1.0
	bubble_label.visible = not bigmap_open
	mana_label.text = "%d Mana" % mana
	if current_room != "":
		var info: Dictionary = D.ROOMS[current_room]
		if info.has("dirt"):
			var left := room_left(current_room)
			var waiting := 0
			for st in stains:
				if st["room"] == current_room and st.get("pending", false):
					waiting += 1
			if waiting == left and left > 0:
				room_label.text = info["name"] + "  ·  noch sauber (der Held kommt erst)"
			else:
				room_label.text = info["name"] + "  ·  " + ("blitzblank!" if left == 0 else "noch %d Flecken" % (left - waiting))
		else:
			room_label.text = info["name"] + "  ·  Geheimraum!"
	var seal := _next_seal()
	if seal.is_empty():
		seal_label.text = "Alle Siegel offen  ·  Dungeon: %d %% sauber" % int(100.0 * (1.0 - float(stains_left()) / maxf(1.0, stains.size())))
	else:
		seal_label.text = "Nächstes Siegel  ·  " + "  ·  ".join(_seal_parts(seal))
	if bag_count == 0:
		bag_label.text = "Beutel: leer  (0 / %d)" % bag_cap()
	else:
		bag_label.text = "Beutel: %s  (%d / %d)" % [DIRT[bag_kind]["name"], bag_count, bag_cap()]
	bag_bar.max_value = bag_cap()
	bag_bar.value = bag_count
	bag_fill.bg_color = DIRT[bag_kind]["color"] if bag_kind != "" else Color(0.6, 0.6, 0.6)
	bag_shine_label.text = "Perfekt-Bonus: +%d Mana (nicht verschmiert)" % (bag_shine * SHINE_BONUS) if bag_shine > 0 else ""
	for id in tool_slots:
		var slot: PanelContainer = tool_slots[id]
		slot.visible = id != "tongs" or tools_owned.has("tongs")
		slot.modulate = Color(1, 1, 1, 1.0 if tools_owned.has(id) else 0.35)
		var sb: StyleBoxFlat = slot.get_theme_stylebox("panel")
		sb.border_color = Color(1.0, 0.85, 0.4) if tool == id else Color(0, 0, 0, 0)
	hands_label.visible = tools_owned.is_empty()
	prompt_label.visible = aim_use != "" and not _menu_open()
	hero_banner.visible = not hero.is_empty() and not bigmap_open
	if hero_banner.visible:
		var where: String = D.ROOMS[hero["room"]]["name"] if hero["room"] != "" else "Basislager"
		hero_banner.text = "Held im Dungeon: %s, %s  ·  gerade: %s" % [hero["data"]["name"], hero["data"]["title"], where]
	if prompt_label.visible:
		prompt_label.text = _prompt_text(aim_use)
	hint_time -= delta
	hint_label.modulate.a = clampf(hint_time / 0.4, 0.0, 1.0)
	if bubble_time > 0.0:
		bubble_time -= delta
		if bubble_time <= 0.0:
			create_tween().tween_property(bubble, "modulate:a", 0.0, 0.5)


func _prompt_text(id: String) -> String:
	if id == "shelf":
		return "E  ·  Putzregal öffnen"
	if id == "lumina":
		return "E  ·  Mit Göttin Lumina reden"
	if DROPS.has(id):
		var acc: Array = DROPS[id]["accepts"]
		if acc.has(bag_kind):
			return "E  ·  %s %s schütten" % [DIRT[bag_kind]["name"], DROPS[id]["into"]]
		return "%s  ·  nur für %s" % [DROPS[id]["name"], " und ".join(acc.map(func(k): return DIRT[k]["name"]))]
	if id.begins_with("gate:"):
		return "Versiegelte Tür  ·  E für Infos"
	if id.begins_with("secret:"):
		return "E  ·  Die Wand klingt hohl..."
	if id.begins_with("collect:"):
		return "E  ·  %s aufheben" % D.COLLECTIBLES[id.substr(8)]["name"]
	if id == "pickup:tongs":
		return "E  ·  Greifzange nehmen"
	return ""


func _hint(text: String) -> void:
	if hint_label.text == text and hint_time > 0.8:
		return
	hint_label.text = text
	hint_time = 2.4


## Lumina says something. duration 0 = stays until the next line.
func _say(text: String, duration: float) -> void:
	var near := lumina.visible and lumina.position.distance_to(player.position) < 11.0
	bubble_label.text = ("Göttin Lumina:\n" if near else "Lumina (Gedankenstimme):\n") + text
	bubble.modulate.a = 1.0
	bubble.visible = true
	bubble_time = duration if duration > 0.0 else 0.0
	bubble.reset_size()


func _close_intro() -> void:
	intro_open = false
	bubble.visible = false
	if first_run_pending:
		first_run_pending = false
		get_tree().create_timer(1.0).timeout.connect(_start_hero_run)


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
	# vignette under the HUD
	var vl := CanvasLayer.new()
	vl.layer = 0
	add_child(vl)
	var vig := ColorRect.new()
	vig.size = Vector2(1280, 720)
	vig.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var vm := ShaderMaterial.new()
	vm.shader = VignetteShader
	vig.material = vm
	vl.add_child(vig)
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
	room_label.position = Vector2(20, 12)
	ui.add_child(room_label)
	seal_label = Label.new()
	_outlined(seal_label, 14, Color(1.0, 0.9, 0.6))
	seal_label.position = Vector2(20, 40)
	ui.add_child(seal_label)
	mana_label = Label.new()
	_outlined(mana_label, 26, Color(0.72, 0.9, 1.0))
	mana_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mana_label.position = Vector2(960, 8)
	mana_label.size = Vector2(300, 36)
	ui.add_child(mana_label)

	# Map: small in the top right corner, big with M
	map_img = Image.create(map_w, map_h, false, Image.FORMAT_RGBA8)
	map_tex = ImageTexture.create_from_image(map_img)
	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	minimap.size = Vector2(1280, 720)
	minimap.draw.connect(_draw_map)
	ui.add_child(minimap)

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
	slots.position = Vector2(390, 640)
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(slots)
	for i in TOOL_ORDER.size():
		var id: String = TOOL_ORDER[i]
		var p := PanelContainer.new()
		var sb := _panel_style(Color(0.18, 0.15, 0.24, 0.85), 10)
		sb.set_border_width_all(3)
		sb.border_color = Color(0, 0, 0, 0)
		p.add_theme_stylebox_override("panel", sb)
		p.custom_minimum_size = Vector2(160, 50)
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
	bubble.position = Vector2(300, 66)
	bubble.custom_minimum_size = Vector2(620, 0)
	bubble.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bubble)
	bubble_label = Label.new()
	bubble_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bubble_label.custom_minimum_size = Vector2(584, 0)
	bubble_label.add_theme_color_override("font_color", Color(0.25, 0.18, 0.32))
	bubble_label.add_theme_font_size_override("font_size", 16)
	bubble.add_child(bubble_label)

	shelf_panel = PanelContainer.new()
	shelf_panel.add_theme_stylebox_override("panel", _panel_style(Color(0.18, 0.15, 0.24, 0.97), 16))
	shelf_panel.position = Vector2(410, 40)
	shelf_panel.visible = false
	ui.add_child(shelf_panel)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 630)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	shelf_panel.add_child(scroll)
	shelf_box = VBoxContainer.new()
	shelf_box.add_theme_constant_override("separation", 7)
	scroll.add_child(shelf_box)


## Paints the map image: only rooms Ysabael has seen, colored from dusty grey to gold as they get clean.
func _redraw_map() -> void:
	if map_img == null:
		return
	map_img.fill(Color(0, 0, 0, 0))
	for c: Vector2i in cell_room:
		var r: String = cell_room[c]
		var room: Dictionary = rooms[r]
		if not room["visited"]:
			continue
		var ch := _ch(c)
		if ch == "S" and not secrets[r]["open"]:
			continue
		var col := Color(0.5, 0.46, 0.58)
		if D.ROOMS[r].get("secret", false):
			col = Color(0.95, 0.75, 0.95)
		elif room["clean"]:
			col = Color(0.98, 0.86, 0.5)
		else:
			col = col.lerp(Color(0.85, 0.78, 0.6), 1.0 - float(room_left(r)) / maxf(1.0, float(room["total"])))
		if ch == "o":
			col = col.darkened(0.5)
		map_img.set_pixelv(c, col)
	# sealed doors show up as soon as one side of them is known
	for c: Vector2i in gate_at:
		for d: Vector2i in DIRS:
			var n := c + d
			if cell_room.has(n) and not gate_at.has(n) and rooms[cell_room[n]]["visited"]:
				map_img.set_pixelv(c, Color(0.98, 0.86, 0.5) if gates[gate_at[c]]["open"] else Color(0.75, 0.45, 1.0))
	map_tex.update(map_img)


func _draw_map() -> void:
	var sc := minf(9.0, 600.0 / maxf(map_w, map_h)) if bigmap_open else 2.6
	var size := Vector2(map_w, map_h) * sc
	var origin := (Vector2(640, 380) - size / 2.0) if bigmap_open else Vector2(1262 - size.x, 50)
	minimap.draw_rect(Rect2(origin - Vector2(6, 6), size + Vector2(12, 12)), Color(0.1, 0.08, 0.14, 0.93 if bigmap_open else 0.6))
	minimap.draw_texture_rect(map_tex, Rect2(origin, size), false)
	var to_map := func(p: Vector3) -> Vector2: return origin + (Vector2(p.x, p.z) + D.ORIGIN) * sc
	if upgrades["finder"]:
		for s in stains:
			if not s["done"] and not s.get("pending", false) and rooms[s["room"]]["visited"]:
				minimap.draw_circle(to_map.call(s["center"]), maxf(1.2, sc * 0.22), _stain_color(s).darkened(0.2))
	if bigmap_open:
		var font := ThemeDB.fallback_font
		for r in rooms:
			if rooms[r]["visited"] and not r in D.CORRIDORS:
				var p: Vector2 = to_map.call(rooms[r]["center"]) + (Vector2(0, -30) if D.ROOMS[r].get("secret", false) else Vector2.ZERO)
				minimap.draw_string_outline(font, p + Vector2(-80, 5), D.ROOMS[r]["name"], HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 5, Color(0.12, 0.08, 0.16))
				minimap.draw_string(font, p + Vector2(-80, 5), D.ROOMS[r]["name"], HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color(1, 0.97, 1))
		minimap.draw_string(font, origin + Vector2(0, size.y + 24), "Karte  ·  M oder Esc schließt sie", HORIZONTAL_ALIGNMENT_CENTER, size.x, 15, Color(0.85, 0.8, 0.95))
	if lumina.visible:
		var lp: Vector2 = to_map.call(lumina.position)
		minimap.draw_circle(lp, maxf(2.5, sc * 0.45), Color(0.15, 0.1, 0.2))
		minimap.draw_circle(lp, maxf(1.8, sc * 0.35), Color(1.0, 0.92, 0.55))
	if not helper.is_empty():
		var sp: Vector2 = to_map.call(helper["node"].position)
		minimap.draw_circle(sp, maxf(2.2, sc * 0.4), Color(0.1, 0.2, 0.12))
		minimap.draw_circle(sp, maxf(1.6, sc * 0.3), Color(0.5, 1.0, 0.6))
	if not hero.is_empty():
		var hp: Vector2 = to_map.call(hero["node"].position)
		var pulse := 1.0 + 0.25 * sin(t * 8.0)
		minimap.draw_circle(hp, maxf(3.0, sc * 0.55) * pulse, Color(0.15, 0.05, 0.08))
		minimap.draw_circle(hp, maxf(2.2, sc * 0.42) * pulse, Color(1.0, 0.3, 0.3))
		if bigmap_open:
			minimap.draw_string_outline(ThemeDB.fallback_font, hp + Vector2(-80, -14), hero["data"]["name"], HORIZONTAL_ALIGNMENT_CENTER, 160, 14, 5, Color(0.12, 0.08, 0.16))
			minimap.draw_string(ThemeDB.fallback_font, hp + Vector2(-80, -14), hero["data"]["name"], HORIZONTAL_ALIGNMENT_CENTER, 160, 14, Color(1.0, 0.6, 0.6))
	var pp: Vector2 = to_map.call(player.position)
	var f := Vector2(-sin(yaw), -cos(yaw))
	var sd := Vector2(-f.y, f.x)
	var k := maxf(3.5, sc * 0.6)
	minimap.draw_colored_polygon(PackedVector2Array([pp + f * k * 1.5, pp - f * k + sd * k, pp - f * k - sd * k]), Color(0.75, 0.5, 1.0))
	minimap.draw_polyline(PackedVector2Array([pp + f * k * 1.5, pp - f * k + sd * k, pp - f * k - sd * k, pp + f * k * 1.5]), Color(1, 1, 1), 1.0)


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
	if n > 0:
		# keep the particle cloud's bounding box around the player so it is never culled away
		particle_mm.custom_aabb = AABB(player.position - Vector3(25, 5, 25), Vector3(50, 15, 50))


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
		if life > 1.4:
			l.visible = false
			continue
		l.position.y += delta * 0.6
		var a := 1.0 - pow(life / 1.4, 2.0)
		l.modulate.a = a
		l.outline_modulate.a = a
		l.pixel_size = 0.0028 * l.get_meta("scale") * (1.0 + 0.3 * minf(1.0, life * 8.0))


# ---------------------------------------------------------------- saving

func _save() -> void:
	save_timer = 0.0
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if not f:
		return
	var sections_open: Array = []
	for n in D.SECTIONS:
		if section_open(n):
			sections_open.append(n)
	var secrets_open: Array = []
	for s in secrets:
		if secrets[s]["open"]:
			secrets_open.append(s)
	var visited: Array = []
	for r in rooms:
		if rooms[r]["visited"]:
			visited.append(r)
	f.store_string(JSON.stringify({
		"version": 4, "mana": mana, "upgrades": upgrades, "seed": dirt_seed, "run": run,
		"done": done_ids.keys(), "tools": tools_owned, "bag": [bag_kind, bag_count, bag_shine],
		"sections": sections_open, "secrets": secrets_open, "album": album, "visited": visited,
		"pos": [player.position.x, player.position.z], "yaw": yaw,
		"helper": [helper_found, helper_bag_kind, helper_bag_count],
	}))


var _loaded := {}
var dungeon_rebuilt := false  # an old save from before the bigger dungeon


func _load() -> void:
	dirt_seed = rng.randi()
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if not f:
		return
	var data = JSON.parse_string(f.get_as_text())
	if typeof(data) != TYPE_DICTIONARY or not int(data.get("version", 0)) in [2, 3, 4]:
		return
	has_save = true
	mana = int(data.get("mana", 0))
	var up: Dictionary = data.get("upgrades", {})
	for k in up:
		if upgrades.has(k):
			upgrades[k] = bool(up[k])
	for id in data.get("tools", []):
		if TOOLS.has(id) and not tools_owned.has(id):
			tools_owned.append(id)
	album = data.get("album", [])
	run = int(data.get("run", 1))
	if int(data["version"]) == 2:
		# Saved before the dungeon got bigger: the old dirt doesn't fit the new map. Keep mana, upgrades, tools
		# and the album, the rest starts fresh.
		dungeon_rebuilt = true
		return
	_loaded = data
	var hp: Array = data.get("helper", [false, "", 0])
	if hp.size() == 3:
		helper_found = bool(hp[0])
		helper_bag_kind = hp[1] if DIRT.has(hp[1]) else ""
		helper_bag_count = int(hp[2]) if helper_bag_kind != "" else 0
	dirt_seed = int(data.get("seed", dirt_seed))
	for id in data.get("done", []):
		done_ids[int(id)] = true
	var bag: Array = data.get("bag", ["", 0, 0])
	if bag.size() == 3 and (bag[0] == "" or DIRT.has(bag[0])):
		bag_kind = bag[0]
		bag_count = int(bag[1])
		bag_shine = int(bag[2])
	var pos: Array = data.get("pos", [])
	if pos.size() == 2:
		start_pos = Vector3(float(pos[0]), 0, float(pos[1]))
		start_yaw = float(data.get("yaw", start_yaw))


## The sections that were open in the save file. Version 3 had only two doors, so everything that could be reached
## back then stays open.
func _loaded_sections() -> Array:
	if int(_loaded.get("version", 0)) != 3:
		return _loaded.get("sections", []).map(func(n): return int(n))
	var open := [1, 2, 3, 4]
	var old: Array = _loaded.get("gates", []).map(func(n): return int(n))
	if old.has(1):
		open.append_array([5, 6, 7])
	if old.has(2):
		open.append_array([8, 9, 10, 11])
	return open


## After the level and the dirt are built: opens saved doors and secrets, hides taken tools and finds,
## and brings back the monsters of clean rooms.
func _apply_progress() -> void:
	if upgrades["portal"]:
		_build_portal()
	if upgrades["portal2"]:
		_build_portal2()
	for n in gates:
		if _loaded_sections().has(gates[n]["section"]):
			_open_gate(n, false)
	for s in _loaded.get("secrets", []):
		if secrets.has(s):
			_open_secret(s, false)
	for r in _loaded.get("visited", []):
		if rooms.has(r):
			rooms[r]["visited"] = true
	for id in tools_owned:
		if shelf_tools.has(id):
			shelf_tools[id].visible = false
	if tools_owned.has("tongs"):
		tongs_pickup.visible = false
		for c in tongs_pickup.get_children():
			if c is StaticBody3D:
				c.queue_free()
	for letter in D.COLLECTIBLES:
		if album.has(D.COLLECTIBLES[letter]["id"]) and collect_nodes.has(letter):
			collect_nodes[letter].queue_free()
			collect_nodes.erase(letter)
	for letter in D.ROOM_ORDER:
		_check_room(letter, false)
	_check_gates(false)
	all_clean = stains_left() == 0
	if not tools_owned.is_empty():
		_equip(tools_owned[0])
	# Walking into a wall on load would be silly: only use the saved spot if it is on a floor.
	if cell_room.has(_to_cell(start_pos)):
		player.position = start_pos
		yaw = start_yaw
	if helper_found:
		_unlock_helper(false)
	_loaded = {}


## The next hero storms through: the dirt appears where they run, the monsters get "defeated" on the way.
func _next_hero() -> void:
	if not hero.is_empty():
		return
	run += 1
	dirt_seed = rng.randi()
	done_ids.clear()
	for r in rooms:
		rooms[r]["clean"] = false
	_spawn_dirt()
	all_clean = false
	_redraw_map()
	_save()
	_start_hero_run()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_PAUSED:
		if player:
			_save()


# ---------------------------------------------------------------- map helpers

func _ch(c: Vector2i) -> String:
	if c.y < 0 or c.y >= D.MAP.size():
		return " "
	var row: String = D.MAP[c.y]
	if c.x < 0 or c.x >= row.length():
		return " "
	return row[c.x]


func _cell_center(c: Vector2i) -> Vector3:
	return Vector3(c.x - D.ORIGIN.x + 0.5, 0, c.y - D.ORIGIN.y + 0.5)


func _to_cell(p: Vector3) -> Vector2i:
	return Vector2i(floori(p.x + D.ORIGIN.x), floori(p.z + D.ORIGIN.y))


func _room_center(letter: String) -> Vector3:
	return rooms[letter]["center"]


## The floor of a room in world meters (x, z), only its own cells (no doors or pillars sticking out).
func _room_rect(letter: String) -> Rect2:
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for c: Vector2i in rooms[letter]["cells"]:
		if _ch(c) != letter and _ch(c) != "o":
			continue
		var p := _cell_center(c)
		lo = Vector2(minf(lo.x, p.x - 0.5), minf(lo.y, p.z - 0.5))
		hi = Vector2(maxf(hi.x, p.x + 0.5), maxf(hi.y, p.z + 0.5))
	return Rect2(lo, hi - lo)


func _is_blocked(p: Vector3, extra: float) -> bool:
	for b: Vector3 in blocked:
		if Vector2(p.x, p.z).distance_to(Vector2(b.x, b.y)) < b.z + extra:
			return true
	return false


## Reads the text map: which room every cell belongs to, how high its ceiling is, doors and secret walls.
func _index_map() -> void:
	map_h = D.MAP.size()
	for row: String in D.MAP:
		map_w = maxi(map_w, row.length())
	for letter in D.ROOMS:
		rooms[letter] = {"cells": [], "inner": [], "center": Vector3.ZERO, "visited": letter == "B", "clean": false, "area": D.ROOMS[letter]["area"], "total": 0}
	for z in map_h:
		for x in map_w:
			var c := Vector2i(x, z)
			var ch := _ch(c)
			if ch == " ":
				continue
			var r := ch
			if not D.ROOMS.has(ch):
				# pillars and doors belong to the neighboring room with the lowest area, secret walls to their secret room
				r = ""
				for d: Vector2i in DIRS:
					var n := _ch(c + d)
					if not D.ROOMS.has(n):
						continue
					var secret: bool = D.ROOMS[n].get("secret", false)
					if ch == "S" and secret:
						r = n
						break
					if ch != "S" and not secret and (r == "" or D.ROOMS[n]["area"] < D.ROOMS[r]["area"]):
						r = n
				if ch == "S":
					if not secret_cells.has(r):
						secret_cells[r] = []
					secret_cells[r].append(c)
				elif D.SEAL_CHARS.has(ch):
					# neighboring cells with the same character are one door
					var id := gate_cells.size() + 1
					for d: Vector2i in DIRS:
						if gate_at.has(c + d) and _ch(c + d) == ch:
							id = gate_at[c + d]
					if not gate_cells.has(id):
						gate_cells[id] = []
					gate_cells[id].append(c)
					gate_at[c] = id
			cell_room[c] = r
			cell_h[c] = D.ROOMS[r]["h"]
			rooms[r]["cells"].append(c)
	for letter in rooms:
		var room: Dictionary = rooms[letter]
		var sum := Vector3.ZERO
		for c: Vector2i in room["cells"]:
			sum += _cell_center(c)
			if _ch(c) != letter:
				continue
			var ok := true
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					if not D.ROOMS.has(_ch(c + Vector2i(dx, dz))):
						ok = false
			if ok:
				room["inner"].append(c)
		room["center"] = sum / maxf(1.0, room["cells"].size())
		if D.ROOMS[letter].has("dirt"):
			var d: Dictionary = D.ROOMS[letter]["dirt"]
			for k in d:
				room["total"] += d[k]
	_index_sections()


## Floods the map from the rooms of every section, up to the sealed doors and secret walls.
func _index_sections() -> void:
	for n in D.SECTIONS:
		var queue: Array = []
		for letter in D.SECTIONS[n]["rooms"]:
			queue.append_array(rooms[letter]["inner"])
		while not queue.is_empty():
			var c: Vector2i = queue.pop_back()
			if cell_section.has(c) or not cell_room.has(c) or gate_at.has(c) or _ch(c) == "S":
				continue
			cell_section[c] = n
			for d: Vector2i in DIRS:
				queue.append(c + d)


# ---------------------------------------------------------------- building blocks

func _make_meshes() -> void:
	m_sphere = SphereMesh.new()
	m_sphere.radius = 0.5
	m_sphere.height = 1.0
	m_sphere.radial_segments = 24
	m_sphere.rings = 12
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
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Invisible box the crosshair ray and the player bump into. use = id for the E key ("" = just a wall).
func _collider(center: Vector3, size: Vector3, use := "", layer := 1, parent: Node = null) -> StaticBody3D:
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
	(parent if parent else self).add_child(body)
	return body


## Soft additive glow quad that turns towards the camera. mode 0 = round glow, 1 = flame, 2 = magic circle.
func _sprite(parent: Node3D, c: Color, core: Color, mode: int, pos: Vector3, size: Vector2, strength := 1.0, seed := 0.0) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = GlowShader
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("core", core)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("seed", seed)
	var mi := MeshInstance3D.new()
	mi.mesh = m_quad
	mi.material_override = m
	mi.position = pos
	mi.scale = Vector3(size.x, size.y, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _stone(a: Color, b: Color, tile: Vector2, offset_rows: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = StoneShader
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("tile_size", tile)
	m.set_shader_parameter("offset_rows", offset_rows)
	return m


func _box_mesh(mat: Material, center: Vector3, size: Vector3, parent: Node = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(mi)
	return mi


## Merges a set of cells into as few rectangles as possible.
func _greedy(cells: Dictionary) -> Array:
	var keys := cells.keys()
	keys.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
	var used := {}
	var rects: Array = []
	for c: Vector2i in keys:
		if used.has(c):
			continue
		var w := 1
		while cells.has(c + Vector2i(w, 0)) and not used.has(c + Vector2i(w, 0)):
			w += 1
		var h := 1
		var grow := true
		while grow:
			for i in w:
				var q := c + Vector2i(i, h)
				if not cells.has(q) or used.has(q):
					grow = false
					break
			if grow:
				h += 1
		for j in h:
			for i in w:
				used[c + Vector2i(i, j)] = true
		rects.append(Rect2i(c, Vector2i(w, h)))
	return rects


func _rect_center(r: Rect2i, y: float) -> Vector3:
	return Vector3(r.position.x + r.size.x / 2.0 - D.ORIGIN.x, y, r.position.y + r.size.y / 2.0 - D.ORIGIN.y)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.141, 0.118, 0.188)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.55, 0.75)
	env.ambient_light_energy = 0.58
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.15
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_strength = 1.1
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 0.9
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT
	env.fog_enabled = true
	env.fog_light_color = Color(0.17, 0.13, 0.24)
	env.fog_density = 0.028
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.06
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.85, 0.8, 1.0)
	sun.light_energy = 0.4
	sun.rotation = Vector3(deg_to_rad(-60), deg_to_rad(25), 0)
	sun.shadow_enabled = false
	add_child(sun)


## Floors, walls, ceilings and pillars from the text map. Built in 6 x 6 m blocks so the GL renderer only
## has to light each block with the torches near it.
func _build_level() -> void:
	var floor_mats := {
		1: _stone(Color(0.38, 0.35, 0.42), Color(0.47, 0.44, 0.5), Vector2(1.1, 1.1), 0.0),
		2: _stone(Color(0.34, 0.36, 0.44), Color(0.43, 0.45, 0.52), Vector2(1.1, 1.1), 0.0),
		3: _stone(Color(0.33, 0.28, 0.38), Color(0.42, 0.35, 0.45), Vector2(1.4, 1.4), 0.0),
		0: _stone(Color(0.5, 0.42, 0.32), Color(0.6, 0.5, 0.38), Vector2(0.7, 0.7), 0.0),
	}
	var wall_mats := {
		1: _stone(Color(0.30, 0.25, 0.34), Color(0.38, 0.32, 0.42), Vector2(0.8, 0.4), 1.0),
		2: _stone(Color(0.27, 0.27, 0.35), Color(0.35, 0.35, 0.44), Vector2(0.8, 0.4), 1.0),
		3: _stone(Color(0.25, 0.2, 0.3), Color(0.33, 0.26, 0.38), Vector2(1.0, 0.5), 1.0),
	}
	var ceil_mat := _stone(Color(0.22, 0.19, 0.26), Color(0.28, 0.24, 0.32), Vector2(1.1, 1.1), 0.0)
	var level := Node3D.new()
	level.name = "Level"
	add_child(level)
	# Floors and ceilings
	var floor_groups := {}
	var ceil_groups := {}
	for c: Vector2i in cell_room:
		var r: String = cell_room[c]
		var area: int = 0 if D.ROOMS[r].get("secret", false) else D.ROOMS[r]["area"]
		var key := "%d_%d_%d" % [c.x / CHUNK, c.y / CHUNK, area]
		if not floor_groups.has(key):
			floor_groups[key] = {"area": area, "cells": {}}
		floor_groups[key]["cells"][c] = true
		var h: float = cell_h[c]
		var ckey := "%d_%d_%d" % [c.x / CHUNK, c.y / CHUNK, int(h * 10)]
		if not ceil_groups.has(ckey):
			ceil_groups[ckey] = {"h": h, "cells": {}}
		ceil_groups[ckey]["cells"][c] = true
	for key in floor_groups:
		var g: Dictionary = floor_groups[key]
		for rect: Rect2i in _greedy(g["cells"]):
			_box_mesh(floor_mats[g["area"]], _rect_center(rect, -0.1), Vector3(rect.size.x, 0.2, rect.size.y), level)
	for key in ceil_groups:
		var g: Dictionary = ceil_groups[key]
		for rect: Rect2i in _greedy(g["cells"]):
			_box_mesh(ceil_mat, _rect_center(rect, g["h"] + 0.1), Vector3(rect.size.x, 0.2, rect.size.y), level)
	# One floor collider for everything: own layer 2, so the crosshair ray hits it but the (floating) player ignores it.
	_collider(Vector3(map_w / 2.0 - D.ORIGIN.x, -0.1, map_h / 2.0 - D.ORIGIN.y), Vector3(map_w, 0.2, map_h), "", 2)
	# Walls: every rock cell that touches a room becomes a block as high as the highest room next to it.
	var wall_groups := {}
	var all_walls := {}
	for z in range(-1, map_h + 1):
		for x in range(-1, map_w + 1):
			var c := Vector2i(x, z)
			if _ch(c) != " ":
				continue
			var h := 0.0
			var area := 1
			for dz in [-1, 0, 1]:
				for dx in [-1, 0, 1]:
					var n := c + Vector2i(dx, dz)
					if cell_h.has(n) and cell_h[n] > h:
						h = cell_h[n]
						var r: String = cell_room[n]
						area = D.ROOMS[r]["area"]
			if h == 0.0:
				continue
			all_walls[c] = true
			var key := "%d_%d_%d_%d" % [floori(x / float(CHUNK)), floori(z / float(CHUNK)), int(h * 10), area]
			if not wall_groups.has(key):
				wall_groups[key] = {"h": h, "area": area, "cells": {}}
			wall_groups[key]["cells"][c] = true
	for key in wall_groups:
		var g: Dictionary = wall_groups[key]
		for rect: Rect2i in _greedy(g["cells"]):
			_box_mesh(wall_mats[g["area"]], _rect_center(rect, g["h"] / 2.0), Vector3(rect.size.x, g["h"], rect.size.y), level)
	for rect: Rect2i in _greedy(all_walls):
		_collider(_rect_center(rect, 3.0), Vector3(rect.size.x, 6.0, rect.size.y))
	# Where a low corridor meets a high room, a lintel closes the gap above the opening.
	for c: Vector2i in cell_room:
		var h: float = cell_h[c]
		for d: Vector2i in DIRS:
			var n := c + d
			if cell_h.has(n) and cell_h[n] > h + 0.01:
				var hn: float = cell_h[n]
				var p := _cell_center(c) + Vector3(d.x, 0, d.y) * 0.4
				p.y = (h + hn) / 2.0
				var size := Vector3(1.0 if d.x == 0 else 0.2, hn - h, 1.0 if d.y == 0 else 0.2)
				_box_mesh(wall_mats[rooms[cell_room[n]]["area"]], p, size, level)
	# Pillars
	for c: Vector2i in cell_room:
		if _ch(c) != "o":
			continue
		var h: float = cell_h[c]
		var p := _cell_center(c)
		var col := Color(0.4, 0.35, 0.45) if rooms[cell_room[c]]["area"] != 3 else Color(0.36, 0.3, 0.42)
		_part(level, m_cyl, col, p + Vector3(0, h / 2, 0), Vector3(0.9, h, 0.9))
		_part(level, m_box, col.darkened(0.15), p + Vector3(0, 0.12, 0), Vector3(1.2, 0.24, 1.2))
		_part(level, m_box, col.darkened(0.15), p + Vector3(0, h - 0.12, 0), Vector3(1.2, 0.24, 1.2))
		_collider(p + Vector3(0, h / 2, 0), Vector3(0.9, h, 0.9))
		blocked.append(Vector3(p.x, p.z, 0.7))
	# wooden ceiling beams in the base camp, like in the test room
	for x in [-4.5, 0.0, 4.5]:
		_part(level, m_box, Color(0.32, 0.21, 0.13), Vector3(x, 3.2 - 0.12, 0), Vector3(0.3, 0.24, 12.0))


## Base camp at the entrance: cleaning shelf, the two drop-offs and Lumina's seal.
func _build_base_camp() -> void:
	var x0 := -7.0
	var z0 := -6.0
	var z1 := 6.0
	# rug marks the base camp
	_part(self, m_box, Color(0.5, 0.22, 0.3), Vector3(-3.4, 0.005, 4.3), Vector3(6.4, 0.01, 3.0), Vector3.ZERO, "", false)
	_part(self, m_box, Color(0.85, 0.65, 0.3), Vector3(-3.4, 0.006, 4.3), Vector3(6.0, 0.01, 2.6), Vector3.ZERO, "", false)
	_part(self, m_box, Color(0.5, 0.22, 0.3), Vector3(-3.4, 0.007, 4.3), Vector3(5.8, 0.01, 2.4), Vector3.ZERO, "", false)
	blocked.append(Vector3(-3.4, 4.3, 2.2))

	# Putzregal against the left wall
	var shelf := Node3D.new()
	shelf.position = Vector3(x0 + 0.35, 0, 3.4)
	add_child(shelf)
	var wood := Color(0.52, 0.34, 0.2)
	for dz in [-0.85, 0.85]:
		_part(shelf, m_box, wood.darkened(0.1), Vector3(0, 1.0, dz), Vector3(0.6, 2.0, 0.08))
	for y in [0.35, 1.05, 1.75]:
		_part(shelf, m_box, wood, Vector3(0, y, 0), Vector3(0.6, 0.06, 1.78))
	var broom := Node3D.new()
	broom.position = Vector3(0.35, 0, -0.5)
	broom.rotation = Vector3(0, 0, 0.18)
	shelf.add_child(broom)
	_part(broom, m_cyl, Color(0.6, 0.42, 0.25), Vector3(0, 0.95, 0), Vector3(0.04, 1.5, 0.04))
	_part(broom, m_cone, Color(0.98, 0.82, 0.45), Vector3(0, 0.17, 0), Vector3(0.3, 0.34, 0.14), Vector3(PI, 0, 0))
	shelf_tools["broom"] = broom
	var spray := Node3D.new()
	spray.position = Vector3(0, 1.08, 0.35)
	shelf.add_child(spray)
	_spray_model(spray, 1.4)
	shelf_tools["spray"] = spray
	_part(shelf, m_cyl, Color(0.55, 0.6, 0.7), Vector3(0, 0.52, -0.4), Vector3(0.3, 0.28, 0.3), Vector3.ZERO, "metal")
	_part(shelf, m_cyl, Color(0.85, 0.55, 0.75), Vector3(0, 1.88, -0.5), Vector3(0.12, 0.2, 0.12))
	_part(shelf, m_cyl, Color(0.55, 0.75, 0.95), Vector3(0, 1.88, -0.25), Vector3(0.12, 0.24, 0.12))
	_sign(Vector3(x0 + 0.4, 2.35, 3.4), "Putzregal", Vector3(0, PI / 2, 0))
	_collider(shelf.position + Vector3(0, 1.0, 0), Vector3(0.7, 2.0, 1.8), "shelf")
	drop_pos["shelf"] = Vector2(shelf.position.x, shelf.position.z)
	blocked.append(Vector3(shelf.position.x, shelf.position.z, 1.2))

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
	blocked.append(Vector3(chute.position.x, chute.position.z, 1.3))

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
	blocked.append(Vector3(barrel.position.x, barrel.position.z, 1.2))

	# Lumina's seal on the back wall: glows brighter the cleaner the dungeon is. One gem per section.
	var seal := Node3D.new()
	seal.position = Vector3(2.8, 1.9, z1 - 0.02)
	seal.rotation = Vector3(PI / 2, 0, 0)
	add_child(seal)
	_part(seal, m_torus, Color(0.75, 0.65, 0.4), Vector3.ZERO, Vector3(0.6, 0.6, 0.6), Vector3.ZERO, "metal")
	seal_glow = _part(seal, m_cyl, Color(0.5, 0.45, 0.6), Vector3(0, 0, 0), Vector3(1.0, 0.02, 1.0), Vector3.ZERO, "glow", false)
	seal_glow.material_override = seal_glow.material_override.duplicate()
	_part(seal, m_box, Color(0.95, 0.9, 0.7), Vector3(0, -0.02, 0), Vector3(0.08, 0.01, 0.8), Vector3.ZERO, "glow", false)
	_part(seal, m_box, Color(0.95, 0.9, 0.7), Vector3(0, -0.02, 0), Vector3(0.8, 0.01, 0.08), Vector3.ZERO, "glow", false)
	for n in D.SECTIONS:
		var a: float = PI / 2 + n * TAU / D.SECTIONS.size()
		var gem := _part(seal, m_sphere, Color(0.35, 0.3, 0.45), Vector3(cos(a) * 0.72, -0.04, sin(a) * 0.72), Vector3(0.16, 0.1, 0.16), Vector3.ZERO, "glow", false)
		gem.material_override = gem.material_override.duplicate()
		seal_gems[n] = gem
	seal_light = OmniLight3D.new()
	seal_light.light_color = Color(1.0, 0.9, 0.6)
	seal_light.omni_range = 4.5
	seal_light.position = Vector3(2.8, 1.9, z1 - 0.6)
	add_child(seal_light)
	_sign(Vector3(2.8, 2.85, z1 - 0.05), "Siegel der Göttin", Vector3(0, PI, 0), Color(1.0, 0.92, 0.6))
	blocked.append(Vector3(2.8, z1 - 0.5, 1.0))

	# Rüstella was here: discarded armor and a sword stuck in the wall (only after her first run)
	camp_mess.append(_part(self, m_box, Color(0.75, 0.75, 0.8), Vector3(6.3, 0.15, -5.2), Vector3(0.5, 0.3, 0.35), Vector3(0.2, 0.5, 0.3), "metal"))
	camp_mess.append(_part(self, m_sphere, Color(0.75, 0.75, 0.8), Vector3(5.7, 0.14, -5.4), Vector3(0.36, 0.3, 0.36), Vector3.ZERO, "metal"))
	blocked.append(Vector3(6.0, -5.3, 0.7))
	camp_mess.append(_part(self, m_box, Color(0.8, 0.8, 0.85), Vector3(-3.0, 2.3, z0 + 0.35), Vector3(0.06, 0.06, 0.8), Vector3(0.35, 0.2, 0), "metal"))
	camp_mess.append(_part(self, m_box, Color(0.55, 0.35, 0.2), Vector3(-3.0, 2.15, z0 + 0.73), Vector3(0.3, 0.06, 0.06), Vector3(0.35, 0.2, 0)))


func _build_portal() -> void:
	# Abgabe-Portal in the crossing, next to the door from the entrance.
	_build_portal_at("portal", Vector3(4.6, 0, -17.7), 0.0, "Abgabe-Portal\nStaub & Schleim")


## Second portal at the east wall of the Rüstkammer, so the boss room is not so far from a drop-off.
func _build_portal2() -> void:
	var r := _room_rect("R")
	_build_portal_at("portal2", Vector3(r.end.x - 0.45, 0, r.get_center().y + 0.5), PI / 2, "Abgabe-Portal\nStaub, Schleim & Heldenkram")


func _build_portal_at(id: String, pos: Vector3, rot_y: float, text: String) -> void:
	if drop_nodes.has(id):
		return
	var portal := Node3D.new()
	portal.position = pos
	portal.rotation.y = rot_y
	add_child(portal)
	_part(portal, m_cyl, Color(0.4, 0.35, 0.45), Vector3(0, 0.1, 0), Vector3(1.4, 0.2, 1.4))
	var ring := Node3D.new()
	ring.position = Vector3(0, 1.2, 0)
	ring.rotation = Vector3(PI / 2, 0, 0)
	portal.add_child(ring)
	_part(ring, m_torus, Color(0.75, 0.65, 0.4), Vector3.ZERO, Vector3(0.75, 0.75, 0.75), Vector3.ZERO, "metal")
	_part(ring, m_cyl, Color(0.7, 0.45, 1.0, 0.75), Vector3.ZERO, Vector3(1.3, 0.02, 1.3), Vector3.ZERO, "glow", false)
	var pl := OmniLight3D.new()
	pl.light_color = Color(0.75, 0.5, 1.0)
	pl.light_energy = 0.9
	pl.omni_range = 3.0
	pl.position = Vector3(0, 1.2, 0.6)
	portal.add_child(pl)
	drop_nodes[id] = portal
	var ps := _sign(pos + Vector3(0, 2.25, 0), text, Vector3.ZERO, Color(0.85, 0.7, 1.0))
	ps.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y  # always faces Ysabael, so the text is never mirrored
	ps.pixel_size = 0.0042
	_collider(pos + Vector3(0, 1.0, 0), Vector3(1.4, 2.0, 0.4), id).rotation.y = rot_y
	drop_pos[id] = Vector2(pos.x, pos.z)


## Furniture and props for the rooms behind the base camp.
func _build_decor() -> void:
	var wood := Color(0.5, 0.33, 0.19)
	# Vorratskammer: crates, sacks and barrels along the walls
	for p: Vector3 in [Vector3(-15.3, 0, -15.3), Vector3(-14.3, 0, -15.4), Vector3(-15.3, 0, -14.2), Vector3(-8.7, 0, -15.3), Vector3(-15.3, 0, -8.8)]:
		_part(self, m_box, wood.lightened(rng.randf_range(-0.1, 0.1)), p + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8), Vector3(0, rng.randf_range(-0.2, 0.2), 0))
		_collider(p + Vector3(0, 0.4, 0), Vector3(0.8, 0.8, 0.8))
		blocked.append(Vector3(p.x, p.z, 0.8))
	_part(self, m_box, wood, Vector3(-14.3, 1.2, -15.4), Vector3(0.6, 0.6, 0.6), Vector3(0, 0.4, 0))
	for p: Vector3 in [Vector3(-9.0, 0, -9.0), Vector3(-9.8, 0, -8.8)]:
		_part(self, m_sphere, Color(0.8, 0.7, 0.5), p + Vector3(0, 0.3, 0), Vector3(0.6, 0.65, 0.55))
		blocked.append(Vector3(p.x, p.z, 0.6))
	_sign(Vector3(-12.0, 2.2, -15.9), "Snacks für Monster\nNICHT für Helden!", Vector3.ZERO, Color(0.95, 0.85, 0.7))

	# Kreuzung: signpost in the middle
	var post := Vector3(0.5, 0, -22.5)
	_part(self, m_cyl, wood, post + Vector3(0, 1.1, 0), Vector3(0.14, 2.2, 0.14))
	_part(self, m_box, wood.lightened(0.15), post + Vector3(-0.55, 1.9, 0), Vector3(1.0, 0.25, 0.05))
	_part(self, m_box, wood.lightened(0.15), post + Vector3(0.55, 1.6, 0), Vector3(1.0, 0.25, 0.05))
	_part(self, m_box, wood.lightened(0.15), post + Vector3(0, 2.2, -0.3), Vector3(0.05, 0.25, 0.8))
	var sign_texts := [[Vector3(-0.55, 1.9, 0.04), "← Fallen"], [Vector3(0.55, 1.6, 0.04), "Schätze →"]]
	for st in sign_texts:
		var l := _sign(post + st[0], st[1], Vector3.ZERO, Color(1, 0.95, 0.85))
		l.pixel_size = 0.0035
	var l2 := _sign(post + Vector3(0.04, 2.2, -0.3), "Boss ↑", Vector3(0, PI / 2, 0), Color(1, 0.95, 0.85))
	l2.pixel_size = 0.0035
	_collider(post + Vector3(0, 1.0, 0), Vector3(0.3, 2.0, 0.3))
	blocked.append(Vector3(post.x, post.z, 0.6))

	# Fallenraum: spike plates (all triggered, of course) and a warning sign nobody reads
	for p: Vector3 in [Vector3(-17.5, 0, -25.5), Vector3(-12.0, 0, -25.5), Vector3(-17.5, 0, -19.5), Vector3(-12.0, 0, -19.5)]:
		_part(self, m_box, Color(0.3, 0.28, 0.32), p + Vector3(0, 0.02, 0), Vector3(1.6, 0.04, 1.6))
		for i in 9:
			_part(self, m_cone, Color(0.7, 0.7, 0.75), p + Vector3((i % 3 - 1) * 0.45, 0.2, (i / 3 - 1) * 0.45), Vector3(0.14, 0.35, 0.14), Vector3.ZERO, "metal")
		_collider(p + Vector3(0, 0.2, 0), Vector3(1.6, 0.4, 1.6))
		blocked.append(Vector3(p.x, p.z, 1.3))
	_sign(Vector3(-14.5, 2.3, -27.9), "VORSICHT, FALLEN!\n(Ja, wirklich. Lies das, Held.)", Vector3.ZERO, Color(1.0, 0.7, 0.5))

	# Schatzkammer: the treasure chest drop-off and coin piles
	var chest := Node3D.new()
	chest.position = Vector3(18.2, 0, -23.0)
	chest.rotation.y = -PI / 2
	add_child(chest)
	var cw := Color(0.55, 0.32, 0.16)
	_part(chest, m_box, cw, Vector3(0, 0.4, 0), Vector3(1.4, 0.8, 0.9))
	_part(chest, m_box, cw.lightened(0.08), Vector3(0, 0.95, -0.25), Vector3(1.42, 0.12, 0.92), Vector3(-0.7, 0, 0))
	for sx in [-0.55, 0.55]:
		_part(chest, m_box, Color(0.95, 0.78, 0.35), Vector3(sx, 0.4, 0), Vector3(0.1, 0.82, 0.92), Vector3.ZERO, "metal")
	_part(chest, m_box, Color(1.0, 0.85, 0.4), Vector3(0, 0.79, 0), Vector3(1.2, 0.05, 0.7), Vector3.ZERO, "glow")
	var cl := OmniLight3D.new()
	cl.light_color = Color(1.0, 0.82, 0.4)
	cl.light_energy = 0.7
	cl.omni_range = 3.0
	cl.position = Vector3(0, 1.3, 0.3)
	chest.add_child(cl)
	drop_nodes["chest"] = chest
	_sign(chest.position + Vector3(-0.6, 1.75, 0), "Schatztruhe\nnur Heldenkram", Vector3(0, -PI / 2, 0), Color(1.0, 0.88, 0.5))
	_collider(chest.position + Vector3(0, 0.5, 0), Vector3(0.9, 1.0, 1.4), "chest")
	drop_pos["chest"] = Vector2(chest.position.x, chest.position.z)
	blocked.append(Vector3(chest.position.x, chest.position.z, 1.3))
	for p: Vector3 in [Vector3(12.0, 0, -26.0), Vector3(17.8, 0, -26.2), Vector3(12.2, 0, -20.0)]:
		for i in 6:
			_part(self, m_cyl, Color(1.0, 0.82, 0.3), p + Vector3(rng.randf_range(-0.25, 0.25), 0.02 + i * 0.03, rng.randf_range(-0.25, 0.25)), Vector3(0.14, 0.025, 0.14), Vector3.ZERO, "metal")
		_part(self, m_sphere, Color(1.0, 0.82, 0.3), p + Vector3(0, 0.08, 0), Vector3(0.5, 0.22, 0.5), Vector3.ZERO, "metal")
		blocked.append(Vector3(p.x, p.z, 0.6))

	# Wachraum: card table, and the Greifzange on a weapon rack
	var table := Vector3(1.5, 0, -38.5)
	_part(self, m_box, wood, table + Vector3(0, 0.75, 0), Vector3(1.6, 0.08, 1.0))
	for sx in [-0.7, 0.7]:
		for sz in [-0.4, 0.4]:
			_part(self, m_box, wood.darkened(0.2), table + Vector3(sx, 0.37, sz), Vector3(0.08, 0.74, 0.08))
	for i in 5:
		_part(self, m_box, Color(0.95, 0.95, 0.9), table + Vector3(rng.randf_range(-0.6, 0.6), 0.8, rng.randf_range(-0.35, 0.35)), Vector3(0.09, 0.005, 0.13), Vector3(0, rng.randf() * PI, 0))
	_part(self, m_sphere, Color(0.92, 0.9, 0.82), table + Vector3(0.5, 0.86, -0.2), Vector3(0.18, 0.2, 0.18))
	_collider(table + Vector3(0, 0.4, 0), Vector3(1.6, 0.8, 1.0))
	blocked.append(Vector3(table.x, table.z, 1.2))
	tongs_pickup = Node3D.new()
	tongs_pickup.position = Vector3(-3.75, 0, -36.5)
	add_child(tongs_pickup)
	_part(tongs_pickup, m_box, wood, Vector3(0, 1.0, 0), Vector3(0.12, 0.1, 1.4))
	_part(tongs_pickup, m_box, wood, Vector3(0, 1.6, 0), Vector3(0.12, 0.1, 1.4))
	for sz in [-0.65, 0.65]:
		_part(tongs_pickup, m_box, wood.darkened(0.15), Vector3(0, 0.9, sz), Vector3(0.1, 1.8, 0.1))
	var tongs := Node3D.new()
	tongs.position = Vector3(0.12, 1.35, 0)
	tongs.rotation = Vector3(PI / 2, 0, 0)
	tongs_pickup.add_child(tongs)
	_tongs_model(tongs, 1.6, false)
	var tl := OmniLight3D.new()
	tl.light_color = Color(1.0, 0.9, 0.6)
	tl.light_energy = 0.6
	tl.omni_range = 2.0
	tl.position = Vector3(0.6, 1.4, 0)
	tongs_pickup.add_child(tl)
	_collider(tongs_pickup.position + Vector3(0.1, 1.0, 0), Vector3(0.4, 2.0, 1.4), "pickup:tongs", 1, tongs_pickup).position = Vector3(0.1, 1.0, 0)
	blocked.append(Vector3(tongs_pickup.position.x, tongs_pickup.position.z, 1.0))

	# Bossraum: throne, burnt-out selfie campfire, a few cracked floor stones
	var throne := Vector3(19.0, 0, -46.8)
	var gold := Color(0.95, 0.78, 0.35)
	_part(self, m_box, Color(0.45, 0.2, 0.3), throne + Vector3(0, 0.5, 0), Vector3(2.4, 1.0, 1.4))
	_part(self, m_box, Color(0.45, 0.2, 0.3), throne + Vector3(0, 1.8, -0.55), Vector3(2.4, 2.6, 0.3))
	_part(self, m_box, gold, throne + Vector3(0, 3.15, -0.55), Vector3(2.5, 0.15, 0.35), Vector3.ZERO, "metal")
	for sx in [-1.15, 1.15]:
		_part(self, m_box, gold, throne + Vector3(sx, 1.2, 0), Vector3(0.18, 0.4, 1.4), Vector3.ZERO, "metal")
	_collider(throne + Vector3(0, 1.0, -0.1), Vector3(2.4, 2.0, 1.4))
	blocked.append(Vector3(throne.x, throne.z, 1.8))
	var fire := Vector3(13.5, 0, -36.0)
	for i in 6:
		var a := i * TAU / 6.0
		_part(self, m_sphere, Color(0.45, 0.42, 0.45), fire + Vector3(cos(a) * 0.45, 0.08, sin(a) * 0.45), Vector3(0.25, 0.18, 0.22))
	for i in 3:
		_part(self, m_cyl, Color(0.12, 0.09, 0.08), fire + Vector3(0, 0.08, 0), Vector3(0.09, 0.7, 0.09), Vector3(PI / 2, i * 1.05, 0))
	_part(self, m_sphere, Color(1.0, 0.45, 0.15), fire + Vector3(0, 0.1, 0), Vector3(0.18, 0.08, 0.18), Vector3.ZERO, "glow")
	_sign(fire + Vector3(0, 1.2, -0.8), "#Bosskampf #Lagerfeuer #Selfie", Vector3.ZERO, Color(1.0, 0.75, 0.85)).pixel_size = 0.0035
	blocked.append(Vector3(fire.x, fire.z, 0.9))
	_build_decor_more()


## Props for the rooms added with the bigger dungeon. Placed from each room's floor rectangle.
func _build_decor_more() -> void:
	var wood := Color(0.5, 0.33, 0.19)
	var gold := Color(0.95, 0.78, 0.35)

	# Pilzgrotte: clusters of glowing mushrooms, one of them huge
	var g := _room_rect("G")
	var shroom_cols := [Color(0.4, 0.95, 0.95), Color(1.0, 0.5, 0.85), Color(0.7, 0.55, 1.0), Color(0.55, 1.0, 0.6)]
	var spots := [Vector2(g.position.x + 1.3, g.position.y + 1.3), Vector2(g.position.x + 1.3, g.end.y - 1.3), Vector2(g.end.x - 1.5, g.end.y - 1.3), Vector2(g.get_center().x - 1.0, g.end.y - 1.0)]
	for i in spots.size():
		var sp: Vector2 = spots[i]
		var col: Color = shroom_cols[i % shroom_cols.size()]
		for j in 5:
			var hgt := rng.randf_range(0.25, 0.7)
			var off := Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
			var base := Vector3(sp.x, 0, sp.y) + off
			_part(self, m_cyl, Color(0.92, 0.88, 0.8), base + Vector3(0, hgt / 2.0, 0), Vector3(0.08, hgt, 0.08) * (1.0 + hgt))
			_part(self, m_sphere, col, base + Vector3(0, hgt, 0), Vector3(0.45, 0.2, 0.45) * (0.6 + hgt), Vector3.ZERO, "glow")
		blocked.append(Vector3(sp.x, sp.y, 1.1))
	var big := Vector3(g.position.x + 1.4, 0, g.get_center().y - 2.6)
	_part(self, m_cyl, Color(0.92, 0.88, 0.8), big + Vector3(0, 0.9, 0), Vector3(0.35, 1.8, 0.35))
	_part(self, m_sphere, Color(1.0, 0.45, 0.8), big + Vector3(0, 1.9, 0), Vector3(1.8, 0.7, 1.8), Vector3.ZERO, "glow")
	for i in 6:
		var a := i * TAU / 6.0
		_part(self, m_sphere, Color(1.0, 0.95, 1.0), big + Vector3(cos(a) * 0.55, 2.1, sin(a) * 0.55), Vector3(0.18, 0.08, 0.18), Vector3.ZERO, "glow", false)
	_collider(big + Vector3(0, 0.9, 0), Vector3(0.4, 1.8, 0.4))
	blocked.append(Vector3(big.x, big.z, 1.2))
	var gl := OmniLight3D.new()
	gl.light_color = Color(0.7, 0.6, 1.0)
	gl.light_energy = 1.0
	gl.omni_range = 7.0
	gl.position = Vector3(g.get_center().x, 2.4, g.get_center().y)
	add_child(gl)
	_sign(Vector3(g.get_center().x + 1.0, 2.3, g.position.y + 0.08), "Leuchtpilze\nBitte NICHT essen!\n(Nebenwirkung: Isekai)", Vector3.ZERO, Color(0.85, 0.95, 1.0))

	# Monster-Schlafsaal: bunk beds along both long walls
	var z := _room_rect("Z")
	var blankets := [Color(0.45, 0.55, 0.85), Color(0.85, 0.45, 0.55), Color(0.5, 0.75, 0.5), Color(0.85, 0.7, 0.4)]
	var bi := 0
	for row in [z.position.y + 1.1, z.end.y - 1.1]:
		for x in [z.position.x + 2.2, z.position.x + 4.6, z.position.x + 7.0]:
			var bp := Vector3(x, 0, row)
			for level in [0.35, 1.45]:
				_part(self, m_box, wood, bp + Vector3(0, level, 0), Vector3(1.05, 0.18, 2.0))
				_part(self, m_box, blankets[bi % blankets.size()], bp + Vector3(0, level + 0.14, 0.2), Vector3(0.95, 0.12, 1.4))
				_part(self, m_box, Color(0.95, 0.95, 0.92), bp + Vector3(0, level + 0.16, -0.72), Vector3(0.7, 0.14, 0.35))
				bi += 1
			for sx in [-0.5, 0.5]:
				for sz in [-0.95, 0.95]:
					_part(self, m_box, wood.darkened(0.2), bp + Vector3(sx, 0.95, sz), Vector3(0.08, 1.9, 0.08))
			_collider(bp + Vector3(0, 0.95, 0), Vector3(1.1, 1.9, 2.0))
			blocked.append(Vector3(bp.x, bp.z, 1.3))
	_sign(Vector3(z.end.x - 0.08, 2.0, z.get_center().y), "Psst! Nachtschicht schläft.\n(Helden: bitte leise. Haha.)", Vector3(0, -PI / 2, 0), Color(0.85, 0.85, 1.0))

	# Kerker: three cells along the north wall, every cell door wide open (heroes, again)
	var j := _room_rect("J")
	var depth := 1.8
	var iron := Color(0.32, 0.3, 0.34)
	for k in [1, 2]:
		var x: float = j.position.x + k * 3.0
		for i in 8:
			_part(self, m_cyl, iron, Vector3(x, 1.2, j.position.y + 0.12 + i * 0.24), Vector3(0.05, 2.4, 0.05), Vector3.ZERO, "metal")
		_part(self, m_box, iron, Vector3(x, 2.35, j.position.y + depth / 2.0), Vector3(0.08, 0.08, depth), Vector3.ZERO, "metal")
		_collider(Vector3(x, 1.2, j.position.y + depth / 2.0), Vector3(0.12, 2.4, depth))
	for k in 3:
		var hinge := Vector3(j.position.x + k * 3.0 + 0.1, 0, j.position.y + depth)
		var door := Node3D.new()
		door.position = hinge
		door.rotation.y = -1.25
		add_child(door)
		for i in 5:
			_part(door, m_cyl, iron, Vector3(0.12 + i * 0.22, 1.1, 0), Vector3(0.045, 2.2, 0.045), Vector3.ZERO, "metal")
		_part(door, m_box, iron, Vector3(0.55, 2.15, 0), Vector3(1.1, 0.07, 0.07), Vector3.ZERO, "metal")
		_part(door, m_box, iron, Vector3(0.55, 0.15, 0), Vector3(1.1, 0.07, 0.07), Vector3.ZERO, "metal")
		blocked.append(Vector3(hinge.x + 0.4, hinge.z + 0.3, 0.6))
	_part(self, m_box, wood.darkened(0.2), Vector3(j.end.x - 1.5, 0.3, j.position.y + 0.5), Vector3(1.6, 0.12, 0.5))
	_sign(Vector3(j.get_center().x, 2.45, j.position.y + 0.08), "Zelle 3: reserviert für Helden,\ndie ihre Rechnung nicht zahlen", Vector3.ZERO, Color(0.95, 0.85, 0.75)).pixel_size = 0.0038

	# Alchemielabor: a big bubbling cauldron and shelves full of potions
	var l := _room_rect("L")
	var cauldron := Vector3(l.get_center().x, 0, l.get_center().y + 0.6)
	_part(self, m_cyl, Color(0.18, 0.16, 0.2), cauldron + Vector3(0, 0.5, 0), Vector3(1.6, 1.0, 1.6), Vector3.ZERO, "metal")
	_part(self, m_torus, Color(0.25, 0.22, 0.27), cauldron + Vector3(0, 1.0, 0), Vector3(1.65, 1.0, 1.65), Vector3.ZERO, "metal")
	_part(self, m_cyl, Color(0.45, 1.0, 0.5), cauldron + Vector3(0, 0.98, 0), Vector3(1.4, 0.03, 1.4), Vector3.ZERO, "glow")
	for i in 5:
		_part(self, m_sphere, Color(0.65, 1.0, 0.6, 0.85), cauldron + Vector3(rng.randf_range(-0.45, 0.45), 1.02, rng.randf_range(-0.45, 0.45)), Vector3.ONE * rng.randf_range(0.1, 0.2), Vector3.ZERO, "glow", false)
	_sprite(self, Color(0.4, 1.0, 0.5), Color(0.8, 1.0, 0.8), 0, cauldron + Vector3(0, 1.3, 0), Vector2(2.2, 2.2), 0.35)
	var cl := OmniLight3D.new()
	cl.light_color = Color(0.5, 1.0, 0.5)
	cl.light_energy = 1.1
	cl.omni_range = 5.0
	cl.position = cauldron + Vector3(0, 1.8, 0)
	add_child(cl)
	_collider(cauldron + Vector3(0, 0.5, 0), Vector3(1.5, 1.0, 1.5))
	blocked.append(Vector3(cauldron.x, cauldron.z, 1.6))
	for side in [l.position.x + 0.45, l.end.x - 0.45]:
		var table := Vector3(side, 0, l.get_center().y + 1.0)
		_part(self, m_box, wood, table + Vector3(0, 0.8, 0), Vector3(0.8, 0.08, 2.4))
		_part(self, m_box, wood.darkened(0.25), table + Vector3(0, 0.4, 0), Vector3(0.7, 0.8, 2.2))
		for i in 6:
			var potion := Color.from_hsv(rng.randf(), 0.7, 1.0, 0.85)
			_part(self, m_cyl, potion, table + Vector3(rng.randf_range(-0.2, 0.2), 0.95, -1.0 + i * 0.4), Vector3(0.14, 0.22, 0.14), Vector3.ZERO, "glow", false)
		_collider(table + Vector3(0, 0.45, 0), Vector3(0.8, 0.9, 2.4))
		blocked.append(Vector3(table.x, table.z, 1.5))
	_sign(Vector3(l.get_center().x, 2.4, l.end.y - 0.08), "Tränke NICHT trinken!\n(Ja, das gilt auch für Helden.)", Vector3(0, PI, 0), Color(0.75, 1.0, 0.75))

	# Rüstkammer: armor stands with Rüstella's discarded armor sets
	var r := _room_rect("R")
	var sets := [Color(0.8, 0.8, 0.86), Color(1.0, 0.8, 0.35), Color(0.22, 0.2, 0.25), Color(0.95, 0.55, 0.75), Color(0.75, 0.25, 0.3)]
	var si := 0
	for row in [[r.position.y + 0.7, 0.0], [r.end.y - 0.7, PI]]:
		for x in [r.position.x + 1.2, r.position.x + 3.0, r.end.x - 3.2, r.end.x - 1.4]:
			var ap := Vector3(x, 0, row[0])
			var col: Color = sets[si % sets.size()]
			si += 1
			var st := Node3D.new()
			st.position = ap
			st.rotation.y = row[1]
			add_child(st)
			_part(st, m_cyl, wood, Vector3(0, 0.05, 0), Vector3(0.6, 0.1, 0.6))
			_part(st, m_cyl, wood.darkened(0.2), Vector3(0, 0.7, 0), Vector3(0.08, 1.3, 0.08))
			_part(st, m_box, col, Vector3(0, 1.15, 0), Vector3(0.6, 0.65, 0.35), Vector3.ZERO, "metal")
			for sx in [-0.38, 0.38]:
				_part(st, m_sphere, col, Vector3(sx, 1.42, 0), Vector3(0.28, 0.2, 0.3), Vector3.ZERO, "metal")
			_part(st, m_sphere, col, Vector3(0, 1.7, 0), Vector3(0.36, 0.38, 0.38), Vector3.ZERO, "metal")
			_part(st, m_box, Color(0.08, 0.06, 0.1), Vector3(0, 1.7, 0.18), Vector3(0.24, 0.05, 0.04))
			_collider(ap + Vector3(0, 1.0, 0), Vector3(0.6, 2.0, 0.6))
			blocked.append(Vector3(ap.x, ap.z, 0.9))
	_sign(Vector3(r.position.x + 2.1, 2.55, r.position.y + 0.08), "Fundbüro: Rüstungen\n(jede nur 30 Sekunden getragen)", Vector3.ZERO, Color(1.0, 0.85, 0.85)).pixel_size = 0.0038

	# Krypta: two rows of coffins with candles
	var y := _room_rect("Y")
	for row in [y.position.y + 1.3, y.end.y - 1.3]:
		for x in [y.position.x + 1.5, y.position.x + 5.5, y.end.x - 1.5]:
			var cp := Vector3(x, 0, row)
			_part(self, m_box, Color(0.3, 0.22, 0.2), cp + Vector3(0, 0.3, 0), Vector3(0.9, 0.6, 2.0))
			_part(self, m_box, Color(0.36, 0.27, 0.24), cp + Vector3(0, 0.64, 0), Vector3(0.95, 0.08, 2.05))
			_part(self, m_box, Color(0.75, 0.7, 0.6), cp + Vector3(0, 0.69, -0.3), Vector3(0.08, 0.02, 0.6))
			_part(self, m_box, Color(0.75, 0.7, 0.6), cp + Vector3(0, 0.69, -0.45), Vector3(0.35, 0.02, 0.08))
			var candle := cp + Vector3(0.6, 0, 1.1 if row < y.get_center().y else -1.1)
			_part(self, m_cyl, Color(0.95, 0.92, 0.85), candle + Vector3(0, 0.25, 0), Vector3(0.08, 0.5, 0.08))
			_sprite(self, Color(1.0, 0.55, 0.2), Color(1.0, 0.9, 0.6), 1, candle + Vector3(0, 0.56, 0), Vector2(0.12, 0.18), 1.2, candle.x)
			_collider(cp + Vector3(0, 0.35, 0), Vector3(0.9, 0.7, 2.0))
			blocked.append(Vector3(cp.x, cp.z, 1.3))
	_sign(Vector3(y.end.x - 0.08, 2.2, y.get_center().y - 2.0), "Hier ruhen Skelette\n(nur in der Mittagspause)", Vector3(0, -PI / 2, 0), Color(0.85, 0.85, 0.95))

	# Spiegelsaal: tall mirrors, a ring light and the famous selfie spot
	var m := _room_rect("M")
	for i in 3:
		var mp := Vector3(m.position.x + 0.12, 0, m.position.y + 1.6 + i * 3.0)
		_part(self, m_box, gold, mp + Vector3(0, 1.6, 0), Vector3(0.12, 2.6, 1.3), Vector3.ZERO, "metal")
		_part(self, m_box, Color(0.75, 0.85, 0.95), mp + Vector3(0.07, 1.6, 0), Vector3(0.02, 2.3, 1.05), Vector3.ZERO, "metal", false)
		blocked.append(Vector3(mp.x, mp.z, 0.6))
	for i in 2:
		var mp := Vector3(m.position.x + 2.5 + i * 5.0, 0, m.position.y + 0.12)
		_part(self, m_box, gold, mp + Vector3(0, 1.8, 0), Vector3(1.3, 2.8, 0.12), Vector3.ZERO, "metal")
		_part(self, m_box, Color(0.75, 0.85, 0.95), mp + Vector3(0, 1.8, 0.07), Vector3(1.05, 2.5, 0.02), Vector3.ZERO, "metal", false)
		blocked.append(Vector3(mp.x, mp.z, 0.6))
	var spot := Vector3(m.get_center().x, 0.01, m.get_center().y - 0.5)
	_part(self, m_cyl, Color(1.0, 0.8, 0.4), spot, Vector3(1.6, 0.01, 1.6), Vector3.ZERO, "glow", false)
	_part(self, m_cyl, Color(0.35, 0.25, 0.4), spot + Vector3(0, 0.002, 0), Vector3(1.3, 0.01, 1.3), Vector3.ZERO, "", false)
	var ring_pos := spot + Vector3(1.8, 0, -1.4)
	_part(self, m_cyl, Color(0.2, 0.2, 0.22), ring_pos + Vector3(0, 0.8, 0), Vector3(0.05, 1.6, 0.05))
	var ring := _part(self, m_torus, Color(1.0, 0.98, 0.95), ring_pos + Vector3(0, 1.75, 0), Vector3(0.6, 0.6, 0.6), Vector3(PI / 2, -0.8, 0), "glow")
	ring.rotation = Vector3(PI / 2, 0, -0.8)
	blocked.append(Vector3(ring_pos.x, ring_pos.z, 0.6))
	blocked.append(Vector3(spot.x, spot.z, 0.4))
	_sign(Vector3(m.get_center().x, 3.1, m.position.y + 0.1), "★ Bester Selfie-Spot im Dungeon ★\n(laut Heldengilde)", Vector3.ZERO, Color(1.0, 0.85, 0.95))


func _sign(p: Vector3, text: String, rot: Vector3, c := Color(1, 0.95, 0.85)) -> Label3D:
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
	return l


## Lumina's magic barriers between the sections.
func _build_gates() -> void:
	for n in gate_cells:
		var cells: Array = gate_cells[n]
		var sum := Vector3.ZERO
		var xs := {}
		for c: Vector2i in cells:
			sum += _cell_center(c)
			xs[c.x] = true
		var center := sum / cells.size()
		var along_x := xs.size() > 1
		var h: float = cell_h[cells[0]]
		var size := Vector3(cells.size(), h, 0.15) if along_x else Vector3(0.15, h, cells.size())
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.7, 0.45, 1.0, 0.45)
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		var mesh := _box_mesh(m, center + Vector3(0, h / 2, 0), size)
		mesh.material_override = m
		# seal pattern on the barrier
		for side in [-1.0, 1.0]:
			var off := Vector3(0, 0, side * 0.09) if along_x else Vector3(side * 0.09, 0, 0)
			_part(mesh, m_torus, Color(1.0, 0.85, 1.0, 0.8), off + Vector3(0, -0.4, 0), Vector3(0.7, 0.3, 0.7), Vector3(PI / 2, 0, 0) if along_x else Vector3(0, 0, PI / 2), "glow", false)
			_part(mesh, m_box, Color(1.0, 0.85, 1.0, 0.8), off + Vector3(0, -0.4, 0), Vector3(0.08, 1.0, 0.02) if along_x else Vector3(0.02, 1.0, 0.08), Vector3.ZERO, "glow", false)
			_part(mesh, m_box, Color(1.0, 0.85, 1.0, 0.8), off + Vector3(0, -0.4, 0), Vector3(1.0, 0.08, 0.02) if along_x else Vector3(0.02, 0.08, 1.0), Vector3.ZERO, "glow", false)
		var label := Label3D.new()
		label.billboard = BaseMaterial3D.BILLBOARD_FIXED_Y
		label.position = center + Vector3(0, minf(h, 3.0) - 0.5, 0)
		label.font_size = 44
		label.outline_size = 16
		label.pixel_size = 0.0042
		label.modulate = Color(0.95, 0.85, 1.0)
		label.outline_modulate = Color(0.12, 0.05, 0.2)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.no_depth_test = true
		label.render_priority = 3
		label.outline_render_priority = 2
		add_child(label)
		var body := _collider(center + Vector3(0, h / 2, 0), Vector3(size.x, h, maxf(size.z, 0.4)) if along_x else Vector3(maxf(size.x, 0.4), h, size.z), "gate:%d" % n)
		gates[n] = {"open": false, "section": D.SEAL_CHARS[_ch(cells[0])], "center": center, "along_x": along_x, "body": body, "mesh": mesh, "label": label}


## Secret walls: look like the wall around them (a bit cracked), the hero's footprints lead there, E opens them.
## Every secret room has one find for the album on a pedestal.
func _build_secrets() -> void:
	for letter in secret_cells:
		var nodes: Array = []
		var body: StaticBody3D = null
		for c: Vector2i in secret_cells[letter]:
			# the side facing the normal room
			var out := Vector2i.ZERO
			var h := 0.0
			for d: Vector2i in DIRS:
				var n := c + d
				if cell_room.has(n) and cell_room[n] != letter:
					out = d
					h = maxf(h, cell_h[n])
			var area: int = D.ROOMS[letter]["area"]
			var mat := _stone(Color(0.30, 0.25, 0.34), Color(0.38, 0.32, 0.42), Vector2(0.8, 0.4), 1.0)
			if area == 2:
				mat = _stone(Color(0.27, 0.27, 0.35), Color(0.35, 0.35, 0.44), Vector2(0.8, 0.4), 1.0)
			elif area == 3:
				mat = _stone(Color(0.25, 0.2, 0.3), Color(0.33, 0.26, 0.38), Vector2(1.0, 0.5), 1.0)
			var p := _cell_center(c)
			# holder at the middle of the block, so the block and its cracks sink into the floor together
			var block := Node3D.new()
			block.position = p + Vector3(0, h / 2, 0)
			add_child(block)
			_box_mesh(mat, Vector3.ZERO, Vector3(1.0, h, 1.0), block)
			block.set_meta("h", h)
			nodes.append(block)
			# a few cracks on the face (thin dark lines)
			var face := Vector3(out.x, 0, out.y) * 0.51
			for i in 4:
				var ln := rng.randf_range(0.25, 0.5)
				var line := Vector3(0.01, 0.025, ln) if out.x != 0 else Vector3(ln, 0.025, 0.01)
				var rot := Vector3(rng.randf_range(-0.9, 0.9), 0, 0) if out.x != 0 else Vector3(0, 0, rng.randf_range(-0.9, 0.9))
				_part(block, m_box, Color(0.1, 0.07, 0.12), face + Vector3(0, -0.4 + i * 0.25, 0) + (Vector3(0, 0, rng.randf_range(-0.2, 0.2)) if out.x != 0 else Vector3(rng.randf_range(-0.2, 0.2), 0, 0)), line, rot, "", false)
			body = _collider(p + Vector3(0, h / 2, 0), Vector3(1.0, h, 1.0), "secret:" + letter)
			# Rüstella's footprints lead straight into the wall
			var dir := Vector3(out.x, 0, out.y)
			var side := Vector3(-dir.z, 0, dir.x)
			for i in 10:
				var fp := p + dir * (0.75 + i * 0.5) + side * (0.13 if i % 2 == 0 else -0.13)
				fp.y = 0.006
				var foot := _part(self, m_sphere, Color(0.28, 0.2, 0.16, 0.75), fp, Vector3(0.14, 0.01, 0.28), Vector3.ZERO, "", false)
				foot.rotation.y = atan2(dir.x, dir.z)
		secrets[letter] = {"open": false, "body": body, "nodes": nodes}
		# The find, on a pedestal in the middle of the secret room
		var center := _room_center(letter)
		_part(self, m_cyl, Color(0.5, 0.45, 0.55), center + Vector3(0, 0.45, 0), Vector3(0.6, 0.9, 0.6))
		_part(self, m_cyl, Color(0.95, 0.78, 0.35), center + Vector3(0, 0.92, 0), Vector3(0.7, 0.05, 0.7), Vector3.ZERO, "metal")
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.85, 0.55)
		light.light_energy = 1.2
		light.omni_range = 4.0
		light.position = center + Vector3(0, 2.0, 0)
		add_child(light)
		var find := Node3D.new()
		find.position = center + Vector3(0, 0.95, 0)
		add_child(find)
		match D.COLLECTIBLES[letter]["id"]:
			"status":
				_part(find, m_box, Color(0.97, 0.95, 0.88), Vector3(0, 0.01, 0), Vector3(0.3, 0.01, 0.4), Vector3(0, 0.3, 0))
				var l := Label3D.new()
				l.text = "STATUS\nOPEN!"
				l.position = Vector3(0, 0.02, 0)
				l.rotation = Vector3(-PI / 2, 0.3, 0)
				l.font_size = 32
				l.pixel_size = 0.003
				l.modulate = Color(0.3, 0.2, 0.4)
				find.add_child(l)
			"buch":
				_part(find, m_box, Color(0.85, 0.35, 0.6), Vector3(0, 0.04, 0), Vector3(0.3, 0.07, 0.42), Vector3(0, 0.3, 0))
				_part(find, m_box, Color(0.98, 0.96, 0.9), Vector3(0.012, 0.04, 0), Vector3(0.28, 0.06, 0.4), Vector3(0, 0.3, 0))
				# shelves full of light novels around the walls
				for i in 4:
					var a := i * TAU / 4.0 + PI / 4
					var bp := center + Vector3(cos(a) * 1.4, 0, sin(a) * 1.4)
					for j in 8:
						_part(self, m_box, Color.from_hsv(rng.randf(), 0.5, 0.85), bp + Vector3(rng.randf_range(-0.3, 0.3), 0.15 + (j % 4) * 0.5, rng.randf_range(-0.3, 0.3)), Vector3(0.12, 0.3, 0.22), Vector3(0, rng.randf() * PI, 0))
			"pfanne":
				_part(find, m_cyl, Color(1.0, 0.82, 0.3), Vector3(0, 0.05, 0), Vector3(0.42, 0.06, 0.42), Vector3.ZERO, "metal")
				_part(find, m_cyl, Color(0.95, 0.7, 0.2), Vector3(0, 0.08, 0), Vector3(0.36, 0.02, 0.36), Vector3.ZERO, "metal")
				_part(find, m_cyl, Color(0.4, 0.22, 0.12), Vector3(0, 0.06, 0.4), Vector3(0.05, 0.4, 0.05), Vector3(PI / 2, 0, 0))
				light.light_energy = 2.0
				light.light_color = Color(1.0, 0.8, 0.35)
			"truck":
				_part(find, m_box, Color(0.97, 0.97, 0.95), Vector3(0, 0.01, 0), Vector3(0.36, 0.01, 0.22), Vector3(0, 0.4, 0))
				_part(find, m_box, Color(0.95, 0.35, 0.25), Vector3(0, 0.016, -0.05), Vector3(0.3, 0.005, 0.05), Vector3(0, 0.4, 0))
				var tl := Label3D.new()
				tl.text = "TRUCK-KUN"
				tl.position = Vector3(0, 0.022, 0.03)
				tl.rotation = Vector3(-PI / 2, 0.4, 0)
				tl.font_size = 28
				tl.pixel_size = 0.0025
				tl.modulate = Color(0.25, 0.2, 0.3)
				find.add_child(tl)
			"npc":
				_part(find, m_box, Color(0.55, 0.4, 0.28), Vector3(0, 0.04, 0), Vector3(0.28, 0.07, 0.38), Vector3(0, -0.3, 0))
				_part(find, m_box, Color(0.95, 0.92, 0.82), Vector3(0.012, 0.04, 0), Vector3(0.26, 0.06, 0.36), Vector3(0, -0.3, 0))
				# a sad little straw bed in the corner
				_part(self, m_box, Color(0.85, 0.72, 0.4), center + Vector3(1.0, 0.08, -1.2), Vector3(0.9, 0.16, 1.6))
			"speicher":
				_part(find, m_sphere, Color(0.4, 0.75, 1.0), Vector3(0, 0.35, 0), Vector3(0.3, 0.6, 0.3), Vector3.ZERO, "glow")
				_part(find, m_sphere, Color(0.85, 0.95, 1.0), Vector3(0, 0.38, 0), Vector3(0.14, 0.3, 0.14), Vector3.ZERO, "glow", false)
				light.light_color = Color(0.5, 0.75, 1.0)
				light.light_energy = 1.8
			"gildenkarte":
				_part(find, m_box, Color(0.93, 0.86, 0.68), Vector3(0, 0.01, 0), Vector3(0.42, 0.01, 0.32), Vector3(0, 0.2, 0))
				_part(find, m_cyl, Color(0.85, 0.75, 0.55), Vector3(-0.21, 0.03, 0), Vector3(0.05, 0.34, 0.05), Vector3(PI / 2, 0.2, 0))
				_part(find, m_box, Color(0.85, 0.25, 0.25), Vector3(0.06, 0.016, 0.04), Vector3(0.06, 0.005, 0.06), Vector3(0, 0.98, 0))
		_collider(center + Vector3(0, 0.6, 0), Vector3(0.8, 1.2, 0.8), "collect:" + letter, 1, find).position = Vector3(0, -0.35, 0)
		collect_nodes[letter] = find


## Torches along the walls of every room, at least TORCH_SPACING apart.
func _place_torches() -> void:
	for letter in D.ROOM_ORDER:
		var info: Dictionary = D.ROOMS[letter]
		var h: float = info["h"]
		var cells: Array = rooms[letter]["cells"].duplicate()
		cells.sort_custom(func(a: Vector2i, b: Vector2i): return a.y < b.y or (a.y == b.y and a.x < b.x))
		for c: Vector2i in cells:
			if _ch(c) != letter:
				continue
			for d: Vector2i in DIRS:
				if _ch(c + d) != " ":
					continue
				var p := _cell_center(c) + Vector3(d.x, 0, d.y) * 0.45
				p.y = 2.1 if h < 4.0 else 2.8
				var ok := not _is_blocked(p, 0.3)
				for tr in torches:
					if Vector2(p.x, p.z).distance_to(Vector2(tr["pos"].x, tr["pos"].z)) < TORCH_SPACING:
						ok = false
						break
				if ok:
					_add_torch(p, Vector3(-d.x, 0, -d.y), 9.0 if h > 4.0 else 7.0)


func _add_torch(p: Vector3, inward: Vector3, reach: float) -> void:
	var holder := Node3D.new()
	holder.position = p
	add_child(holder)
	_part(holder, m_cyl, Color(0.35, 0.22, 0.12), Vector3(0, -0.15, 0), Vector3(0.1, 0.4, 0.1))
	_part(holder, m_cyl, Color(0.55, 0.42, 0.25), Vector3(0, 0.04, 0), Vector3(0.16, 0.06, 0.16), Vector3.ZERO, "metal")
	_part(holder, m_sphere, Color(0.25, 0.12, 0.06), Vector3(0, 0.07, 0), Vector3(0.12, 0.06, 0.12))
	var flame := Node3D.new()
	flame.position = Vector3(0, 0.08, 0)
	holder.add_child(flame)
	_sprite(flame, Color(1.0, 0.45, 0.12), Color(1.0, 0.9, 0.55), 1, Vector3(0, 0.15, 0), Vector2(0.34, 0.42), 1.3, p.x * 3.1 + p.z)
	_sprite(holder, Color(1.0, 0.5, 0.2), Color(1.0, 0.7, 0.4), 0, Vector3(0, 0.25, 0) + inward * 0.05, Vector2(1.3, 1.3), 0.28)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.62, 0.3)
	light.omni_range = reach
	light.omni_attenuation = 1.2
	light.position = inward * 0.6 + Vector3(0, 0.2, 0)
	holder.add_child(light)
	torches.append({"light": light, "flame": flame, "seed": p.x * 1.7 + p.z, "pos": p, "energy": 1.8 if reach > 8.0 else 1.5})


func _spray_model(parent: Node3D, s: float) -> void:
	_part(parent, m_cyl, Color(0.45, 0.85, 0.75, 0.85), Vector3(0, 0, 0), Vector3(0.09, 0.16, 0.09) * s, Vector3.ZERO, "slime", false)
	_part(parent, m_box, Color(0.95, 0.95, 1.0), Vector3(0, 0.01, 0.046 * s), Vector3(0.06, 0.06, 0.005) * s, Vector3.ZERO, "", false)
	_part(parent, m_cyl, Color(0.95, 0.95, 0.98), Vector3(0, 0.1 * s, 0), Vector3(0.05, 0.05, 0.05) * s, Vector3.ZERO, "", false)
	_part(parent, m_box, Color(0.95, 0.4, 0.55), Vector3(0, 0.13 * s, -0.03 * s), Vector3(0.04, 0.035, 0.09) * s, Vector3.ZERO, "", false)
	_part(parent, m_box, Color(0.95, 0.4, 0.55), Vector3(0, 0.09 * s, -0.04 * s), Vector3(0.015, 0.05, 0.015) * s, Vector3(0.3, 0, 0), "", false)


## Greifzange: a purple grip with two metal arms pointing forward (-z). In the hand the arms open and close.
func _tongs_model(parent: Node3D, s: float, animated: bool) -> void:
	_part(parent, m_cyl, Color(0.55, 0.3, 0.7), Vector3(0, 0, 0.02 * s), Vector3(0.045, 0.12, 0.045) * s, Vector3(PI / 2, 0, 0), "", false)
	for side in [-1.0, 1.0]:
		var a := Node3D.new()
		a.set_meta("side", side)
		parent.add_child(a)
		_part(a, m_box, Color(0.8, 0.8, 0.86), Vector3(side * 0.015 * s, 0, -0.2 * s), Vector3(0.012, 0.02, 0.4) * s, Vector3.ZERO, "metal", false)
		_part(a, m_box, Color(0.95, 0.4, 0.55), Vector3(side * 0.012 * s, 0, -0.4 * s), Vector3(0.02, 0.035, 0.05) * s, Vector3.ZERO, "", false)
		if animated:
			tong_arms.append(a)
		else:
			a.rotation.y = side * 0.1


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.collision_mask = 1
	player.position = start_pos
	yaw = start_yaw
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
	camera.far = 45.0
	player.add_child(camera)
	# Ysabael's arm: dark witch sleeve with a golden cuff, coming from the lower right of the view.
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
	var tongs := Node3D.new()
	tongs.position = Vector3(0, 0.0, -0.02)
	hand.add_child(tongs)
	_tongs_model(tongs, 1.0, true)
	tool_models["tongs"] = tongs
	for k in tool_models:
		tool_models[k].visible = false


func _build_effects() -> void:
	# Small aim circle where the crosshair meets floor or wall (radius = tool radius)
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
	mmi.custom_aabb = AABB(Vector3(-35, -5, -60), Vector3(75, 20, 75))
	add_child(mmi)
	# Glittering dust motes floating in the torch light around Ysabael
	var dust := CPUParticles3D.new()
	dust.amount = 90
	dust.lifetime = 7.0
	dust.preprocess = 7.0
	dust.local_coords = false
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(7, 1.4, 7)
	dust.position = Vector3(0, 1.6, 0)
	dust.direction = Vector3(0, 1, 0)
	dust.spread = 180.0
	dust.gravity = Vector3(0, 0.015, 0)
	dust.initial_velocity_min = 0.02
	dust.initial_velocity_max = 0.12
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.2
	var curve := Curve.new()
	curve.add_point(Vector2(0, 0))
	curve.add_point(Vector2(0.2, 1))
	curve.add_point(Vector2(0.8, 1))
	curve.add_point(Vector2(1, 0))
	dust.scale_amount_curve = curve
	var dq := QuadMesh.new()
	dq.size = Vector2(0.035, 0.035)
	dust.mesh = dq
	var dm := ShaderMaterial.new()
	dm.shader = GlowShader
	dm.set_shader_parameter("color", Color(1.0, 0.8, 0.55))
	dm.set_shader_parameter("core", Color(1.0, 0.95, 0.8))
	dm.set_shader_parameter("strength", 0.9)
	dust.material_override = dm
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	player.add_child(dust)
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


# ---------------------------------------------------------------- Lumina in person

func _menu_open() -> bool:
	return shelf_panel.visible or talk_panel.visible or hero_book.visible


## Goddess Lumina: floats next to her seal in the base camp. Walk up to her and press E to talk.
func _build_lumina() -> void:
	lumina = Node3D.new()
	lumina.position = LUMINA_HOME
	lumina.rotation.y = PI
	add_child(lumina)
	lumina_body = LuminaModel.new()
	lumina.add_child(lumina_body)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.92, 0.75)
	light.light_energy = 0.7
	light.omni_range = 3.5
	light.position = Vector3(0, 0.5, 0.9)
	lumina.add_child(light)
	lumina_name = Label3D.new()
	lumina_name.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lumina_name.position = Vector3(0, 2.6, 0)
	lumina_name.font_size = 36
	lumina_name.outline_size = 10
	lumina_name.pixel_size = 0.004
	lumina_name.modulate = Color(1.0, 0.92, 0.6)
	lumina_name.outline_modulate = Color(0.15, 0.08, 0.2)
	lumina_name.text = "Göttin Lumina"
	lumina.add_child(lumina_name)
	# Layer 2: the crosshair finds her, but Ysabael can't get stuck on her.
	_collider(Vector3(0, 1.1, 0), Vector3(0.9, 2.2, 0.9), "lumina", 2, lumina)
	blocked.append(Vector3(LUMINA_HOME.x, LUMINA_HOME.z, 1.0))


func _update_lumina(delta: float) -> void:
	var to := player.position - lumina.position
	to.y = 0
	if to.length() < 9.0:
		lumina.rotation.y = lerp_angle(lumina.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 3.0))
	lumina_name.visible = to.length() < 9.0
	if rng.randf() < delta * 3.0:
		_spark(lumina.position + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 2.0), rng.randf_range(-0.5, 0.5)), Color(1.0, 0.9, 0.6))
	if lumina_away > 0.0 and not talk_panel.visible and not hero_book.visible:
		lumina_away -= delta
		if lumina_away <= 0.0:
			_lumina_teleport(LUMINA_HOME, 0.0)


## Lumina vanishes in sparkles and appears somewhere else. stay > 0: she goes home after that many seconds.
func _lumina_teleport(to: Vector3, stay: float) -> void:
	for i in 24:
		_spark(lumina.position + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 2.2), rng.randf_range(-0.5, 0.5)), Color(1.0, 0.9, 0.6))
	lumina.position = to
	lumina_away = stay
	lumina.scale = Vector3(0.05, 0.05, 0.05)
	create_tween().tween_property(lumina, "scale", Vector3.ONE, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	_poof(to + Vector3(0, 1.0, 0), Color(1.0, 0.92, 0.65), 20)


## She comes to the sealed door herself and opens it.
func _lumina_visit_gate(n: int) -> void:
	var cells: Array = gate_cells[n]
	var center := Vector3.ZERO
	var xs := {}
	for c: Vector2i in cells:
		center += _cell_center(c)
		xs[c.x] = true
	center /= cells.size()
	var normal := Vector3(0, 0, 1) if xs.size() > 1 else Vector3(1, 0, 0)
	if (player.position - center).dot(normal) < 0:
		normal = -normal
	var side := Vector3(normal.z, 0, -normal.x)
	var spot := center + normal * 1.4 + side * 0.9
	if not cell_room.has(_to_cell(spot)):
		spot = center + normal * 1.4
	_lumina_teleport(spot, 9.0)


## She pops up next to Ysabael to celebrate.
func _lumina_visit_player() -> void:
	var fwd := Vector3(-sin(yaw), 0, -cos(yaw))
	for d in [Vector3(fwd.z, 0, -fwd.x), Vector3(-fwd.z, 0, fwd.x), fwd]:
		var spot: Vector3 = player.position + fwd * 1.8 + d * 0.6
		if cell_room.has(_to_cell(spot)) and _ch(_to_cell(spot)) != "o":
			_lumina_teleport(spot, 12.0)
			return


func _build_talk_ui() -> void:
	talk_panel = PanelContainer.new()
	var sb := _panel_style(Color(1, 0.98, 1, 0.96), 18)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	sb.border_color = Color(1.0, 0.82, 0.4)
	sb.set_border_width_all(3)
	talk_panel.add_theme_stylebox_override("panel", sb)
	talk_panel.position = Vector2(330, 150)
	talk_panel.custom_minimum_size = Vector2(620, 0)
	talk_panel.visible = false
	# long answers grow the panel, so keep it centered and every button on the screen
	talk_panel.resized.connect(func(): talk_panel.position.y = clampf((720.0 - talk_panel.size.y) / 2.0, 12.0, 150.0))
	ui.add_child(talk_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	talk_panel.add_child(v)
	talk_title = Label.new()
	talk_title.text = "Göttin Lumina"
	talk_title.add_theme_font_size_override("font_size", 22)
	talk_title.add_theme_color_override("font_color", Color(0.7, 0.5, 0.1))
	v.add_child(talk_title)
	talk_text = Label.new()
	talk_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	talk_text.custom_minimum_size = Vector2(576, 0)
	talk_text.add_theme_color_override("font_color", Color(0.25, 0.18, 0.32))
	talk_text.add_theme_font_size_override("font_size", 17)
	v.add_child(talk_text)
	talk_box = VBoxContainer.new()
	talk_box.add_theme_constant_override("separation", 6)
	v.add_child(talk_box)

	hero_banner = Label.new()
	_outlined(hero_banner, 18, Color(1.0, 0.62, 0.55))
	hero_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hero_banner.position = Vector2(240, 590)
	hero_banner.size = Vector2(800, 26)
	hero_banner.visible = false
	ui.add_child(hero_banner)
	ui.move_child(hero_banner, 0)  # behind the talk panel

	hero_book = HeroBook.new()
	hero_book.closed.connect(_hero_book_closed)
	ui.add_child(hero_book)


func _open_talk() -> void:
	bubble.visible = false
	set_mouse_look(false)
	talk_panel.visible = true
	var hello := [
		"Ysabael! Schön, dass du vorbeischaust. Was gibt's?",
		"Na, meine Lieblingshexe? Brauchst du was?",
		"Oh, Besuch! Ich hab gerade mein Siegel poliert. Was kann ich für dich tun?",
	]
	if not hero.is_empty():
		_talk(hero["data"]["name"] + " ist gerade im Dungeon! Keine Sorge, uns sieht er nicht. Ein Held sieht nur Monster, Schätze und sich selbst.".replace("er nicht", "sie nicht" if hero["data"]["id"] == "ruestella" else "er nicht"))
	elif all_clean:
		_talk("Alles glänzt, Ysabael! Die Monster sind zurück und König Wabbel macht Liegestütze. Soll ich den nächsten Helden reinlassen?")
	else:
		_talk(hello[rng.randi() % hello.size()])


func _close_talk() -> void:
	talk_panel.visible = false
	set_mouse_look(true)


## Lumina hands over her book. Closing it leads back to the talk.
func _open_hero_book() -> void:
	talk_panel.visible = false
	hero_book.open(run)


func _hero_book_closed() -> void:
	talk_panel.visible = true
	_talk("Na, wer ist dein Lieblingsheld? Also, vom Aussehen her. Vom Dreck her mag ich keinen.")


## Shows Lumina's answer and the things Ysabael can ask next.
func _talk(text: String) -> void:
	talk_text.text = text
	for c in talk_box.get_children():
		talk_box.remove_child(c)
		c.queue_free()
	var add := func(label: String, cb: Callable, enabled: bool) -> void:
		var btn := Button.new()
		btn.text = "  " + label
		btn.focus_mode = Control.FOCUS_NONE
		btn.custom_minimum_size = Vector2(576, 36)
		btn.add_theme_font_size_override("font_size", 16)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.disabled = not enabled
		btn.pressed.connect(cb)
		talk_box.add_child(btn)
	add.call("Wie sauber ist der Dungeon?", func(): _talk(_talk_status()), true)
	add.call("Wer ist da gerade durchgerannt?" if hero.is_empty() else "Wer ist das da im Dungeon?", func(): _talk(_talk_heroes()), true)
	add.call("Zeig mir das Heldenbuch!", _open_hero_book, true)
	add.call("Erzähl mal was!", func():
		_talk(D.GOSSIP[gossip_next % D.GOSSIP.size()])
		gossip_next += 1, true)
	if not hero.is_empty():
		add.call("Nächsten Helden reinlassen  (erst wenn %s durch ist)" % hero["data"]["name"], func(): pass, false)
	elif all_clean:
		add.call("Lass den nächsten Helden rein!", func():
			_close_talk()
			_next_hero(), true)
	else:
		add.call("Nächsten Helden reinlassen  (erst wenn alles glänzt)", func(): pass, false)
	add.call("Bis später!", _close_talk, true)
	talk_panel.size = Vector2.ZERO
	talk_panel.reset_size()


func _talk_status() -> String:
	var lines: Array = []
	var opened := D.SECTIONS.keys().filter(func(n): return section_open(n)).size()
	var seal := _next_seal()
	if seal.is_empty():
		lines.append("Alle Siegel sind offen.")
	else:
		lines.append("%d von %d Abschnitten sind offen." % [opened, D.SECTIONS.size()])
		lines.append("Nächstes Siegel (%s): %s." % [" und ".join(seal["opens"].map(func(n): return D.SECTIONS[n]["name"])), ", ".join(_seal_parts(seal))])
	var dirty: Array = []
	for letter in D.ROOM_ORDER:
		if rooms[letter]["visited"] and room_left(letter) > 0:
			dirty.append("%s (%d)" % [D.ROOMS[letter]["name"], room_left(letter)])
	var text := "\n".join(lines)
	if all_clean:
		text += "\n\nAlles blitzblank! Mein Siegel strahlt wie neu."
	elif not dirty.is_empty():
		text += "\n\nNoch Flecken in: " + ", ".join(dirty) + "."
	if not hero.is_empty():
		text += "\n\nUnd gerade macht %s alles wieder dreckig..." % hero["data"]["name"]
	return text


func _talk_heroes() -> String:
	var h := _hero_for_run(run)
	var text: String = ("Gerade drin: " if not hero.is_empty() else "Zuletzt hier: ") + h["bio"]
	var nxt := _hero_for_run(run + 1)
	text += "\n\nAls Nächstes auf der Liste: %s, %s." % [nxt["name"], nxt["title"]]
	return text


# ---------------------------------------------------------------- heroes storming through

func _hero_for_run(r: int) -> Dictionary:
	return D.HEROES[(maxi(1, r) - 1) % D.HEROES.size()]


## The circle in the base camp where the heroes get summoned (Truck-kun sends them, Lumina just catches them).
func _build_summon_circle() -> void:
	summon_ring = Node3D.new()
	summon_ring.position = SUMMON_POS + Vector3(0, 0.02, 0)
	add_child(summon_ring)
	_part(summon_ring, m_torus, Color(0.75, 0.55, 1.0, 0.85), Vector3.ZERO, Vector3(1.2, 0.05, 1.2), Vector3.ZERO, "glow", false)
	_part(summon_ring, m_torus, Color(0.75, 0.55, 1.0, 0.7), Vector3.ZERO, Vector3(0.85, 0.05, 0.85), Vector3.ZERO, "glow", false)
	for i in 3:
		_part(summon_ring, m_box, Color(0.75, 0.55, 1.0, 0.7), Vector3.ZERO, Vector3(1.9, 0.01, 0.04), Vector3(0, i * PI / 3.0, 0), "glow", false)
	summon_light = OmniLight3D.new()
	summon_light.light_color = Color(0.75, 0.55, 1.0)
	summon_light.light_energy = 0.0
	summon_light.omni_range = 6.0
	summon_light.position = SUMMON_POS + Vector3(0, 1.5, 0)
	add_child(summon_light)
	_sign(SUMMON_POS + Vector3(0, 0.05, 1.45), "Helden-Ankunft", Vector3(-PI / 2, 0, 0), Color(0.85, 0.7, 1.0))
	blocked.append(Vector3(SUMMON_POS.x, SUMMON_POS.z, 1.3))


func _hero_walkable(c: Vector2i) -> bool:
	if not cell_room.has(c):
		return false
	var ch := _ch(c)
	return ch != "o" and ch != "S" and not D.ROOMS[cell_room[c]].get("secret", false)


## Shortest way over the map cells (8 directions, no cutting corners at walls).
func _hero_bfs(from: Vector2i, to: Vector2i, walk := Callable()) -> Array:
	if not walk.is_valid():
		walk = _hero_walkable
	var prev := {from: from}
	var queue: Array = [from]
	var head := 0
	while head < queue.size():
		var c: Vector2i = queue[head]
		head += 1
		if c == to:
			break
		for d: Vector2i in DIRS8:
			var n := c + d
			if prev.has(n) or not walk.call(n):
				continue
			if d.x != 0 and d.y != 0 and not (walk.call(c + Vector2i(d.x, 0)) and walk.call(c + Vector2i(0, d.y))):
				continue
			prev[n] = c
			queue.append(n)
	if not prev.has(to):
		return []
	var path: Array = [to]
	while path[0] != from:
		path.push_front(prev[path[0]])
	return path


func _nearest_walkable(p: Vector3) -> Vector2i:
	var c := _to_cell(p)
	for r in 6:
		for dz in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if _hero_walkable(c + Vector2i(dx, dz)):
					return c + Vector2i(dx, dz)
	return c


func _hero_route() -> Array:
	var points: Array = []
	var at := _nearest_walkable(SUMMON_POS)
	var goals: Array = []
	for letter in HERO_ROUTE:
		goals.append(_nearest_walkable(boss.position + Vector3(-2.6, 0, 0)) if letter == "X" else _nearest_walkable(_room_center(letter)))
	for g: Vector2i in goals:
		var cells := _hero_bfs(at, g)
		for i in range(1, cells.size()):
			points.append(_cell_center(cells[i]) + Vector3(rng.randf_range(-0.15, 0.15), 0, rng.randf_range(-0.15, 0.15)))
		at = g
	return points


## A hero, built from simple shapes like everything else. Faces +z.
func _build_hero_model(id: String) -> Dictionary:
	var node := Node3D.new()
	add_child(node)
	var body := Node3D.new()
	node.add_child(body)
	var m := {"node": node, "body": body, "legs": [], "arms": [], "armor": [], "extra": null, "slime": false}
	var skin := Color(1.0, 0.86, 0.75)
	if id == "schlabbert":
		m["slime"] = true
		_part(body, m_sphere, Color(0.35, 0.6, 1.0, 0.88), Vector3(0, 0.38, 0), Vector3(0.85, 0.72, 0.85), Vector3.ZERO, "slime", false)
		_part(body, m_sphere, Color(0.9, 0.95, 1.0, 0.7), Vector3(-0.18, 0.6, 0.18), Vector3(0.18, 0.1, 0.12), Vector3.ZERO, "glow", false)
		for sx in [-0.14, 0.14]:
			_part(body, m_sphere, Color(0.08, 0.06, 0.12), Vector3(sx, 0.48, 0.36), Vector3(0.1, 0.14, 0.06), Vector3.ZERO, "", false)
			_part(body, m_sphere, Color(1, 1, 1), Vector3(sx + 0.02, 0.52, 0.39), Vector3(0.04, 0.04, 0.02), Vector3.ZERO, "glow", false)
		_part(body, m_box, Color(0.9, 0.35, 0.45), Vector3(0, 0.36, 0.41), Vector3(0.12, 0.03, 0.02))
		# a tiny sword
		_part(body, m_box, Color(0.85, 0.85, 0.9), Vector3(0.45, 0.45, 0.1), Vector3(0.04, 0.4, 0.07), Vector3(0, 0, -0.5), "metal")
		_part(body, m_box, Color(0.85, 0.65, 0.3), Vector3(0.38, 0.3, 0.1), Vector3(0.16, 0.04, 0.06), Vector3(0, 0, -0.5))
		return m
	var hair := Color(0.85, 0.15, 0.12)
	var top := Color(0.8, 0.8, 0.86)
	var bottom := Color(0.2, 0.28, 0.65)
	var blade := Color(0.85, 0.87, 0.92)
	var blade_flag := "metal"
	if id == "haruto":
		hair = Color(0.08, 0.07, 0.1)
		top = Color(0.12, 0.11, 0.15)
		bottom = Color(0.18, 0.17, 0.22)
		blade = Color(0.45, 0.85, 1.0)
		blade_flag = "glow"
	elif id == "nudoruto":
		hair = Color(1.0, 0.85, 0.25)
		top = Color(1.0, 0.5, 0.12)
		bottom = Color(1.0, 0.5, 0.12)
	elif id == "sasuro":
		hair = Color(0.1, 0.1, 0.18)
		top = Color(0.3, 0.22, 0.42)
		bottom = Color(0.15, 0.13, 0.22)
		blade = Color(0.7, 0.6, 1.0)
		blade_flag = "glow"
	elif id == "erdbeero":
		hair = Color(1.0, 0.55, 0.15)
		top = Color(0.1, 0.09, 0.1)
		bottom = Color(0.1, 0.09, 0.1)
		blade = Color(0.15, 0.14, 0.16)
	elif id == "inuboro":
		hair = Color(0.95, 0.95, 0.97)
		top = Color(0.8, 0.15, 0.15)
		bottom = Color(0.8, 0.15, 0.15)
		blade = Color(0.78, 0.5, 0.24)
	var long_hair := id == "ruestella" or id == "inuboro"
	# legs (pivot at the hip)
	for sx in [-0.11, 0.11]:
		var leg := Node3D.new()
		leg.position = Vector3(sx, 0.85, 0)
		body.add_child(leg)
		var lp := _part(leg, m_box, top if id == "ruestella" else bottom, Vector3(0, -0.42, 0), Vector3(0.15, 0.84, 0.17), Vector3.ZERO, "metal" if id == "ruestella" else "")
		if id == "ruestella":
			m["armor"].append(lp)
		_part(leg, m_box, Color(0.25, 0.17, 0.12), Vector3(0, -0.8, 0.04), Vector3(0.16, 0.1, 0.24))
		m["legs"].append(leg)
	# torso
	if id == "ruestella":
		_part(body, m_cyl, bottom, Vector3(0, 0.88, 0), Vector3(0.5, 0.26, 0.4))
		m["armor"].append(_part(body, m_box, top, Vector3(0, 1.17, 0), Vector3(0.42, 0.5, 0.28), Vector3.ZERO, "metal"))
		for sx in [-0.26, 0.26]:
			m["armor"].append(_part(body, m_sphere, top, Vector3(sx, 1.38, 0), Vector3(0.22, 0.16, 0.24), Vector3.ZERO, "metal"))
	else:
		_part(body, m_box, top, Vector3(0, 1.15, 0), Vector3(0.42, 0.56, 0.26))
		_part(body, m_box, top, Vector3(0, 0.78, -0.08), Vector3(0.44, 0.5, 0.08), Vector3(0.12, 0, 0))  # coat tail
		_part(body, m_box, Color(0.7, 0.7, 0.75), Vector3(0, 1.3, 0.135), Vector3(0.12, 0.2, 0.01))
	# arms (pivot at the shoulder); the right one holds the sword
	for sx in [-0.28, 0.28]:
		var arm_n := Node3D.new()
		arm_n.position = Vector3(sx, 1.36, 0)
		body.add_child(arm_n)
		var ap := _part(arm_n, m_box, top, Vector3(0, -0.28, 0), Vector3(0.12, 0.56, 0.14), Vector3.ZERO, "metal" if id == "ruestella" else "")
		if id == "ruestella":
			m["armor"].append(ap)
		_part(arm_n, m_sphere, skin, Vector3(0, -0.6, 0), Vector3(0.1, 0.1, 0.1))
		if sx > 0:
			_part(arm_n, m_box, Color(0.5, 0.35, 0.2), Vector3(0, -0.62, 0.08), Vector3(0.05, 0.05, 0.2))
			_part(arm_n, m_box, Color(0.95, 0.8, 0.35), Vector3(0, -0.62, 0.17), Vector3(0.2, 0.04, 0.04), Vector3.ZERO, "metal")
			if id == "erdbeero":  # a cleaver that is far too big
				_part(arm_n, m_box, blade, Vector3(0, -0.62, 0.85), Vector3(0.04, 0.26, 1.35), Vector3.ZERO, "metal")
				_part(arm_n, m_box, Color(0.85, 0.85, 0.9), Vector3(0, -0.5, 0.85), Vector3(0.042, 0.03, 1.35), Vector3.ZERO, "metal")
			elif id == "inuboro":  # a curved wooden sword that somebody has been chewing on
				# pieces along the blade: distance from the hand, height, width (the narrow ones are the bites)
				for p in [[0.28, -0.62, 0.12], [0.44, -0.61, 0.15], [0.55, -0.635, 0.09], [0.67, -0.585, 0.18], [0.82, -0.55, 0.19], [0.93, -0.555, 0.1], [1.04, -0.48, 0.17]]:
					_part(arm_n, m_box, blade, Vector3(0, p[1], p[0]), Vector3(0.05, p[2], 0.19), Vector3(-0.22 * p[0], 0, 0))
				_part(arm_n, m_cone, blade, Vector3(0, -0.42, 1.2), Vector3(0.15, 0.2, 0.05), Vector3(PI / 2 - 0.35, 0, 0))
			elif id == "nudoruto":  # just a little throwing knife
				_part(arm_n, m_cone, Color(0.4, 0.4, 0.45), Vector3(0, -0.62, 0.3), Vector3(0.06, 0.25, 0.03), Vector3(PI / 2, 0, 0), "metal")
			else:
				_part(arm_n, m_box, blade, Vector3(0, -0.62, 0.62), Vector3(0.025, 0.07, 0.85), Vector3.ZERO, blade_flag)
		m["arms"].append(arm_n)
	# head and hair
	_part(body, m_sphere, skin, Vector3(0, 1.66, 0.01), Vector3(0.28, 0.3, 0.27))
	for sx in [-0.06, 0.06]:
		_part(body, m_sphere, Color(0.12, 0.08, 0.1), Vector3(sx, 1.67, 0.13), Vector3(0.04, 0.055, 0.02), Vector3.ZERO, "", false)
	if long_hair:
		_part(body, m_sphere, hair, Vector3(0, 1.74, -0.05), Vector3(0.31, 0.27, 0.3))
		_part(body, m_box, hair, Vector3(0, 1.79, 0.09), Vector3(0.24, 0.07, 0.1), Vector3(0.3, 0, 0))
		_part(body, m_sphere, hair, Vector3(0, 1.3, -0.13), Vector3(0.34, 0.85, 0.14))
		for sx in [-0.13, 0.13]:
			_part(body, m_sphere, hair, Vector3(sx, 1.58, 0.07), Vector3(0.08, 0.3, 0.08))
	else:
		_part(body, m_sphere, hair, Vector3(0, 1.74, -0.02), Vector3(0.31, 0.24, 0.31))
		for i in 6:
			var a := i * TAU / 6.0
			_part(body, m_cone, hair, Vector3(cos(a) * 0.1, 1.82, sin(a) * 0.1 - 0.02), Vector3(0.1, 0.2, 0.1), Vector3(sin(a) * 0.8, 0, -cos(a) * 0.8))
	if id == "inuboro":  # dog ears on top
		for sx in [-0.09, 0.09]:
			_part(body, m_cone, hair, Vector3(sx, 1.9, -0.02), Vector3(0.09, 0.14, 0.06))
			_part(body, m_cone, Color(1.0, 0.75, 0.75), Vector3(sx, 1.89, 0.005), Vector3(0.05, 0.09, 0.02))
	elif id == "nudoruto":  # long red scarf
		_part(body, m_torus, Color(0.85, 0.15, 0.2), Vector3(0, 1.48, 0), Vector3(0.18, 0.4, 0.16))
		_part(body, m_box, Color(0.85, 0.15, 0.2), Vector3(0.05, 1.2, -0.18), Vector3(0.1, 0.5, 0.03), Vector3(0.3, 0, 0.1))
	elif id == "sasuro":  # tied cloth belt
		_part(body, m_torus, Color(0.55, 0.45, 0.8), Vector3(0, 0.92, 0), Vector3(0.24, 0.4, 0.15))
	if id == "haruto":
		# Haruto's status window: pops up when he shouts "Status!"
		var win := Node3D.new()
		win.position = Vector3(0.75, 1.75, 0.2)
		win.visible = false
		node.add_child(win)
		_part(win, m_box, Color(0.3, 0.6, 1.0, 0.55), Vector3.ZERO, Vector3(0.9, 0.6, 0.02), Vector3.ZERO, "glow", false)
		var wl := Label3D.new()
		wl.text = "STATUS\nLevel: 999\nHP: ∞   MP: ∞\nSkill: Übertreiben"
		wl.font_size = 32
		wl.pixel_size = 0.0035
		wl.position = Vector3(0, 0, 0.02)
		wl.modulate = Color(0.9, 0.97, 1.0)
		win.add_child(wl)
		m["extra"] = win
	return m


func _start_hero_run() -> void:
	if not hero.is_empty():
		return
	var h := _hero_for_run(run)
	var m := _build_hero_model(h["id"])
	var node: Node3D = m["node"]
	node.position = SUMMON_POS
	node.rotation.y = PI
	var say := Label3D.new()
	say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	say.position = Vector3(0, 2.25 if not m["slime"] else 1.2, 0)
	say.font_size = 40
	say.outline_size = 12
	say.pixel_size = 0.0045
	say.modulate = Color(1.0, 0.75, 0.7)
	say.outline_modulate = Color(0.15, 0.05, 0.08)
	say.width = 520
	say.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	node.add_child(say)
	hero = m
	hero["data"] = h
	hero["path"] = _hero_route()
	hero["i"] = 0
	hero["room"] = "B"
	hero["state"] = "arrive"
	hero["wait"] = 1.4
	hero["say"] = say
	hero["say_time"] = 0.0
	hero["quip_cd"] = 5.0
	hero["notice_cd"] = 0.0
	hero["phase"] = 0.0
	hero["fight"] = []
	hero["armor_set"] = 0
	hero["flashed"] = {}
	_hero_enter_room("B")  # the base camp monsters get it first
	# Every stain that is still there now appears only when the hero runs past it.
	for s in stains:
		if not s["done"]:
			s["pending"] = true
			s["root"].visible = false
	_redraw_map()
	# Summoning: light, sparkles, the hero drops in.
	summon_light.light_energy = 3.0
	create_tween().tween_property(summon_light, "light_energy", 0.0, 2.5)
	for i in 40:
		_spark(SUMMON_POS + Vector3(rng.randf_range(-1.0, 1.0), rng.randf_range(0, 2.5), rng.randf_range(-1.0, 1.0)), Color(0.8, 0.6, 1.0))
	m["body"].position.y = 2.5
	create_tween().tween_property(m["body"], "position:y", 0.0, 0.6).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	_float_text(SUMMON_POS + Vector3(0, 2.6, 0), "Ein Held erscheint!", Color(0.85, 0.7, 1.0), 1.5)
	_say(h["enter"] + " Keine Angst, uns Dungeon-Personal sehen Helden nicht. Lauf ruhig hinterher und schau zu (roter Punkt auf der Karte).", 9.0)


func _hero_say(text: String, duration := 2.8) -> void:
	hero["say"].text = text
	hero["say_time"] = duration


func _reveal(s: Dictionary) -> void:
	s["pending"] = false
	s["root"].visible = player.position.distance_to(s["center"]) < DRAW_DIST
	for b in s["blobs"]:
		b["grow"] = 0.0
	if s["kind"] != "loot":
		_poof(s["center"] + Vector3(0, 0.1, 0), _stain_color(s), 4)


## A brand new dungeon before the very first hero: every monster at home, the boss on his feet,
## no dirt anywhere. Rüstella's run makes the mess.
func _prepare_first_run() -> void:
	for letter in D.ROOM_ORDER:
		for m in D.ROOMS[letter]["monsters"]:
			for i in m[1]:
				_spawn_monster(m[0], letter, false)
	_boss_stand_up(false)
	for s in stains:
		if not s["done"]:
			s["pending"] = true
			s["root"].visible = false
	for n: Node3D in camp_mess:
		n.visible = false


func _show_camp_mess() -> void:
	for n: Node3D in camp_mess:
		if not n.visible:
			n.visible = true
			_poof(n.global_position, Color(0.8, 0.8, 0.85), 6)


func _reveal_room(letter: String) -> void:
	for s in stains:
		if s.get("pending", false) and (letter == "" or s["room"] == letter):
			_reveal(s)
	if letter == "B":
		_show_camp_mess()


func _update_hero(delta: float) -> void:
	if hero.is_empty():
		return
	var node: Node3D = hero["node"]
	var body: Node3D = hero["body"]
	var h: Dictionary = hero["data"]
	var moving := false
	hero["say_time"] -= delta
	hero["say"].visible = hero["say_time"] > 0.0
	hero["quip_cd"] -= delta
	hero["notice_cd"] -= delta
	match hero["state"]:
		"arrive", "pause":
			hero["wait"] -= delta
			if hero["wait"] <= 0.0:
				hero["state"] = "fight" if not hero["fight"].is_empty() else "run"
				if hero["i"] == 0:
					_hero_say(h["quips"][0])
					_hero_quip_effect(h["quips"][0])
		"run":
			var path: Array = hero["path"]
			if hero["i"] >= path.size():
				hero["state"] = "boss"
				hero["wait"] = 1.2
			else:
				var target: Vector3 = path[hero["i"]]
				var to := target - node.position
				to.y = 0
				var step: float = h["speed"] * delta
				if to.length() <= step + 0.05:
					node.position = target
					hero["i"] += 1
				else:
					node.position += to.normalized() * step
				if to.length() > 0.01:
					node.rotation.y = lerp_angle(node.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 10.0))
				moving = true
		"fight":
			hero["wait"] -= delta
			if hero["wait"] <= 0.0:
				var list: Array = hero["fight"]
				if list.is_empty():
					hero["state"] = "run"
				else:
					_hero_strike(list.pop_front())
					hero["wait"] = 0.55
		"boss":
			hero["wait"] -= delta
			var to_boss := boss.position - node.position
			node.rotation.y = lerp_angle(node.rotation.y, atan2(to_boss.x, to_boss.z), minf(1.0, delta * 8.0))
			if hero["wait"] <= 0.0:
				_hero_swing()
				if boss_up:
					_boss_knock_out()
					var tw := create_tween()
					tw.tween_property(boss_body, "scale", Vector3(1.3, 0.2, 1.3), 0.12)
					tw.tween_property(boss_body, "scale", Vector3(1.15, 0.38, 1.15), 0.3)
				_poof(boss.position + Vector3(0, 1.2, 0), Color(0.6, 1.0, 0.6), 30)
				_float_text(boss.position + Vector3(0, 3.0, 0), "999.999 SCHADEN! EIN SCHLAG!", Color(1.0, 0.5, 0.4), 2.0)
				_hero_say(h["boss"], 3.5)
				_reveal_room("X")
				hero["state"] = "leave"
				hero["wait"] = 3.6
		"leave":
			hero["wait"] -= delta
			if hero["wait"] <= 0.0:
				_end_hero_run()
				return
	# running animation
	hero["phase"] += delta * (h["speed"] * 2.6 if moving else 2.0)
	var ph: float = hero["phase"]
	if hero["slime"]:
		var hop := absf(sin(ph * 0.7))
		body.position.y = hop * (0.35 if moving else 0.04)
		body.scale = Vector3(1.0 + (1.0 - hop) * 0.15, 1.0 - (1.0 - hop) * 0.15, 1.0 + (1.0 - hop) * 0.15)
	else:
		var swing := sin(ph) * (0.7 if moving else 0.0)
		for i in hero["legs"].size():
			hero["legs"][i].rotation.x = swing * (1.0 if i == 0 else -1.0)
		if hero["arms"].size() == 2:
			hero["arms"][0].rotation.x = -swing * 0.8
			if not hero.has("swinging"):
				hero["arms"][1].rotation.x = lerpf(hero["arms"][1].rotation.x, -0.5 if moving else -0.2, minf(1.0, delta * 8.0))
		if moving and body.position.y < 0.3:
			body.position.y = absf(sin(ph)) * 0.06
	# where is the hero? new room: reveal the dirt of the old one, fight the monsters of the new one
	var c := _to_cell(node.position)
	var r: String = cell_room.get(c, hero["room"])
	if r != hero["room"]:
		_reveal_room(hero["room"])
		hero["room"] = r
		_hero_enter_room(r)
	for n in gates:
		if not gates[n]["open"] and not hero["flashed"].has(n) and gate_cells[n].has(c):
			hero["flashed"][n] = true
			var p: Vector3 = gates[n]["mesh"].global_position
			for i in 30:
				_spark(p + _gate_offset(n), Color(0.85, 0.6, 1.0))
	for s in stains:
		if s.get("pending", false) and Vector2(s["center"].x - node.position.x, s["center"].z - node.position.z).length() < HERO_REVEAL:
			_reveal(s)
	# quips, and noticing (not) Ysabael
	var d := Vector2(player.position.x - node.position.x, player.position.z - node.position.z).length()
	if d < 2.4 and hero["notice_cd"] <= 0.0 and hero["state"] == "run":
		hero["notice_cd"] = 12.0
		hero["quip_cd"] = maxf(hero["quip_cd"], 4.0)
		_hero_say(h["notice"][rng.randi() % h["notice"].size()], 3.2)
		_float_text(node.position + Vector3(0, 2.6 if not hero["slime"] else 1.6, 0), "?", Color(1.0, 0.9, 0.4), 2.0)
	elif hero["quip_cd"] <= 0.0 and hero["state"] == "run":
		hero["quip_cd"] = rng.randf_range(6.0, 10.0)
		var q: String = h["quips"][rng.randi() % h["quips"].size()]
		_hero_say(q)
		_hero_quip_effect(q)
	if hero["extra"] != null and hero["say_time"] <= 0.0:
		hero["extra"].visible = false


func _hero_quip_effect(q: String) -> void:
	var node: Node3D = hero["node"]
	if q.begins_with("Rüstungswechsel") or q.begins_with("Noch ein Rüstungswechsel"):
		var sets := [Color(0.8, 0.8, 0.86), Color(1.0, 0.8, 0.35), Color(0.22, 0.2, 0.25), Color(0.95, 0.55, 0.75)]
		hero["armor_set"] = (hero["armor_set"] + 1) % sets.size()
		for p: MeshInstance3D in hero["armor"]:
			p.material_override = _mat(sets[hero["armor_set"]], "metal")
		for i in 30:
			_spark(node.position + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.2, 2.0), rng.randf_range(-0.5, 0.5)), Color(1.0, 0.7, 0.9) if i % 2 == 0 else Color(1.0, 0.9, 0.5))
	elif q.begins_with("Status") and hero["extra"] != null:
		hero["extra"].visible = true
	elif q == "Ich bin viele!":
		# Nudoruto copies himself for a moment.
		for side in [-1.0, 1.0]:
			var c: Dictionary = _build_hero_model(hero["data"]["id"])
			var cn: Node3D = c["node"]
			cn.position = node.position
			cn.rotation.y = node.rotation.y
			var off: Vector3 = Vector3(cos(node.rotation.y), 0, -sin(node.rotation.y)) * side * 0.9
			var tw := create_tween()
			tw.tween_property(cn, "position", node.position + off, 0.25)
			tw.tween_interval(1.8)
			tw.tween_callback(func():
				_poof(cn.position + Vector3(0, 1.0, 0), Color(0.9, 0.9, 0.9), 12)
				cn.queue_free())
			_poof(node.position + off + Vector3(0, 1.0, 0), Color(0.9, 0.9, 0.9), 12)


func _hero_enter_room(r: String) -> void:
	for m in monsters:
		if m["room"] == r and not hero["fight"].has(m):
			hero["fight"].append(m)
	if not hero["fight"].is_empty() and hero["state"] == "run":
		hero["state"] = "fight"
		hero["wait"] = 0.25
		var line: String = hero["data"]["fight"][rng.randi() % hero["data"]["fight"].size()]
		_hero_say(line, 2.2)
		_hero_quip_effect(line)


func _hero_swing() -> void:
	if hero["arms"].size() < 2:
		var tw := create_tween()
		tw.tween_property(hero["body"], "scale", Vector3(1.3, 0.7, 1.3), 0.1)
		tw.tween_property(hero["body"], "scale", Vector3.ONE, 0.2)
		return
	var arm_n: Node3D = hero["arms"][1]
	hero["swinging"] = true
	var tw := create_tween()
	tw.tween_property(arm_n, "rotation:x", -2.4, 0.1)
	tw.tween_property(arm_n, "rotation:x", 0.6, 0.12)
	tw.tween_property(arm_n, "rotation:x", -0.4, 0.2)
	tw.tween_callback(func(): hero.erase("swinging"))


## The hero "defeats" a monster: it poofs away and moves back in once Ysabael cleans the room again.
func _hero_strike(m: Dictionary) -> void:
	if not monsters.has(m):
		return
	var node: Node3D = hero["node"]
	var to: Vector3 = m["node"].position - node.position
	node.rotation.y = atan2(to.x, to.z)
	_hero_swing()
	var p: Vector3 = m["node"].position + Vector3(0, 0.5 if m["kind"] != "bat" else 2.0, 0)
	_poof(p, Color(0.85, 0.7, 1.0), 16)
	for i in 10:
		_spark(p + Vector3(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.2, 0.4), rng.randf_range(-0.4, 0.4)), Color(1.0, 1.0, 0.8))
	# Heroes are hopelessly overpowered for this dungeon (very isekai).
	var dmg := ["9999 Schaden!", "ÜBERKILL!", "Mit dem kleinen Finger!", "Kritisch! (wie immer)", "Ein Schlag!"]
	_float_text(p + Vector3(0, 0.5, 0), dmg[rng.randi() % dmg.size()], Color(1.0, 0.6, 0.5), 1.1)
	m["node"].queue_free()
	monsters.erase(m)


func _end_hero_run() -> void:
	var node: Node3D = hero["node"]
	var h: Dictionary = hero["data"]
	# Quest done: a beam of light takes the hero back to the guild.
	for i in 40:
		_spark(node.position + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0, 3.0), rng.randf_range(-0.5, 0.5)), Color(1.0, 0.95, 0.7))
	_float_text(node.position + Vector3(0, 2.6, 0), "Quest abgeschlossen!", Color(1.0, 0.9, 0.5), 1.6)
	var tw := create_tween()
	tw.tween_property(node, "scale", Vector3(0.2, 3.0, 0.2), 0.35)
	tw.tween_callback(node.queue_free)
	hero = {}
	_reveal_room("")
	_show_camp_mess()
	# Monsters the hero somehow missed run away too: their rooms are a mess now.
	for m in monsters.duplicate():
		if room_left(m["room"]) > 0:
			_poof(m["node"].position + Vector3(0, 0.4, 0), Color(0.85, 0.7, 1.0), 8)
			m["node"].queue_free()
			monsters.erase(m)
	_redraw_map()
	_say(h["done"] + "\n\nJetzt bist du dran, Ysabael. Ran an den Dreck!", 9.0)
	_save()


# ---------------------------------------------------------------- Helm-Schleim, the helper

func helper_level() -> int:
	return 3 if upgrades["helm3"] else (2 if upgrades["helm2"] else 1)


## Cute little slime with Rüstella's dented helmet on his head. Faces +z.
func _build_helper_model(parent: Node3D) -> Dictionary:
	var body := Node3D.new()
	parent.add_child(body)
	var goo := _part(body, m_sphere, Color(0.45, 0.85, 0.95, 0.9), Vector3(0, 0.2, 0), Vector3(0.56, 0.42, 0.56), Vector3.ZERO, "slime", false)
	_part(body, m_sphere, Color(0.9, 1.0, 1.0, 0.75), Vector3(-0.12, 0.3, 0.14), Vector3(0.1, 0.06, 0.08), Vector3.ZERO, "glow", false)
	for sx in [-0.09, 0.09]:
		_part(body, m_sphere, Color(0.06, 0.05, 0.1), Vector3(sx, 0.24, 0.25), Vector3(0.08, 0.11, 0.04), Vector3.ZERO, "", false)
		_part(body, m_sphere, Color(1, 1, 1), Vector3(sx + 0.015, 0.27, 0.27), Vector3(0.03, 0.03, 0.02), Vector3.ZERO, "glow", false)
		_part(body, m_sphere, Color(1.0, 0.55, 0.65, 0.8), Vector3(sx * 1.9, 0.17, 0.23), Vector3(0.07, 0.035, 0.03), Vector3.ZERO, "glow", false)
	_part(body, m_box, Color(0.2, 0.1, 0.15), Vector3(0, 0.15, 0.27), Vector3(0.05, 0.015, 0.01), Vector3.ZERO, "", false)
	var helm := Node3D.new()
	helm.position = Vector3(0, 0.33, -0.02)
	body.add_child(helm)
	_helmet_model(helm)
	return {"body": body, "goo": goo, "helm": helm}


## Rüstella's helmet: much too big, a dent, a red plume.
func _helmet_model(n: Node3D) -> void:
	var steel := Color(0.78, 0.78, 0.84)
	_part(n, m_sphere, steel, Vector3(0, 0.02, 0), Vector3(0.5, 0.36, 0.52), Vector3.ZERO, "metal", false)
	_part(n, m_cyl, steel.darkened(0.1), Vector3(0, -0.1, 0), Vector3(0.54, 0.05, 0.56), Vector3.ZERO, "metal", false)
	_part(n, m_sphere, steel.darkened(0.35), Vector3(0.14, 0.1, 0.17), Vector3(0.1, 0.06, 0.04), Vector3(0, 0.6, 0), "", false)  # the dent
	_part(n, m_box, Color(0.85, 0.15, 0.2), Vector3(0, 0.22, -0.04), Vector3(0.05, 0.14, 0.34), Vector3(-0.3, 0, 0), "", false)
	_part(n, m_box, Color(0.95, 0.3, 0.3), Vector3(0, 0.3, -0.12), Vector3(0.04, 0.1, 0.2), Vector3(-0.5, 0, 0), "", false)


## Before he is found: the helmet lies next to the throne and wobbles now and then. Two eyes peek out.
func _build_helm_spot() -> void:
	helm_spot = Node3D.new()
	helm_spot.position = HELM_SPOT
	helm_spot.rotation.y = 0.5
	add_child(helm_spot)
	var helm := Node3D.new()
	helm.position = Vector3(0, 0.13, 0)
	helm_spot.add_child(helm)
	_helmet_model(helm)
	helm.scale = Vector3.ONE * 1.25
	var eyes := Node3D.new()
	eyes.position = Vector3(0, 0.035, 0.27)
	helm_spot.add_child(eyes)
	for sx in [-0.07, 0.07]:
		_part(eyes, m_sphere, Color(0.95, 1.0, 0.9), Vector3(sx, 0, 0), Vector3(0.05, 0.035, 0.03), Vector3.ZERO, "glow", false)
	helm_spot.set_meta("helm", helm)
	helm_spot.set_meta("eyes", eyes)
	_collider(HELM_SPOT + Vector3(0, 0.35, 0), Vector3(0.8, 0.7, 0.8), "helm", 2)
	blocked.append(Vector3(HELM_SPOT.x, HELM_SPOT.z, 0.9))


func _use_helm() -> void:
	if helper_found:
		return
	if not rooms["X"]["clean"]:
		_say(D.HELPER_SHY[rng.randi() % D.HELPER_SHY.size()], 5.0)
		_float_text(HELM_SPOT + Vector3(0, 0.9, 0), "?", Color(0.6, 1.0, 0.7), 1.4)
		helm_wobble = 0.0
		return
	_unlock_helper(true)


## He hops out of the helmet (putting it on his head) and from now on follows Ysabael.
func _unlock_helper(announce: bool) -> void:
	helper_found = true
	var start := HELM_SPOT
	if is_instance_valid(helm_spot):
		for c in get_children():
			if c is StaticBody3D and c.get_meta("use", "") == "helm":
				c.queue_free()
		helm_spot.queue_free()
	if not announce:
		# loading a game: he waits right behind Ysabael
		start = player.position + Vector3(sin(yaw), 0, cos(yaw)) * 1.2
		if not cell_room.has(_to_cell(start)):
			start = player.position
	var node := Node3D.new()
	node.position = start
	add_child(node)
	var m := _build_helper_model(node)
	var say := Label3D.new()
	say.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	say.position = Vector3(0, 0.95, 0)
	say.font_size = 32
	say.outline_size = 10
	say.pixel_size = 0.0035
	say.modulate = Color(0.75, 1.0, 0.85)
	say.outline_modulate = Color(0.05, 0.15, 0.1)
	say.visible = false
	node.add_child(say)
	helper = {"node": node, "body": m["body"], "helm": m["helm"], "say": say, "say_time": 0.0, "state": "follow",
		"path": [], "path_goal": Vector2i(-999, -999), "replan": 0.0, "look": 0.0, "target": {}, "drop": "",
		"phase": 0.0, "quip_cd": 8.0, "idle": 0.0, "hidden": 0.0}
	if announce:
		m["body"].scale = Vector3.ONE * 0.1
		var tw := create_tween()
		tw.tween_property(m["body"], "position:y", 0.8, 0.25).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(m["body"], "scale", Vector3.ONE, 0.3).set_trans(Tween.TRANS_BACK)
		tw.tween_property(m["body"], "position:y", 0.0, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
		for i in 26:
			_spark(start + Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.1, 1.2), rng.randf_range(-0.5, 0.5)), Color(0.6, 1.0, 0.85))
		_float_text(start + Vector3(0, 1.3, 0), "Helm-Schleim gefunden!", Color(0.6, 1.0, 0.75), 1.6)
		_helper_say("Blubb?!", 2.5)
		_say(D.HELPER_FOUND, 0.0)
		_save()


func _helper_say(text: String, duration := 2.4) -> void:
	helper["say"].text = text
	helper["say_time"] = duration


func _helper_walkable(c: Vector2i) -> bool:
	if not cell_room.has(c):
		return false
	var ch := _ch(c)
	if ch == "o":
		return false
	if ch == "S" and not secrets[cell_room[c]]["open"]:
		return false
	if gate_at.has(c) and not gates[gate_at[c]]["open"]:
		return false
	return true


## Moves the helper towards a spot over the map cells. true once he is there.
func _helper_walk(goal: Vector3, delta: float, near: float) -> bool:
	var node: Node3D = helper["node"]
	var to := goal - node.position
	to.y = 0
	if to.length() <= near:
		return true
	var gc := _to_cell(goal)
	helper["replan"] -= delta
	if gc != helper["path_goal"] or helper["replan"] <= 0.0:
		helper["path_goal"] = gc
		helper["replan"] = 0.7
		var from := _to_cell(node.position)
		if not _helper_walkable(from):
			from = _nearest_walkable(node.position)
		var cells := _hero_bfs(from, gc, _helper_walkable) if _helper_walkable(gc) else []
		var pts: Array = []
		for i in range(1, cells.size() - 1):
			pts.append(_cell_center(cells[i]))
		helper["path"] = pts
	var path: Array = helper["path"]
	# skip path points that are already behind him
	while not path.is_empty() and Vector2(path[0].x - node.position.x, path[0].z - node.position.z).length() < 0.45:
		path.pop_front()
	var next: Vector3 = goal if path.is_empty() else path[0]
	var dir := next - node.position
	dir.y = 0
	var step: float = HELPER_SPEED[helper_level()] * delta
	if dir.length() > 0.001:
		node.position += dir.normalized() * minf(step, dir.length())
		node.rotation.y = lerp_angle(node.rotation.y, atan2(dir.x, dir.z), minf(1.0, delta * 10.0))
	helper["moving"] = true
	return false


func _helper_find_stain() -> Dictionary:
	if tool == "":
		return {}
	var want: String = TOOLS[tool]["cleans"]
	if helper_bag_count > 0 and helper_bag_kind != want:
		return {}
	var node: Node3D = helper["node"]
	var best := {}
	var best_d := INF
	for s in stains:
		if s["done"] or s.get("pending", false) or s["kind"] != want or s["normal"].y < 0.5:
			continue
		var c: Vector3 = s["center"]
		if Vector2(c.x - player.position.x, c.z - player.position.z).length() > HELPER_RANGE:
			continue
		# leave the stain Ysabael is working on to her
		if aim_hit and clean_held and c.distance_to(aim_pos) < 0.9:
			continue
		var d := node.position.distance_to(c)
		if d < best_d:
			best_d = d
			best = s
	return best


## Nearest drop-off that takes what is in his bag.
func _helper_find_drop() -> String:
	var best := ""
	var best_d := INF
	for id in drop_pos:
		if not DROPS.has(id) or not DROPS[id]["accepts"].has(helper_bag_kind):
			continue
		var d := Vector2(helper["node"].position.x, helper["node"].position.z).distance_to(drop_pos[id])
		if d < best_d:
			best_d = d
			best = id
	return best


## When Ysabael delivers her bag and he carries the same kind of dirt, he hops over and delivers his too.
func _helper_copy_deliver(id: String) -> void:
	if helper.is_empty() or helper_bag_count == 0 or not DROPS[id]["accepts"].has(helper_bag_kind):
		return
	if helper["node"].position.distance_to(player.position) > 12.0:
		return
	helper["state"] = "deliver"
	helper["drop"] = id
	helper["target"] = {}


func _update_helper(delta: float) -> void:
	if helper.is_empty():
		_update_helm_spot(delta)
		return
	var node: Node3D = helper["node"]
	var body: Node3D = helper["body"]
	helper["moving"] = false
	helper["say_time"] -= delta
	helper["say"].visible = helper["say_time"] > 0.0
	helper["quip_cd"] -= delta
	var lvl := helper_level()
	# A hero nearby: hide in the helmet until they are gone.
	var hero_near: bool = not hero.is_empty() and hero["node"].position.distance_to(node.position) < 14.0
	if hero_near:
		if helper["state"] != "hide":
			helper["state"] = "hide"
			_helper_say(D.HELPER_HIDE[rng.randi() % D.HELPER_HIDE.size()], 2.0)
		body.scale = body.scale.lerp(Vector3(1.1, 0.35, 1.1), minf(1.0, delta * 8.0))
		body.position.y = 0.0
		return
	if helper["state"] == "hide":
		helper["state"] = "follow"
		_helper_say("Ist er weg? ...Blubb!", 2.0)
	# Lost? (Ysabael ran off far away): pop back next to her.
	if node.position.distance_to(player.position) > 40.0 and helper["state"] != "deliver":
		_poof(node.position + Vector3(0, 0.3, 0), Color(0.6, 1.0, 0.85), 10)
		node.position = player.position + Vector3(sin(yaw), 0, cos(yaw)) * 1.2
		if not cell_room.has(_to_cell(node.position)):
			node.position = player.position
		helper["path"] = []
		_poof(node.position + Vector3(0, 0.3, 0), Color(0.6, 1.0, 0.85), 10)
	var cap: int = HELPER_BAG[lvl]
	match helper["state"]:
		"follow":
			var behind := player.position + Vector3(sin(yaw), 0, cos(yaw)) * 1.3 + Vector3(cos(yaw), 0, -sin(yaw)) * 0.6
			if not cell_room.has(_to_cell(behind)):
				behind = player.position
			if node.position.distance_to(player.position) > 2.2:
				_helper_walk(behind, delta, 0.3)
			helper["look"] -= delta
			if helper["look"] <= 0.0:
				helper["look"] = 0.35
				if helper_bag_count >= cap:
					helper["state"] = "deliver"
					helper["drop"] = ""
					_helper_say(D.HELPER_DELIVER[rng.randi() % D.HELPER_DELIVER.size()])
				else:
					var s := _helper_find_stain()
					if not s.is_empty():
						helper["target"] = s
						helper["state"] = "work"
						helper["idle"] = 0.0
					elif helper_bag_count > 0:
						# nothing left to do with this kind (or Ysabael switched tools): bring the bag away
						helper["idle"] += 0.35
						if helper["idle"] > 6.0 or (tool != "" and TOOLS[tool]["cleans"] != helper_bag_kind):
							helper["state"] = "deliver"
							helper["drop"] = ""
							helper["idle"] = 0.0
		"work":
			var s: Dictionary = helper["target"]
			var want: String = TOOLS[tool]["cleans"] if tool != "" else ""
			if s.is_empty() or s["done"] or s["kind"] != want or Vector2(s["center"].x - player.position.x, s["center"].z - player.position.z).length() > HELPER_RANGE + 3.0:
				helper["state"] = "follow"
				helper["target"] = {}
			else:
				# work on the blob closest to him, one after the other
				var nearest := {}
				var nd := INF
				for b in s["blobs"]:
					var d := Vector2(b["pos"].x - node.position.x, b["pos"].z - node.position.z).length()
					if d < nd:
						nd = d
						nearest = b
				if nearest.is_empty():
					_helper_finish(s)
				elif _helper_walk(nearest["pos"], delta, 0.32 + nearest["r"]):
					var to: Vector3 = nearest["pos"] - node.position
					node.rotation.y = lerp_angle(node.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 10.0))
					nearest["hp"] -= HELPER_RATE[lvl] * delta
					nearest["hit"] = 0.12
					helper["working"] = true
					if rng.randf() < delta * 6.0:
						_spark(nearest["pos"] + Vector3(0, 0.08, 0), Color(0.8, 1.0, 0.95))
					if nearest["hp"] <= 0.0:
						s["blobs"].erase(nearest)
						if is_instance_valid(nearest["node"]):
							nearest["node"].queue_free()
						_poof(nearest["pos"] + Vector3(0, 0.05, 0), DIRT[s["kind"]]["color"], 4)
						if s["blobs"].is_empty():
							_helper_finish(s)
		"deliver":
			if helper_bag_count == 0:
				helper["state"] = "follow"
			else:
				if helper["drop"] == "" or not drop_pos.has(helper["drop"]):
					helper["drop"] = _helper_find_drop()
				var id: String = helper["drop"]
				if id == "":
					helper["state"] = "follow"
				else:
					var dp: Vector2 = drop_pos[id]
					if _helper_walk(Vector3(dp.x, 0, dp.y), delta, 1.4):
						_helper_deliver(id)
	# idle chatter
	if helper["quip_cd"] <= 0.0:
		helper["quip_cd"] = rng.randf_range(14.0, 24.0)
		if node.position.distance_to(player.position) < 8.0:
			_helper_say(D.HELPER_QUIPS[rng.randi() % D.HELPER_QUIPS.size()])
	# hopping and squishing
	var working: bool = helper.get("working", false)
	helper["working"] = false
	helper["phase"] += delta * (11.0 if helper["moving"] else (16.0 if working else 2.5))
	var ph: float = helper["phase"]
	var hop := absf(sin(ph * 0.5))
	if helper["moving"]:
		body.position.y = hop * 0.22
		body.scale = body.scale.lerp(Vector3(1.0 - hop * 0.08, 1.0 + hop * 0.12, 1.0 - hop * 0.08), minf(1.0, delta * 14.0))
	elif working:
		body.position.y = 0.0
		body.scale = body.scale.lerp(Vector3(1.0 + hop * 0.12, 1.0 - hop * 0.16, 1.0 + hop * 0.12), minf(1.0, delta * 18.0))
	else:
		body.position.y = lerpf(body.position.y, 0.0, minf(1.0, delta * 10.0))
		body.scale = body.scale.lerp(Vector3(1.0 + sin(ph) * 0.03, 1.0 - sin(ph) * 0.04, 1.0 + sin(ph) * 0.03), minf(1.0, delta * 8.0))
		var to := player.position - node.position
		node.rotation.y = lerp_angle(node.rotation.y, atan2(to.x, to.z), minf(1.0, delta * 4.0))


## A stain the helper finished goes into his own little bag.
func _helper_finish(s: Dictionary) -> void:
	helper["state"] = "follow"
	helper["target"] = {}
	if s["done"]:
		return
	s["done"] = true
	done_ids[s["id"]] = true
	helper_bag_kind = s["kind"]
	helper_bag_count += 1
	var p: Vector3 = s["center"] + s["normal"] * 0.15
	_float_text(p + Vector3(0, 0.3, 0), "Blubb! (%d/%d)" % [helper_bag_count, HELPER_BAG[helper_level()]], Color(0.6, 1.0, 0.8), 0.9)
	_poof(p, Color(0.7, 1.0, 0.9), 6)
	s["root"].queue_free()
	_check_room(s["room"], true)
	_check_gates(true)
	_save()


func _helper_deliver(id: String) -> void:
	var gain := helper_bag_count * MANA_PER_UNIT
	mana += gain
	var p: Vector3 = drop_nodes[id].global_position + Vector3(0, 1.2, 0)
	_float_text(p + Vector3(0, 0.2, 0), "+%d Mana vom Helm-Schleim" % gain, Color(0.6, 1.0, 0.8), 1.1)
	_poof(p, DIRT[helper_bag_kind]["color"], 12)
	_helper_say("Abgeliefert! Blubb!", 2.0)
	helper_bag_kind = ""
	helper_bag_count = 0
	helper["state"] = "follow"
	helper["drop"] = ""
	_save()


func _update_helm_spot(delta: float) -> void:
	if not is_instance_valid(helm_spot):
		return
	var helm: Node3D = helm_spot.get_meta("helm")
	var eyes: Node3D = helm_spot.get_meta("eyes")
	helm_wobble -= delta
	if helm_wobble <= 0.0:
		helm_wobble = rng.randf_range(3.0, 7.0)
		var tw := create_tween()
		for i in 3:
			tw.tween_property(helm, "rotation:z", 0.25, 0.07)
			tw.tween_property(helm, "rotation:z", -0.25, 0.07)
		tw.tween_property(helm, "rotation:z", 0.0, 0.07)
	# the eyes peek out now and then
	eyes.visible = fmod(t, 5.0) < 2.2
