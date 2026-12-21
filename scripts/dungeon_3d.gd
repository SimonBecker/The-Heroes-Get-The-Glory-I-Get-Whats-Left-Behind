extends Node3D
## 3D version of the dungeon in first person: the player walks through the room with the broom in hand
## and sweeps up what the hero left behind at the spot she is looking at (crosshair).
## Offers the same signals and methods as dungeon.gd, so main.gd drives both versions the same way.
## Game logic works on the floor plane in meters (Vector2 = x / z), the visuals are built from Godot's
## primitive meshes, so no art assets or Blender are needed.

signal debris_cleaned(world_pos: Vector2, value: float)
signal room_cleared
signal hero_finished
signal goddess_ready

const Data := preload("res://scripts/game_data.gd")
const StoneShader := preload("res://scripts/stone.gdshader")

const HERO_SPEED := 10.0
const PLAYER_SPEED := 5.0
const WALL_H := 3.0
const DOOR_HALF := 1.2
const EYE_H := 1.45
const REACH := 2.4  # how far ahead (meters) the broom can sweep
const MOUSE_SENS := 0.0025
const TURN_SPEED := 2.2  # radians per second with the arrow keys / Q E
const PITCH_MIN := -1.35
const PITCH_MAX := 0.9
const MAX_PARTICLES := 900

var room := Rect2(-11, -7.5, 22, 15)
# Round obstacles (pillars, barrels): center (x, z) and radius. Nothing spawns inside them.
var obstacles := [
	[Vector2(-6, -3.2), 0.6], [Vector2(6, -3.2), 0.6],
	[Vector2(-6, 3.4), 0.6], [Vector2(6, 3.4), 0.6],
	[Vector2(-10.2, -6.7), 0.5], [Vector2(-9.3, -6.8), 0.45], [Vector2(10.2, 6.7), 0.5],
]

# Tuned from outside by main_3d.gd
var broom_radius := 1.1
var broom_power := 1.0
var helper_power := 0.6
var helper_speed := 2.0
var value_mult := 1.0
var floor_num := 1
var orb_target := Vector2.ZERO  # used by the 2D version only

var state := "idle"  # idle | hero | cleaning | goddess
var debris: Array = []
var helpers: Array = []
var monsters: Array = []
var particles: Array = []
var hero := {}
var goddess := {}
var pending_scatter: Array = []
var t := 0.0
var rng := RandomNumberGenerator.new()

var view_center := Vector2(640, 360)  # screen point of the crosshair, set by main_3d.gd
var camera: Camera3D
var player: CharacterBody3D
var broom_pivot: Node3D  # broom held in front of the camera
var yaw := 0.0
var pitch := -0.35
var look_target = null  # Vector3 the view turns to on its own (goddess), until the player looks around
var brush := Vector2.ZERO  # point on the floor that is swept (where the crosshair hits the floor)
var walk_phase := 0.0
var sweep := 0.0
var mouse_walk := false
var hud: CanvasLayer
var crosshair: Control
var hint: Label
var broom_ring: Node3D
var markers: Array = []
var pointer: Node3D  # arrow at the broom ring that points to the nearest leftover piece
var goddess_node: Node3D
var hero_node: Node3D
var hero_sword: Node3D
var torches: Array = []
var particle_mm: MultiMesh
var labels: Array = []
var label_next := 0

var _mats := {}
var m_sphere: SphereMesh
var m_box: BoxMesh
var m_cyl: CylinderMesh
var m_cone: CylinderMesh
var m_torus: TorusMesh


func _ready() -> void:
	rng.randomize()
	_make_meshes()
	_build_environment()
	_build_room()
	_build_player()
	_build_effects()
	_build_hud()
	_update_camera(0.0)


# ---------------------------------------------------------------- public API (same as dungeon.gd)

func set_helper_count(n: int) -> void:
	while helpers.size() < n:
		var p := Vector2(rng.randf_range(-2, 2), rng.randf_range(-1, 2))
		var node := _build_helper()
		add_child(node)
		helpers.append({"pos": p, "target": null, "phase": rng.randf() * TAU, "face": 0.0, "node": node})
		_poof(Vector3(p.x, 0.3, p.y), Color(0.6, 0.9, 1.0), 12)


func remaining() -> int:
	return debris.size()


func start_goddess(text_first_time: bool) -> void:
	state = "goddess"
	goddess = {"time": 0.0, "spawned": 0, "to_spawn": _monster_count(), "intro": text_first_time, "fading": false, "fade": 0.0}
	for m in monsters:
		m["node"].queue_free()
	monsters.clear()
	goddess_node.visible = true
	goddess_node.scale = Vector3.ONE
	goddess_node.position = Vector3(0, 4.5, -4.6)
	# Let go of the mouse (so the speech bubble and the shop can be clicked) and turn to look at her.
	set_mouse_look(false)
	look_target = Vector3(0, 1.6, -4.6)


func start_hero() -> void:
	if state != "goddess":
		return
	goddess["fading"] = true
	state = "hero"
	# Path: in through the left door, visit every monster from left to right, out through the right door.
	var pts: Array = [Vector2(room.position.x - 1.5, 0)]
	var sorted := monsters.duplicate()
	sorted.sort_custom(func(a, b): return a["pos"].x < b["pos"].x)
	for m in sorted:
		pts.append(m["pos"] + Vector2(rng.randf_range(-0.4, 0.4), rng.randf_range(-0.4, 0.4)))
	pts.append(Vector2(room.end.x + 1.5, 0))
	hero = {"path": pts, "seg": 0, "pos": pts[0], "slash": 0.0}
	hero_node.visible = true
	hero_node.position = Vector3(pts[0].x, 0, pts[0].y)
	# Random mess that appears behind the hero as he storms through.
	pending_scatter.clear()
	for i in _scatter_count():
		pending_scatter.append(_random_room_point(0.4))
	pending_scatter.sort_custom(func(a, b): return a.x < b.x)


# ---------------------------------------------------------------- frame loop

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and mouse_captured():
		_turn(-event.relative.x * MOUSE_SENS, -event.relative.y * MOUSE_SENS)
	elif event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed and not mouse_captured():
				# First click into the dungeon grabs the mouse for looking around.
				set_mouse_look(true)
			else:
				mouse_walk = event.pressed
	elif event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE:
		set_mouse_look(false)


func mouse_captured() -> bool:
	return Input.mouse_mode == Input.MOUSE_MODE_CAPTURED


## Mouse look on: mouse is hidden and turns the view. Off: normal cursor for the shop and buttons.
func set_mouse_look(on: bool) -> void:
	if DisplayServer.get_name() == "headless":
		return
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if on else Input.MOUSE_MODE_VISIBLE
	mouse_walk = false


func _turn(dyaw: float, dpitch: float) -> void:
	look_target = null
	yaw = wrapf(yaw + dyaw, -PI, PI)
	pitch = clampf(pitch + dpitch, PITCH_MIN, PITCH_MAX)


func _physics_process(delta: float) -> void:
	var key := func(k: Key) -> float: return 1.0 if Input.is_physical_key_pressed(k) else 0.0
	# W/S and up/down walk, A/D step sideways, left/right arrows and Q/E turn.
	var fwd: float = key.call(KEY_W) + key.call(KEY_UP) - key.call(KEY_S) - key.call(KEY_DOWN)
	var side: float = key.call(KEY_D) - key.call(KEY_A)
	var turn: float = key.call(KEY_LEFT) + key.call(KEY_Q) - key.call(KEY_RIGHT) - key.call(KEY_E)
	if turn != 0.0:
		_turn(turn * TURN_SPEED * delta, 0.0)
	if mouse_walk and (not mouse_captured() or not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)):
		mouse_walk = false
	if mouse_walk and fwd == 0.0:
		fwd = 1.0  # holding the mouse button walks forward
	var forward := Vector2(-sin(yaw), -cos(yaw))
	var right := Vector2(cos(yaw), -sin(yaw))
	var dir := (forward * fwd + right * side).limit_length(1.0)
	player.velocity = Vector3(dir.x, 0, dir.y) * PLAYER_SPEED
	player.move_and_slide()
	player.position.y = 0.0


func _process(delta: float) -> void:
	t += delta
	_update_camera(delta)
	_update_brush()
	_animate_player(delta)
	match state:
		"goddess":
			_update_goddess(delta)
		"hero":
			_update_hero(delta)
	var cleaning := state == "cleaning" or state == "hero"
	if cleaning:
		_clean_at(brush, broom_radius, broom_power * delta)
		if state == "cleaning" and debris.is_empty():
			state = "idle"
			room_cleared.emit()
	_update_helpers(delta)
	_update_goddess_visual(delta)
	_update_monsters()
	_update_debris_visuals(delta)
	_update_markers()
	_update_torches()
	_update_particles(delta)
	_update_labels(delta)
	broom_ring.visible = cleaning
	if cleaning:
		broom_ring.position = Vector3(brush.x, 0.03, brush.y)
		broom_ring.scale = Vector3.ONE * broom_radius
		broom_ring.rotation.y = t * 0.8
	crosshair.visible = mouse_captured()
	hint.visible = not mouse_captured() and state != "goddess"


func _player_pos() -> Vector2:
	return Vector2(player.position.x, player.position.z)


func _update_camera(delta: float) -> void:
	# While the goddess appears, the view turns towards her on its own.
	if look_target != null:
		var to: Vector3 = look_target - camera.global_position
		var want_yaw := atan2(-to.x, -to.z)
		var want_pitch := atan2(to.y, Vector2(to.x, to.z).length())
		var w := minf(1.0, delta * 2.5)
		yaw = lerp_angle(yaw, want_yaw, w)
		pitch = lerpf(pitch, want_pitch, w)
	var moving := Vector2(player.velocity.x, player.velocity.z).length() > 0.1
	if moving:
		walk_phase += delta * 9.0
	else:
		walk_phase = lerpf(walk_phase, roundf(walk_phase / PI) * PI, minf(1.0, delta * 10.0))
	player.rotation.y = yaw
	camera.rotation.x = pitch
	camera.position.y = EYE_H + absf(sin(walk_phase)) * 0.05


## The swept spot is where the crosshair meets the floor, but never further away than REACH.
func _update_brush() -> void:
	var o := camera.global_position
	var d := -camera.global_basis.z
	var pp := _player_pos()
	var ahead := Vector2(d.x, d.z)
	if ahead.length() < 0.001:
		ahead = Vector2(-sin(yaw), -cos(yaw))
	ahead = ahead.normalized()
	var dist := REACH
	if d.y < -0.01:
		var hit := o + d * (-o.y / d.y)
		dist = clampf(Vector2(hit.x, hit.z).distance_to(pp), 0.5, REACH)
	var p := pp + ahead * dist
	brush = Vector2(clampf(p.x, room.position.x, room.end.x), clampf(p.y, room.position.y, room.end.y))


func _animate_player(delta: float) -> void:
	# Broom swishes left and right while there is something to sweep.
	var busy := false
	if state == "cleaning" or state == "hero":
		for d in debris:
			if d["pos"].distance_squared_to(brush) < pow(broom_radius + 0.3, 2):
				busy = true
				break
	sweep = lerpf(sweep, 1.0 if busy else 0.0, minf(1.0, delta * 8.0))
	var sway := sin(walk_phase) * 0.03
	broom_pivot.position = Vector3(0.28 + sin(t * 12.0) * 0.06 * sweep + sway, -0.22 + absf(sway), -0.6)
	# When looking down the broom tilts up in view, so it stays on top of the floor instead of in it.
	var tilt := clampf(1.15 - (pitch + 0.35), 1.15, 1.5)
	broom_pivot.rotation = Vector3(tilt - 0.1 * sweep, 0.0, -0.25 + sin(t * 12.0) * 0.3 * sweep)


func _clean_at(pos: Vector2, radius: float, amount: float) -> void:
	for i in range(debris.size() - 1, -1, -1):
		var d: Dictionary = debris[i]
		if d["pos"].distance_to(pos) <= radius + d["size"] * 0.6:
			d["hp"] -= amount
			d["hit"] = 0.12
			if rng.randf() < 0.06:
				_spark(Vector3(d["pos"].x, 0.3, d["pos"].y), Color(1, 1, 1, 0.9))
			if d["hp"] <= 0.0:
				_remove_debris(i)


func _remove_debris(i: int) -> void:
	var d: Dictionary = debris[i]
	debris.remove_at(i)
	d["dead"] = true
	d["node"].queue_free()
	var value: float = d["value"] * value_mult
	var p3 := Vector3(d["pos"].x, 0.2, d["pos"].y)
	_poof(p3, Color(1.0, 0.95, 0.8), 6)
	# Mana orb flies up past the top right corner of the view (towards the mana counter).
	var head := camera.global_position
	var end := camera.global_transform * Vector3(1.2, 1.4, -2.0)
	particles.append({"kind": "orb", "pos": p3, "start": p3, "ctrl": p3.lerp(head, 0.5) + Vector3(0, 1.2, 0), "end": end, "life": 0.0, "max": rng.randf_range(0.6, 0.85), "color": Color(0.65, 0.88, 1.0), "size": 0.1})
	_float_text(p3 + Vector3(0, 0.4, 0), "+" + Data.fmt(value), Color(0.75, 0.9, 1.0))
	debris_cleaned.emit(d["pos"], value)


func _update_helpers(delta: float) -> void:
	for h in helpers:
		h["phase"] += delta * 6.0
		var target = h["target"]
		if target != null and target.get("dead", false):
			target = null
		if target == null and not debris.is_empty() and (state == "cleaning" or state == "hero"):
			target = _nearest_debris(h["pos"])
		h["target"] = target
		var work := false
		if target == null:
			var home := Vector2(cos(h["phase"] * 0.1) * 3.0, 1.5 + sin(h["phase"] * 0.13) * 2.0)
			_helper_step(h, home, helper_speed * 0.3 * delta)
		else:
			var tp: Vector2 = target["pos"]
			if h["pos"].distance_to(tp) > 0.3:
				_helper_step(h, tp, helper_speed * delta)
			else:
				work = true
				target["hp"] -= helper_power * delta
				target["hit"] = 0.12
				if rng.randf() < delta * 6.0:
					_bubble(Vector3(h["pos"].x + rng.randf_range(-0.2, 0.2), 0.4, h["pos"].y + rng.randf_range(-0.2, 0.2)))
				if target["hp"] <= 0.0:
					var idx := _index_of(target)
					if idx >= 0:
						_remove_debris(idx)
					h["target"] = null
		var node: Node3D = h["node"]
		var bob := absf(sin(h["phase"] * (1.6 if work else 1.0))) * 0.12
		node.position = Vector3(h["pos"].x, bob, h["pos"].y)
		node.rotation.y = lerp_angle(node.rotation.y, h["face"], minf(1.0, delta * 10.0))
		node.scale = Vector3(1.0 + bob, 1.0 - bob, 1.0 + bob)


func _helper_step(h: Dictionary, to: Vector2, step: float) -> void:
	var from: Vector2 = h["pos"]
	if from.distance_to(to) > 0.05:
		h["face"] = atan2(to.x - from.x, to.y - from.y)
	h["pos"] = from.move_toward(to, step)


func _nearest_debris(p: Vector2):
	var best = null
	var best_d := INF
	for d in debris:
		# Avoid every slime swarming the same item: prefer untargeted ones.
		var penalty := 0.0
		for h in helpers:
			if is_same(h["target"], d):
				penalty += 6.0
		var dd: float = p.distance_to(d["pos"]) + penalty
		if dd < best_d:
			best_d = dd
			best = d
	return best


func _index_of(d: Dictionary) -> int:
	for i in debris.size():
		if is_same(debris[i], d):
			return i
	return -1


func _update_hero(delta: float) -> void:
	var path: Array = hero["path"]
	var seg: int = hero["seg"]
	if seg >= path.size() - 1:
		# Hero left the room: drop whatever scatter is left and hand over to the player.
		for p in pending_scatter:
			_add_debris(p, _random_debris_kind())
		pending_scatter.clear()
		state = "cleaning"
		hero = {}
		hero_node.visible = false
		hero_finished.emit()
		return
	var target: Vector2 = path[seg + 1]
	var pos: Vector2 = hero["pos"]
	if pos.distance_to(target) > 0.05:
		hero_node.rotation.y = lerp_angle(hero_node.rotation.y, atan2(target.x - pos.x, target.y - pos.y), minf(1.0, delta * 15.0))
	pos = pos.move_toward(target, HERO_SPEED * delta)
	hero["pos"] = pos
	hero["slash"] = maxf(0.0, hero["slash"] - delta * 3.0)
	if pos.distance_to(target) < 0.02:
		hero["seg"] = seg + 1
	hero_node.position = Vector3(pos.x, absf(sin(t * 22.0)) * 0.15, pos.y)
	hero_sword.rotation.x = -0.6 + hero["slash"] * 2.6
	# Defeat monsters he runs into.
	for i in range(monsters.size() - 1, -1, -1):
		var m: Dictionary = monsters[i]
		if m["pos"].distance_to(pos) < 1.15:
			monsters.remove_at(i)
			hero["slash"] = 1.0
			_defeat_monster(m)
	# Scatter mess behind him.
	while not pending_scatter.is_empty() and pending_scatter[0].x < pos.x:
		_add_debris(pending_scatter.pop_front(), _random_debris_kind())
	if rng.randf() < delta * 30.0:
		var back := Vector3(-sin(hero_node.rotation.y), 0, -cos(hero_node.rotation.y))
		particles.append({"kind": "poof", "pos": hero_node.position + back * 0.3 + Vector3(0, 0.1, 0), "vel": back * 1.0 + Vector3(0, 0.4, 0), "life": 0.0, "max": 0.5, "color": Color(0.8, 0.75, 0.7, 0.6), "size": rng.randf_range(0.12, 0.25), "grav": 0.0})


func _defeat_monster(m: Dictionary) -> void:
	var p3 := Vector3(m["pos"].x, 0.6, m["pos"].y)
	m["node"].queue_free()
	_poof(p3, Color(1, 1, 1), 18)
	_float_text(p3 + Vector3(0, 0.8, 0), "BAM!", Color(1, 0.85, 0.3), 1.6)
	var drops: Array = Data.MONSTERS[m["kind"]]["drops"]
	var n := rng.randi_range(4, 7) + floor_num / 3
	for i in n:
		var kind: String = drops[rng.randi() % drops.size()]
		if Data.DEBRIS[kind]["min_floor"] > floor_num:
			kind = "dust"
		var p: Vector2 = m["pos"] + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.2, 1.5)
		_add_debris(_free_point(p, 0.3), kind)


func _update_goddess(delta: float) -> void:
	goddess["time"] += delta
	if goddess["time"] > 1.0 and goddess["spawned"] < goddess["to_spawn"]:
		if goddess["time"] - 1.0 > goddess["spawned"] * 0.18:
			_spawn_monster()
			goddess["spawned"] += 1
			if goddess["spawned"] == goddess["to_spawn"]:
				goddess_ready.emit()


func _update_goddess_visual(delta: float) -> void:
	if not goddess_node.visible:
		return
	if goddess.get("fading", false):
		goddess["fade"] += delta * 1.5
		var k: float = goddess["fade"]
		goddess_node.position.y += delta * 3.0
		goddess_node.scale = Vector3.ONE * maxf(0.01, 1.0 - k)
		if k >= 1.0:
			goddess_node.visible = false
		return
	var y := lerpf(goddess_node.position.y, 1.5, minf(1.0, delta * 2.5))
	goddess_node.position.y = y + sin(t * 2.0) * 0.004
	goddess_node.get_child(0).position.y = sin(t * 2.0) * 0.15
	goddess_node.rotation.y = sin(t * 0.7) * 0.15
	if rng.randf() < 0.3:
		_spark(goddess_node.position + Vector3(rng.randf_range(-1.2, 1.2), rng.randf_range(-1.0, 1.2), rng.randf_range(-0.5, 0.5)), Color(1.0, 0.95, 0.6))


func _spawn_monster() -> void:
	var kinds: Array = []
	for k in Data.MONSTERS:
		if Data.MONSTERS[k]["min_floor"] <= floor_num:
			kinds.append(k)
	var p := _random_room_point(1.2)
	var tries := 0
	# keep the space right under the goddess and around the player free
	while (p.distance_to(Vector2(0, -4.6)) < 2.5 or p.distance_to(_player_pos()) < 1.5) and tries < 12:
		p = _random_room_point(1.2)
		tries += 1
	var kind: String = kinds[rng.randi() % kinds.size()]
	var node := _build_monster(kind)
	node.position = Vector3(p.x, 0, p.y)
	node.rotation.y = rng.randf_range(-0.6, 0.6)
	add_child(node)
	monsters.append({"kind": kind, "pos": p, "phase": rng.randf() * TAU, "node": node})
	_poof(Vector3(p.x, 0.5, p.y), Color(1.0, 0.85, 1.0), 14)
	for i in 6:
		_spark(Vector3(p.x + rng.randf_range(-0.5, 0.5), rng.randf_range(0.3, 1.3), p.y + rng.randf_range(-0.5, 0.5)), Color(1.0, 0.9, 0.5))


func _update_monsters() -> void:
	for m in monsters:
		var bob: float = sin(t * 4.0 + m["phase"])
		var node: Node3D = m["node"]
		node.scale = Vector3(1.0 + bob * 0.05, 1.0 - bob * 0.05, 1.0 + bob * 0.05)
		node.position.y = maxf(0.0, bob) * 0.06


func _update_debris_visuals(delta: float) -> void:
	for d in debris:
		d["hit"] = maxf(0.0, d["hit"] - delta)
		d["spawn"] = minf(1.0, d["spawn"] + delta * 5.0)
		var hp_ratio: float = clampf(d["hp"] / d["max_hp"], 0.0, 1.0)
		var sc: float = (0.55 + 0.45 * hp_ratio) * (0.4 + 0.6 * d["spawn"])
		var node: Node3D = d["node"]
		node.scale = Vector3.ONE * sc
		var off := Vector3.ZERO
		if d["hit"] > 0.0:
			off = Vector3(sin(t * 70.0) * 0.04, 0, cos(t * 55.0) * 0.03)
		node.position = Vector3(d["pos"].x, 0, d["pos"].y) + off


func _update_markers() -> void:
	var show := state == "cleaning" and debris.size() <= markers.size()
	pointer.visible = show and not debris.is_empty()
	if pointer.visible:
		var pp := brush
		var best: Vector2 = debris[0]["pos"]
		for d in debris:
			if d["pos"].distance_squared_to(pp) < best.distance_squared_to(pp):
				best = d["pos"]
		var dir := best - pp
		pointer.visible = dir.length() > broom_radius + 0.5
		var r := broom_radius + 0.45 + sin(t * 6.0) * 0.08
		var dn := dir.normalized()
		pointer.position = Vector3(pp.x + dn.x * r, 0.15, pp.y + dn.y * r)
		pointer.rotation.y = atan2(dn.x, dn.y)
	for i in markers.size():
		var mk: Node3D = markers[i]
		mk.visible = show and i < debris.size()
		if mk.visible:
			var p: Vector2 = debris[i]["pos"]
			mk.position = Vector3(p.x, 0.9 + absf(sin(t * 4.0 + i)) * 0.35, p.y)
			mk.rotation.y = t * 2.0


func _update_torches() -> void:
	for tr in torches:
		var flick := 0.85 + 0.15 * sin(t * 9.0 + tr["seed"]) * sin(t * 5.3 + tr["seed"] * 0.3)
		tr["light"].light_energy = 1.6 * flick
		tr["flame"].scale = Vector3(1, 1.2, 1) * flick


# ---------------------------------------------------------------- helpers

func _monster_count() -> int:
	return mini(5 + floor_num, 16)


func _scatter_count() -> int:
	return mini(30 + floor_num * 14, 320)


func _blocked(p: Vector2, margin: float) -> bool:
	for o in obstacles:
		if p.distance_to(o[0]) < o[1] + margin:
			return true
	return false


func _random_room_point(margin: float) -> Vector2:
	var p := Vector2.ZERO
	for i in 20:
		p = Vector2(rng.randf_range(room.position.x + margin, room.end.x - margin), rng.randf_range(room.position.y + margin, room.end.y - margin))
		if not _blocked(p, margin):
			break
	return p


## Clamps a point into the room and pushes it out of obstacles.
func _free_point(p: Vector2, margin: float) -> Vector2:
	p = Vector2(clampf(p.x, room.position.x + margin, room.end.x - margin), clampf(p.y, room.position.y + margin, room.end.y - margin))
	for o in obstacles:
		var c: Vector2 = o[0]
		var r: float = o[1] + margin
		if p.distance_to(c) < r:
			p = c + (p - c).normalized() * r if p != c else c + Vector2(r, 0)
	return p


func _random_debris_kind() -> String:
	var options: Array = []
	var weights: Array = []
	for k in Data.DEBRIS:
		var info: Dictionary = Data.DEBRIS[k]
		if info["min_floor"] <= floor_num:
			options.append(k)
			weights.append(1.0 / sqrt(info["value"]))  # cheap stuff is common, valuable stuff rare
	var total := 0.0
	for w in weights:
		total += w
	var r := rng.randf() * total
	for i in options.size():
		r -= weights[i]
		if r <= 0.0:
			return options[i]
	return options[0]


func _add_debris(p: Vector2, kind: String) -> void:
	var info: Dictionary = Data.DEBRIS[kind]
	var hp: float = info["hp"] * (1.0 + 0.22 * (floor_num - 1))
	var size: float = info["size"] / 32.0 * rng.randf_range(0.85, 1.15)
	var node := _build_debris(kind, size)
	node.rotation.y = rng.randf() * TAU
	node.position = Vector3(p.x, 0, p.y)
	node.scale = Vector3.ONE * 0.4
	add_child(node)
	debris.append({
		"kind": kind, "pos": p, "size": size, "hp": hp, "max_hp": hp,
		"value": info["value"] * (1.0 + 0.35 * (floor_num - 1)), "hit": 0.0, "spawn": 0.0, "node": node,
	})
	_poof(Vector3(p.x, 0.15, p.y), Color(0.85, 0.8, 0.75, 0.7), 3)


# ---------------------------------------------------------------- particles and floating text

func _poof(p: Vector3, c: Color, n: int) -> void:
	for i in n:
		var v := Vector3(rng.randf_range(-1, 1), rng.randf_range(0.2, 1.2), rng.randf_range(-1, 1)).normalized() * rng.randf_range(0.8, 2.6)
		particles.append({"kind": "poof", "pos": p, "vel": v, "life": 0.0, "max": rng.randf_range(0.3, 0.6), "color": c, "size": rng.randf_range(0.05, 0.12), "grav": 0.0})


func _spark(p: Vector3, c: Color) -> void:
	particles.append({"kind": "spark", "pos": p, "vel": Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0.5, 1.4), rng.randf_range(-0.3, 0.3)), "life": 0.0, "max": rng.randf_range(0.4, 0.8), "color": c, "size": rng.randf_range(0.05, 0.1), "grav": 0.0})


func _bubble(p: Vector3) -> void:
	particles.append({"kind": "spark", "pos": p, "vel": Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.5, 1.0), rng.randf_range(-0.2, 0.2)), "life": 0.0, "max": rng.randf_range(0.5, 0.9), "color": Color(0.8, 0.95, 1.0, 0.7), "size": rng.randf_range(0.05, 0.11), "grav": 0.0})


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
		var size: float = p["size"]
		var c: Color = p["color"]
		if p["kind"] == "orb":
			var e := k * k
			var a: Vector3 = p["start"].lerp(p["ctrl"], e)
			var b: Vector3 = p["ctrl"].lerp(p["end"], e)
			p["pos"] = a.lerp(b, e)
			c.a = 1.0 - maxf(0.0, k - 0.8) * 5.0
		else:
			p["pos"] += p["vel"] * delta
			p["vel"] *= 0.92
			c.a *= 1.0 - k
			if p["kind"] == "poof":
				size *= 1.0 + k
			else:
				size *= 1.0 - k * 0.5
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
		if life > 0.9:
			l.visible = false
			continue
		l.position.y += delta * 1.0
		var a := 1.0 - (life / 0.9) * (life / 0.9)
		l.modulate.a = a
		l.outline_modulate.a = a
		l.pixel_size = 0.0035 * l.get_meta("scale") * (1.0 + 0.3 * minf(1.0, life * 8.0))


# ---------------------------------------------------------------- building blocks

func _make_meshes() -> void:
	m_sphere = SphereMesh.new()
	m_sphere.radius = 0.5
	m_sphere.height = 1.0
	m_sphere.radial_segments = 18
	m_sphere.rings = 9
	m_box = BoxMesh.new()
	m_cyl = CylinderMesh.new()
	m_cyl.top_radius = 0.5
	m_cyl.bottom_radius = 0.5
	m_cyl.height = 1.0
	m_cyl.radial_segments = 14
	m_cyl.rings = 1
	m_cone = CylinderMesh.new()
	m_cone.top_radius = 0.0
	m_cone.bottom_radius = 0.5
	m_cone.height = 1.0
	m_cone.radial_segments = 14
	m_cone.rings = 1
	m_torus = TorusMesh.new()
	m_torus.inner_radius = 0.4
	m_torus.outer_radius = 0.5
	m_torus.rings = 24
	m_torus.ring_segments = 8


## Cached material. flags: "" (matte), "glass" (see-through), "glow" (unshaded), "metal".
func _mat(c: Color, flags := "") -> StandardMaterial3D:
	var key := c.to_html() + flags
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.75
	match flags:
		"glass":
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.roughness = 0.15
			m.metallic_specular = 0.9
		"glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			if c.a < 1.0:
				m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		"metal":
			m.metallic = 0.7
			m.roughness = 0.3
	if c.a < 1.0 and flags == "":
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


func _eyes(parent: Node3D, center: Vector3, spacing: float, r: float) -> void:
	for sx in [-1.0, 1.0]:
		var e := center + Vector3(sx * spacing, 0, 0)
		_part(parent, m_sphere, Color.WHITE, e, Vector3.ONE * r * 2.0, Vector3.ZERO, "", false)
		_part(parent, m_sphere, Color(0.1, 0.08, 0.12), e + Vector3(0, -r * 0.1, r * 0.55), Vector3.ONE * r * 1.15, Vector3.ZERO, "", false)
		_part(parent, m_sphere, Color.WHITE, e + Vector3(-r * 0.25, r * 0.3, r * 1.05), Vector3.ONE * r * 0.4, Vector3.ZERO, "glow", false)


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.141, 0.118, 0.188)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.6, 0.55, 0.75)
	env.ambient_light_energy = 0.5
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.85, 0.8, 1.0)
	sun.light_energy = 0.55
	sun.rotation = Vector3(deg_to_rad(-60), deg_to_rad(25), 0)
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.6
	sun.directional_shadow_max_distance = 35.0
	add_child(sun)


func _stone(a: Color, b: Color, tile: Vector2, offset_rows: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = StoneShader
	m.set_shader_parameter("color_a", a)
	m.set_shader_parameter("color_b", b)
	m.set_shader_parameter("tile_size", tile)
	m.set_shader_parameter("offset_rows", offset_rows)
	return m


func _wall(body: StaticBody3D, mat: Material, center: Vector3, size: Vector3, collide := true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = mat
	mi.position = center
	body.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		cs.shape = sh
		cs.position = center
		body.add_child(cs)


func _build_room() -> void:
	var floor_mat := _stone(Color(0.38, 0.35, 0.42), Color(0.47, 0.44, 0.5), Vector2(1.1, 1.1), 0.0)
	var wall_mat := _stone(Color(0.30, 0.25, 0.34), Color(0.38, 0.32, 0.42), Vector2(0.8, 0.4), 1.0)
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = room.size + Vector2(4, 4)
	floor_mi.mesh = pm
	floor_mi.material_override = floor_mat
	floor_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(floor_mi)

	var body := StaticBody3D.new()
	add_child(body)
	var w := 0.6
	var x0 := room.position.x
	var x1 := room.end.x
	var z0 := room.position.y
	var z1 := room.end.y
	# back and front wall
	_wall(body, wall_mat, Vector3(0, WALL_H / 2, z0 - w / 2), Vector3(room.size.x + 2 * w, WALL_H, w))
	_wall(body, wall_mat, Vector3(0, WALL_H / 2, z1 + w / 2), Vector3(room.size.x + 2 * w, WALL_H, w))
	# ceiling with wooden beams (casts no shadow, so the lights still reach the room)
	var ceil_mi := MeshInstance3D.new()
	var cm := PlaneMesh.new()
	cm.size = room.size + Vector2(2 * w, 2 * w)
	cm.flip_faces = true
	ceil_mi.mesh = cm
	ceil_mi.material_override = _stone(Color(0.22, 0.19, 0.26), Color(0.28, 0.24, 0.32), Vector2(1.1, 1.1), 0.0)
	ceil_mi.position = Vector3(0, WALL_H, 0)
	ceil_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(ceil_mi)
	for bx in [-8.0, -4.0, 0.0, 4.0, 8.0]:
		_part(self, m_box, Color(0.3, 0.19, 0.11), Vector3(bx, WALL_H - 0.15, 0), Vector3(0.3, 0.3, room.size.y), Vector3.ZERO, "", false)
	# side walls with a door in the middle (hero comes in left, leaves right)
	for sx in [-1.0, 1.0]:
		var x: float = x0 - w / 2 if sx < 0 else x1 + w / 2
		var seg_len := (room.size.y / 2) - DOOR_HALF
		_wall(body, wall_mat, Vector3(x, WALL_H / 2, z0 + seg_len / 2), Vector3(w, WALL_H, seg_len))
		_wall(body, wall_mat, Vector3(x, WALL_H / 2, z1 - seg_len / 2), Vector3(w, WALL_H, seg_len))
		_wall(body, wall_mat, Vector3(x, (WALL_H + 2.2) / 2, 0), Vector3(w, WALL_H - 2.2, DOOR_HALF * 2), false)
		# dark corridor behind the door and an invisible barrier for the player
		_part(self, m_box, Color(0.04, 0.03, 0.06), Vector3(x + sx * 1.0, 1.1, 0), Vector3(1.4, 2.2, DOOR_HALF * 2 + 0.2), Vector3.ZERO, "glow", false)
		var cs := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = Vector3(w, 2.2, DOOR_HALF * 2)
		cs.shape = sh
		cs.position = Vector3(x, 1.1, 0)
		body.add_child(cs)
		# wooden door frame
		for dz in [-1.0, 1.0]:
			_part(self, m_box, Color(0.38, 0.24, 0.14), Vector3(x - sx * 0.32, 1.1, dz * (DOOR_HALF + 0.08)), Vector3(0.12, 2.2, 0.16))
		_part(self, m_box, Color(0.38, 0.24, 0.14), Vector3(x - sx * 0.32, 2.25, 0), Vector3(0.12, 0.16, DOOR_HALF * 2 + 0.3))

	# Pillars (two tall ones at the back, two broken stumps in front)
	for i in 4:
		var c: Vector2 = obstacles[i][0]
		var h := WALL_H if c.y < 0 else 1.0
		var col := Color(0.4, 0.35, 0.45)
		_part(self, m_cyl, col, Vector3(c.x, h / 2, c.y), Vector3(1.0, h, 1.0))
		_part(self, m_box, col.darkened(0.15), Vector3(c.x, 0.12, c.y), Vector3(1.4, 0.24, 1.4))
		if c.y < 0:
			_part(self, m_box, col.darkened(0.15), Vector3(c.x, h - 0.12, c.y), Vector3(1.4, 0.24, 1.4))
		else:
			_part(self, m_cone, col, Vector3(c.x + 0.1, h + 0.12, c.y), Vector3(0.95, 0.3, 0.95), Vector3(0.2, 0, 0.15))
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = 0.6
		sh.height = h
		cs.shape = sh
		cs.position = Vector3(c.x, h / 2, c.y)
		body.add_child(cs)
	# Barrels in the corners
	for i in range(4, obstacles.size()):
		var c: Vector2 = obstacles[i][0]
		var r: float = obstacles[i][1]
		var wood := Color(0.5, 0.32, 0.18).lightened(rng.randf() * 0.1)
		_part(self, m_cyl, wood, Vector3(c.x, 0.5, c.y), Vector3(r * 2, 1.0, r * 2))
		for y in [0.2, 0.8]:
			_part(self, m_cyl, Color(0.3, 0.28, 0.3), Vector3(c.x, y, c.y), Vector3(r * 2.04, 0.06, r * 2.04), Vector3.ZERO, "metal")
		var cs := CollisionShape3D.new()
		var sh := CylinderShape3D.new()
		sh.radius = r
		sh.height = 1.0
		cs.shape = sh
		cs.position = Vector3(c.x, 0.5, c.y)
		body.add_child(cs)
	# Torches on the back wall and the side walls
	for p: Vector3 in [Vector3(-7.5, 2.0, z0 + 0.05), Vector3(0, 2.0, z0 + 0.05), Vector3(7.5, 2.0, z0 + 0.05), Vector3(x0 + 0.05, 2.0, -4.0), Vector3(x1 - 0.05, 2.0, -4.0),
			Vector3(-5.0, 2.0, z1 - 0.05), Vector3(5.0, 2.0, z1 - 0.05)]:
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
		light.omni_range = 8.0
		light.omni_attenuation = 1.2
		var inward := Vector3(0, 0, -signf(p.z) * 0.6) if absf(p.z) > 5 else Vector3(-signf(p.x) * 0.6, 0, 0)
		light.position = inward + Vector3(0, 0.2, 0)
		holder.add_child(light)
		torches.append({"light": light, "flame": flame, "seed": p.x * 1.7 + p.z})


func _build_player() -> void:
	player = CharacterBody3D.new()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	player.position = Vector3(0, 0, 2.5)
	add_child(player)
	var cs := CollisionShape3D.new()
	var sh := CapsuleShape3D.new()
	sh.radius = 0.35
	sh.height = 1.4
	cs.shape = sh
	cs.position = Vector3(0, 0.7, 0)
	player.add_child(cs)
	# First person: no body, only the camera at eye height and the broom held in front of it.
	camera = Camera3D.new()
	camera.position = Vector3(0, EYE_H, 0)
	player.add_child(camera)
	_center_view_on(view_center)
	broom_pivot = Node3D.new()
	camera.add_child(broom_pivot)
	# The pivot is the hand; the broom hangs down from it and gets tilted forward in _animate_player().
	_part(broom_pivot, m_cyl, Color(0.6, 0.42, 0.25), Vector3(0, -0.35, 0), Vector3(0.035, 1.3, 0.035), Vector3.ZERO, "", false)
	_part(broom_pivot, m_cyl, Color(0.85, 0.3, 0.4), Vector3(0, -0.98, 0), Vector3(0.08, 0.04, 0.08), Vector3.ZERO, "", false)
	_part(broom_pivot, m_cone, Color(0.98, 0.82, 0.45), Vector3(0, -1.14, 0), Vector3(0.24, 0.3, 0.12), Vector3.ZERO, "", false)
	# maid's hand with a white cuff
	_part(broom_pivot, m_sphere, Color(1.0, 0.86, 0.76), Vector3(0, 0, 0), Vector3(0.065, 0.08, 0.065), Vector3.ZERO, "", false)
	_part(broom_pivot, m_cyl, Color.WHITE, Vector3(0, 0.055, 0), Vector3(0.07, 0.035, 0.07), Vector3.ZERO, "", false)


## The shop covers the right part of the screen, so the camera's straight-ahead direction is moved
## to the middle of the free dungeon area (instead of the middle of the window).
func _center_view_on(p: Vector2) -> void:
	var near := 0.05
	var h := 2.0 * near * tan(deg_to_rad(35.0))  # 70 degrees vertical field of view
	var screen := Vector2(1280, 720)
	var off := Vector2(screen.x / 2 - p.x, p.y - screen.y / 2) / screen.y * h
	camera.set_frustum(h, off, near, 200.0)


## Crosshair in the middle of the dungeon view and a hint while the mouse is free.
func _build_hud() -> void:
	hud = CanvasLayer.new()
	hud.layer = -1  # below the shop and the top bar
	add_child(hud)
	crosshair = Control.new()
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	crosshair.position = view_center
	crosshair.draw.connect(func():
		crosshair.draw_circle(Vector2.ZERO, 4.0, Color(0.1, 0.05, 0.15, 0.6))
		crosshair.draw_circle(Vector2.ZERO, 2.5, Color(1, 1, 1, 0.9))
		crosshair.draw_arc(Vector2.ZERO, 11.0, 0, TAU, 32, Color(1, 1, 1, 0.35), 1.5, true))
	hud.add_child(crosshair)
	hint = Label.new()
	hint.text = "Klick ins Bild, um dich umzuschauen  ·  Esc gibt die Maus wieder frei"
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color(1, 0.97, 1, 0.9))
	hint.add_theme_color_override("font_outline_color", Color(0.12, 0.08, 0.16))
	hint.add_theme_constant_override("outline_size", 6)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.size = Vector2(800, 24)
	hint.position = view_center + Vector2(-400, 40)
	hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(hint)


func _build_effects() -> void:
	# Sweeping range around the player
	broom_ring = Node3D.new()
	add_child(broom_ring)
	_part(broom_ring, m_cyl, Color(1, 1, 1, 0.08), Vector3.ZERO, Vector3(2, 0.01, 2), Vector3.ZERO, "glow", false)
	for i in 12:
		var a := i * TAU / 12.0
		_part(broom_ring, m_box, Color(1, 1, 1, 0.55), Vector3(cos(a), 0.01, sin(a)), Vector3(0.28, 0.01, 0.05), Vector3(0, -a + PI / 2, 0), "glow", false)
	# Arrows pointing at the last few pieces of debris
	for i in 6:
		var mk := Node3D.new()
		add_child(mk)
		_part(mk, m_cone, Color(1.0, 0.85, 0.3), Vector3.ZERO, Vector3(0.35, 0.45, 0.35), Vector3(PI, 0, 0), "glow", false)
		mk.visible = false
		markers.append(mk)
	pointer = Node3D.new()
	add_child(pointer)
	_part(pointer, m_cone, Color(1.0, 0.85, 0.3), Vector3.ZERO, Vector3(0.4, 0.5, 0.12), Vector3(PI / 2, 0, 0), "glow", false)
	pointer.visible = false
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
	# Floating "+1.5" texts
	for i in 28:
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.no_depth_test = true
		l.font_size = 48
		l.outline_size = 14
		l.pixel_size = 0.006
		l.visible = false
		l.render_priority = 2
		l.outline_render_priority = 1
		add_child(l)
		labels.append(l)
	# Goddess and hero are built once and shown when needed
	goddess_node = _build_goddess()
	goddess_node.visible = false
	add_child(goddess_node)
	hero_node = _build_hero()
	hero_node.visible = false
	add_child(hero_node)


func _build_debris(kind: String, s: float) -> Node3D:
	var n := Node3D.new()
	var tint := rng.randf_range(-0.06, 0.06)
	match kind:
		"dust":
			var c := Color(0.62 + tint, 0.58 + tint, 0.55 + tint)
			_part(n, m_sphere, c, Vector3(-0.1 * s, 0.05, 0), Vector3(s * 0.9, s * 0.3, s * 0.9), Vector3.ZERO, "", false)
			_part(n, m_sphere, c.darkened(0.1), Vector3(0.15 * s, 0.04, 0.1 * s), Vector3(s * 0.7, s * 0.25, s * 0.7), Vector3.ZERO, "", false)
			_part(n, m_sphere, c.lightened(0.12), Vector3(0, 0.08, -0.12 * s), Vector3(s * 0.5, s * 0.3, s * 0.5), Vector3.ZERO, "", false)
		"bone":
			var c := Color(0.95 + tint, 0.92 + tint, 0.82 + tint)
			_part(n, m_cyl, c, Vector3(0, 0.07, 0), Vector3(s * 0.28, s * 1.4, s * 0.28), Vector3(0, 0, PI / 2))
			for sx in [-1.0, 1.0]:
				for sz in [-1.0, 1.0]:
					_part(n, m_sphere, c, Vector3(sx * s * 0.72, 0.08, sz * s * 0.13), Vector3.ONE * s * 0.32)
		"slime":
			var c := Color(0.45 + tint, 0.88, 0.45 + tint, 0.8)
			_part(n, m_sphere, c, Vector3(0, 0.02, 0), Vector3(s * 1.8, s * 0.3, s * 1.3), Vector3.ZERO, "glass")
			_part(n, m_sphere, c, Vector3(s * 0.7, 0.02, s * 0.4), Vector3(s * 0.7, s * 0.25, s * 0.7), Vector3.ZERO, "glass")
			_part(n, m_sphere, c, Vector3(-s * 0.6, 0.02, s * 0.35), Vector3(s * 0.6, s * 0.2, s * 0.6), Vector3.ZERO, "glass")
		"arrow":
			_part(n, m_cyl, Color(0.55, 0.38, 0.22), Vector3(0, 0.04, 0), Vector3(0.04, s * 2.0, 0.04), Vector3(0, 0, PI / 2))
			_part(n, m_cone, Color(0.75, 0.75, 0.8), Vector3(s * 1.1, 0.04, 0), Vector3(0.1, s * 0.4, 0.1), Vector3(0, 0, -PI / 2), "metal")
			for sz in [-1.0, 1.0]:
				_part(n, m_box, Color(0.9, 0.3, 0.35), Vector3(-s * 0.85, 0.04, sz * 0.05), Vector3(s * 0.35, 0.02, 0.08))
		"sword":
			var blade := Color(0.78 + tint, 0.8 + tint, 0.86 + tint)
			_part(n, m_box, blade, Vector3(s * 0.3, 0.03, 0), Vector3(s * 1.4, 0.04, s * 0.22), Vector3.ZERO, "metal")
			_part(n, m_box, Color(0.85, 0.7, 0.3), Vector3(-s * 0.42, 0.05, 0), Vector3(0.07, 0.07, s * 0.8), Vector3.ZERO, "metal")
			_part(n, m_cyl, Color(0.45, 0.25, 0.2), Vector3(-s * 0.7, 0.05, 0), Vector3(0.07, s * 0.55, 0.07), Vector3(0, 0, PI / 2))
		"potion":
			var glass := Color(0.55 + tint, 0.75, 1.0, 0.75)
			_part(n, m_sphere, glass, Vector3(0, s * 0.35, 0), Vector3.ONE * s * 0.75, Vector3.ZERO, "glass")
			_part(n, m_cyl, glass, Vector3(s * 0.45, s * 0.35, 0), Vector3(s * 0.25, s * 0.5, s * 0.25), Vector3(0, 0, PI / 2), "glass")
			_part(n, m_cyl, Color(0.7, 0.5, 0.3), Vector3(s * 0.72, s * 0.35, 0), Vector3(s * 0.28, s * 0.14, s * 0.28), Vector3(0, 0, PI / 2))
			_part(n, m_sphere, Color(0.9, 0.35, 0.6, 0.6), Vector3(s * 1.2, 0.01, s * 0.2), Vector3(s * 1.1, 0.02, s * 0.8), Vector3.ZERO, "glass")
		"scorch":
			var c := Color(0.06, 0.05, 0.06, 0.75)
			_part(n, m_cyl, c, Vector3(0, 0.006, 0), Vector3(s * 1.6, 0.01, s * 1.6), Vector3.ZERO, "", false)
			for i in 6:
				var a := i * TAU / 6.0
				_part(n, m_cyl, c, Vector3(cos(a) * s * 0.75, 0.007, sin(a) * s * 0.75), Vector3(s * 0.7, 0.01, s * 0.7), Vector3.ZERO, "", false)
			_part(n, m_sphere, Color(1.0, 0.45, 0.15, 0.8), Vector3(0, 0.02, 0), Vector3(s * 0.4, 0.03, s * 0.4), Vector3.ZERO, "glow", false)
		"chest":
			var wood := Color(0.55 + tint, 0.35, 0.18)
			_part(n, m_box, wood, Vector3(0, s * 0.45, 0), Vector3(s * 1.6, s * 0.9, s * 1.0))
			_part(n, m_box, wood.darkened(0.3), Vector3(0, s * 0.95, -s * 0.2), Vector3(s * 1.65, s * 0.15, s * 1.05), Vector3(-0.5, 0, 0))
			_part(n, m_box, Color(0.95, 0.8, 0.3), Vector3(0, s * 0.6, s * 0.51), Vector3(s * 0.2, s * 0.25, 0.04), Vector3.ZERO, "metal")
			for i in 4:
				_part(n, m_cyl, Color(1, 0.85, 0.3), Vector3(s * (1.0 + i * 0.25), 0.02, s * (0.4 - i * 0.3)), Vector3(s * 0.3, 0.03, s * 0.3), Vector3.ZERO, "metal")
	return n


func _build_monster(kind: String) -> Node3D:
	var n := Node3D.new()
	match kind:
		"slime":
			_part(n, m_sphere, Color(0.4, 0.8, 0.45, 0.9), Vector3(0, 0.35, 0), Vector3(0.95, 0.7, 0.95), Vector3.ZERO, "glass")
			_part(n, m_sphere, Color(1, 1, 1, 0.5), Vector3(-0.18, 0.55, 0.25), Vector3(0.18, 0.1, 0.1), Vector3.ZERO, "glow", false)
			_eyes(n, Vector3(0, 0.42, 0.4), 0.14, 0.08)
		"skeleton":
			var b := Color(0.94, 0.92, 0.85)
			for sx in [-1.0, 1.0]:
				_part(n, m_cyl, b, Vector3(sx * 0.1, 0.25, 0), Vector3(0.07, 0.5, 0.07))
				_part(n, m_cyl, b, Vector3(sx * 0.28, 0.65, 0.05), Vector3(0.06, 0.45, 0.06), Vector3(0.3, 0, sx * 0.5))
			_part(n, m_cyl, b, Vector3(0, 0.62, 0), Vector3(0.08, 0.4, 0.08))
			for i in 3:
				_part(n, m_box, b, Vector3(0, 0.55 + i * 0.1, 0.02), Vector3(0.36 - i * 0.04, 0.04, 0.2))
			_part(n, m_sphere, b, Vector3(0, 1.05, 0), Vector3(0.5, 0.46, 0.46))
			_part(n, m_box, b, Vector3(0, 0.86, 0.06), Vector3(0.26, 0.12, 0.24))
			for sx in [-1.0, 1.0]:
				_part(n, m_sphere, Color(0.12, 0.08, 0.12), Vector3(sx * 0.11, 1.06, 0.19), Vector3(0.13, 0.13, 0.1), Vector3.ZERO, "", false)
				_part(n, m_sphere, Color(1.0, 0.4, 0.5), Vector3(sx * 0.11, 1.06, 0.22), Vector3.ONE * 0.04, Vector3.ZERO, "glow", false)
		"goblin":
			var g := Color(0.5, 0.72, 0.3)
			_part(n, m_cone, Color(0.5, 0.33, 0.2), Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6))
			_part(n, m_sphere, g, Vector3(0, 0.75, 0), Vector3(0.62, 0.56, 0.56))
			for sx in [-1.0, 1.0]:
				_part(n, m_cone, g, Vector3(sx * 0.4, 0.82, 0), Vector3(0.14, 0.35, 0.1), Vector3(0, 0, -sx * 1.2))
			_eyes(n, Vector3(0, 0.8, 0.24), 0.12, 0.07)
			_part(n, m_cyl, Color(0.5, 0.33, 0.2), Vector3(0.38, 0.6, 0.15), Vector3(0.08, 0.6, 0.08), Vector3(0.4, 0, -0.4))
			_part(n, m_sphere, Color(0.45, 0.3, 0.18), Vector3(0.5, 0.88, 0.27), Vector3.ONE * 0.17)
		"dragon":
			var r := Color(0.85, 0.35, 0.35)
			_part(n, m_sphere, r, Vector3(0, 0.5, 0), Vector3(0.9, 0.8, 0.95))
			_part(n, m_sphere, Color(1.0, 0.8, 0.6), Vector3(0, 0.45, 0.3), Vector3(0.55, 0.55, 0.4))
			_part(n, m_sphere, r, Vector3(0, 1.05, 0.15), Vector3(0.6, 0.55, 0.6))
			_part(n, m_sphere, r.lightened(0.1), Vector3(0, 0.98, 0.42), Vector3(0.36, 0.26, 0.3))
			_eyes(n, Vector3(0, 1.12, 0.38), 0.14, 0.07)
			for sx in [-1.0, 1.0]:
				_part(n, m_cone, Color(1.0, 0.9, 0.7), Vector3(sx * 0.15, 1.4, 0.05), Vector3(0.09, 0.22, 0.09), Vector3(-0.3, 0, -sx * 0.3))
				_part(n, m_box, r.darkened(0.25), Vector3(sx * 0.6, 0.85, -0.15), Vector3(0.7, 0.05, 0.45), Vector3(0, sx * 0.3, sx * 0.5))
			_part(n, m_cone, r, Vector3(0, 0.25, -0.55), Vector3(0.25, 0.6, 0.25), Vector3(-1.2, 0, 0))
	return n


func _build_helper() -> Node3D:
	var n := Node3D.new()
	_part(n, m_sphere, Color(0.55, 0.8, 1.0), Vector3(0, 0.22, 0), Vector3(0.55, 0.42, 0.5))
	_part(n, m_sphere, Color(1, 1, 1, 0.6), Vector3(-0.1, 0.34, 0.15), Vector3(0.1, 0.06, 0.06), Vector3.ZERO, "glow", false)
	# maid headband
	_part(n, m_box, Color.WHITE, Vector3(0, 0.44, 0), Vector3(0.32, 0.06, 0.08))
	for sx in [-1.0, 1.0]:
		_part(n, m_sphere, Color.WHITE, Vector3(sx * 0.12, 0.47, 0), Vector3.ONE * 0.09)
	_eyes(n, Vector3(0, 0.26, 0.22), 0.08, 0.045)
	# tiny duster
	_part(n, m_cyl, Color(0.55, 0.38, 0.22), Vector3(0.3, 0.3, 0.1), Vector3(0.03, 0.3, 0.03), Vector3(0, 0, -0.5))
	_part(n, m_sphere, Color(1.0, 0.7, 0.8), Vector3(0.38, 0.45, 0.1), Vector3.ONE * 0.13)
	return n


func _build_hero() -> Node3D:
	var n := Node3D.new()
	var skin := Color(1.0, 0.85, 0.72)
	for sx in [-1.0, 1.0]:
		_part(n, m_cyl, Color(0.2, 0.2, 0.3), Vector3(sx * 0.1, 0.25, 0), Vector3(0.12, 0.5, 0.12))
	_part(n, m_box, Color(0.25, 0.4, 0.85), Vector3(0, 0.72, 0), Vector3(0.46, 0.5, 0.3))
	_part(n, m_box, Color(0.85, 0.75, 0.35), Vector3(0, 0.5, 0), Vector3(0.48, 0.07, 0.32), Vector3.ZERO, "metal")
	_part(n, m_box, Color(0.85, 0.2, 0.3), Vector3(0, 0.62, -0.2), Vector3(0.5, 0.75, 0.04), Vector3(-0.35, 0, 0))
	_part(n, m_sphere, skin, Vector3(0, 1.2, 0), Vector3(0.44, 0.44, 0.42))
	var hair := Color(0.2, 0.18, 0.25)
	_part(n, m_sphere, hair, Vector3(0, 1.3, -0.04), Vector3(0.48, 0.34, 0.46))
	for i in 6:
		var a := -1.0 + i * 0.4
		_part(n, m_cone, hair, Vector3(sin(a) * 0.18, 1.42, -0.05 + cos(a) * 0.05), Vector3(0.14, 0.3, 0.14), Vector3(-0.5, 0, -a * 0.8))
	_eyes(n, Vector3(0, 1.2, 0.19), 0.09, 0.05)
	hero_sword = Node3D.new()
	hero_sword.position = Vector3(0.32, 0.75, 0.1)
	n.add_child(hero_sword)
	_part(hero_sword, m_box, Color(0.85, 0.9, 1.0), Vector3(0, 0.45, 0), Vector3(0.07, 0.8, 0.02), Vector3.ZERO, "metal")
	_part(hero_sword, m_box, Color(0.9, 0.75, 0.3), Vector3(0, 0.05, 0), Vector3(0.25, 0.05, 0.06), Vector3.ZERO, "metal")
	_part(hero_sword, m_sphere, Color(0.6, 0.9, 1.0), Vector3(0, 0.45, 0), Vector3(0.14, 0.9, 0.14), Vector3.ZERO, "glow", false).material_override = _mat(Color(0.6, 0.9, 1.0, 0.35), "glow")
	return n


func _build_goddess() -> Node3D:
	var root := Node3D.new()
	var n := Node3D.new()  # inner node bobs up and down
	root.add_child(n)
	var hair := Color(1.0, 0.78, 0.86)
	var skin := Color(1.0, 0.88, 0.8)
	_part(n, m_sphere, Color(1.0, 0.95, 0.7, 0.12), Vector3(0, 0.1, 0), Vector3.ONE * 2.6, Vector3.ZERO, "glow", false)
	for sx in [-1.0, 1.0]:
		_part(n, m_sphere, Color(1, 1, 1, 0.8), Vector3(sx * 0.55, 0.45, -0.25), Vector3(0.9, 1.2, 0.12), Vector3(0, sx * 0.4, sx * 0.5), "glass")
	_part(n, m_box, hair, Vector3(0, 0.45, -0.22), Vector3(0.55, 0.9, 0.12))
	_part(n, m_cone, Color(0.97, 0.94, 1.0), Vector3(0, -0.15, 0), Vector3(1.0, 1.2, 1.0))
	_part(n, m_cyl, Color(0.85, 0.7, 1.0), Vector3(0, -0.72, 0), Vector3(1.0, 0.08, 1.0))
	_part(n, m_torus, Color(1.0, 0.8, 0.35), Vector3(0, 0.2, 0), Vector3(0.48, 0.5, 0.48), Vector3.ZERO, "metal")
	_part(n, m_sphere, skin, Vector3(0, 0.7, 0), Vector3(0.5, 0.48, 0.48))
	_part(n, m_sphere, hair, Vector3(0, 0.8, -0.05), Vector3(0.56, 0.48, 0.52))
	_part(n, m_sphere, skin, Vector3(0, 0.68, 0.06), Vector3(0.46, 0.42, 0.42))
	for sx in [-1.0, 1.0]:
		# closed happy eyes and blush
		_part(n, m_torus, Color(0.3, 0.2, 0.3), Vector3(sx * 0.1, 0.7, 0.26), Vector3(0.09, 0.09, 0.09), Vector3(PI / 2, 0, 0), "", false)
		_part(n, m_sphere, Color(1.0, 0.6, 0.65, 0.7), Vector3(sx * 0.16, 0.62, 0.24), Vector3(0.08, 0.04, 0.03), Vector3.ZERO, "", false)
	_part(n, m_torus, Color(1.0, 0.85, 0.3), Vector3(0, 1.12, 0), Vector3(0.42, 0.6, 0.42), Vector3.ZERO, "glow", false)
	_part(n, m_cyl, Color(0.8, 0.65, 0.35), Vector3(0.6, 0.0, 0.15), Vector3(0.05, 1.6, 0.05), Vector3(0, 0, -0.1), "metal")
	_part(n, m_sphere, Color(0.6, 0.9, 1.0), Vector3(0.68, 0.82, 0.15), Vector3.ONE * 0.2, Vector3.ZERO, "glow", false)
	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.92, 0.75)
	light.light_energy = 1.4
	light.omni_range = 6.0
	light.position = Vector3(0, 0.5, 1.0)
	n.add_child(light)
	return root
