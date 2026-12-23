extends Node3D
## The seven parody heroes as chibi figures, built in code after their portraits in Lumina's hero book
## (assets/heroes): big heads, ink lines and watercolor paint. Every hero faces +z.
##
## Use: var m := HeroModel.new(); m.setup("haruto"); add_child(m). The game moves the node, calls animate()
## every frame and swing() for each blow. The meshes are built once per hero and then shared (Nudoruto's copies).

const InkMesh := preload("res://scripts/ink_mesh.gd")
const PaintShader := preload("res://scripts/hero_ink.gdshader")
const LineShader := preload("res://scripts/hero_outline.gdshader")
const GlowShader := preload("res://scripts/glow_sprite.gdshader")

const CLOTH := InkMesh.CLOTH
const ARMOR := InkMesh.ARMOR
const HAIR := InkMesh.HAIR
const GLOW := InkMesh.GLOW
const WET := InkMesh.WET
const FACE := InkMesh.FACE
const METAL := InkMesh.METAL

const SKIN := Color(1.0, 0.91, 0.82)
const GOLD := Color(0.86, 0.66, 0.3)
const SILVER := Color(0.76, 0.77, 0.83)
const PAPER := Color(0.96, 0.92, 0.82)
const LEATHER := Color(0.45, 0.28, 0.17)

const SIZE := 1.1  # whole figure: about 1.7 m up to the top of the hair
const HIP := Vector3(0.105, 0.5, 0)
const SHOULDER := Vector3(0.165, 0.915, 0)
const HEAD := Vector3(0, 1.23, 0.01)
const HEAD_R := Vector3(0.265, 0.245, 0.245)

## Faces after the portraits (see hero_ink.gdshader for the meaning).
const FACES := {
	"ruestella": {"iris_top": Color(0.3, 0.16, 0.48), "iris_bottom": Color(0.62, 0.42, 0.8), "lid": 0.07, "lid_tilt": -0.12, "brow_y": 0.33, "mouth": 0, "lash": Color(0.22, 0.06, 0.08)},
	"haruto": {"iris_top": Color(0.1, 0.22, 0.5), "iris_bottom": Color(0.35, 0.62, 0.9), "lid": 0.4, "brow_y": 0.34, "brow_tilt": -0.3, "mouth": 5, "look": Vector2(-0.03, 0.0)},
	"schlabbert": {"iris_top": Color(0.2, 0.15, 0.22), "iris_bottom": Color(0.45, 0.36, 0.48), "lid": 0.12, "lid_tilt": -0.1, "brow_y": 0.42, "mouth": 0,
		"face_center": Vector2(0, 0.52), "face_size": Vector2(0.32, 0.32), "eye_pos": Vector2(0.44, -0.03), "eye_r": Vector2(0.2, 0.24), "mouth_pos": Vector2(0, -0.42)},
	"nudoruto": {"iris_top": Color(0.2, 0.38, 0.1), "iris_bottom": Color(0.62, 0.8, 0.28), "lid": 0.3, "brow_y": 0.35, "brow_tilt": 0.05, "mouth": 1, "plaster": true},
	"sasuro": {"iris_top": Color(0.25, 0.12, 0.35), "iris_bottom": Color(0.58, 0.4, 0.72), "lid": 0.06, "lid_tilt": 0.28, "brow_y": 0.22, "brow_tilt": 0.55, "mouth": 3},
	"erdbeero": {"iris_top": Color(0.28, 0.14, 0.09), "iris_bottom": Color(0.6, 0.38, 0.24), "lid": 0.07, "lid_tilt": 0.3, "brow_y": 0.23, "brow_tilt": 0.6, "mouth": 2, "plaster": true},
	"inuboro": {"iris_top": Color(0.7, 0.42, 0.08), "iris_bottom": Color(1.0, 0.8, 0.3), "lid": 0.09, "lid_tilt": 0.34, "brow_y": 0.25, "brow_tilt": 0.6, "mouth": 4, "pupil_w": 0.022},
}

static var _built := {}  # hero id -> {part name: mesh}

var id := ""
var body: Node3D  # hops, bounces and turns; the node itself only walks
var paint: ShaderMaterial
var is_slime := false
var status_window: Node3D

var _legs: Array[Node3D] = []
var _arms: Array[Node3D] = []  # [-x, +x]
var _head: Node3D
var _tail: Node3D
var _float: Node3D  # Sasuro's private rain cloud
var _flames: Array[MeshInstance3D] = []
var _bolts: Array[Node3D] = []
var _arm_swing := [0.0, 0.0]  # how much each arm joins in when running
var _weapon := 0  # the arm that strikes
var _strike: Array = [-1.0, 1.4, 0.0]
var _swinging := false
var _wind := 0.0
var _t := 0.0
var _blink_in := 2.0
var _rng := RandomNumberGenerator.new()


func setup(hero_id: String) -> void:
	id = hero_id
	is_slime = id == "schlabbert"
	paint = ShaderMaterial.new()
	paint.shader = PaintShader
	var line := ShaderMaterial.new()
	line.shader = LineShader
	paint.next_pass = line
	for k in FACES[id]:
		paint.set_shader_parameter(k, FACES[id][k])
	if not _built.has(id):
		_rng.seed = hash(id)
		_built[id] = _build_slime() if is_slime else _build_human()
	var parts: Dictionary = _built[id]
	body = Node3D.new()
	add_child(body)
	var figure := Node3D.new()
	figure.scale = Vector3.ONE * SIZE
	body.add_child(figure)
	_show(figure, parts["body"])
	if is_slime:
		return
	for sx in [-1.0, 1.0]:
		var side := "r" if sx > 0 else "l"
		_legs.append(_show(figure, parts["leg_" + side], HIP * Vector3(sx, 1, 1)))
		_arms.append(_show(figure, parts["arm_" + side], SHOULDER * Vector3(sx, 1, 1)))
	_head = _show(figure, parts["head"], HEAD)
	match id:
		"ruestella":
			_arm_swing = [0.25, 0.0]
		"haruto":
			_strike = [0.5, -0.5, 0.0]
			_flames.append(_glow(_arms[0], Color(1.0, 0.35, 0.08), Color(1.0, 0.9, 0.5), 1, Vector3(-0.15, 0.26, 0.3), Vector2(0.44, 0.75), 1.5))
			_glow(_arms[0], Color(1.0, 0.5, 0.15), Color(1.0, 0.8, 0.5), 0, Vector3(-0.15, 0.1, 0.3), Vector2(0.8, 0.8), 0.45)
			_flames.append(_glow(figure, Color(1.0, 0.4, 0.1), Color(1.0, 0.9, 0.5), 1, Vector3(0.24, 0.14, -0.42), Vector2(0.12, 0.2), 1.3))
			_build_status_window()
		"nudoruto":
			_arm_swing = [0.35, 0.0]
			_strike = [-0.8, 1.0, 0.0]
		"sasuro":
			_float = _show(figure, parts["cloud"], Vector3(0, 1.86, 0))
			for k in 2:
				_bolts.append(_show(_float, parts["bolt"], Vector3(-0.07 + 0.16 * k, -0.12, 0.02)))
			_glow(_float, Color(0.6, 0.3, 1.0), Color(0.9, 0.8, 1.0), 0, Vector3(0, -0.15, 0), Vector2(0.6, 0.5), 0.3)
		"erdbeero":
			_weapon = 1
			_strike = [-0.5, 2.2, 0.0]
			_arm_swing = [0.12, 0.0]
		"inuboro":
			_arm_swing = [0.2, 0.35]
			_tail = _show(figure, parts["tail"], Vector3(0, 0.6, -0.13))


## Every frame: running, breathing, blinking. phase drives the steps (same rhythm as the hero's speed).
func animate(delta: float, moving: bool, phase: float) -> void:
	_t += delta
	_wind = lerpf(_wind, 1.0 if moving else 0.15, minf(1.0, delta * 5.0))
	paint.set_shader_parameter("trail", _wind * 0.13)
	(paint.next_pass as ShaderMaterial).set_shader_parameter("trail", _wind * 0.13)
	_blink_in -= delta
	if _blink_in < -0.14:
		_blink_in = randf_range(1.8, 4.5)
	paint.set_shader_parameter("blink", clampf(1.0 - absf(_blink_in + 0.07) / 0.07, 0.0, 1.0))
	if is_slime:
		if _swinging or body.position.y > 0.5:  # squashing a monster, or still dropping in
			return
		var hop := absf(sin(phase * 0.7))
		var squash := (1.0 - hop) * (0.15 if moving else 0.05)
		body.position.y = hop * (0.35 if moving else 0.02)
		body.scale = Vector3(1.0 + squash, 1.0 - squash, 1.0 + squash)
		return
	var step := sin(phase) * _wind if moving else 0.0
	for i in 2:
		var side := 1.0 if i == 0 else -1.0
		_legs[i].rotation.x = lerpf(_legs[i].rotation.x, step * side * 0.75, minf(1.0, delta * 20.0))
		if not (_swinging and i == _weapon):
			_arms[i].rotation.x = lerpf(_arms[i].rotation.x, -step * side * _arm_swing[i] + sin(_t * 1.8) * 0.02, minf(1.0, delta * 14.0))
	if moving and body.position.y < 0.3:
		body.position.y = absf(sin(phase)) * 0.06
	body.rotation.x = lerpf(body.rotation.x, 0.09 if moving else 0.0, minf(1.0, delta * 6.0))
	_head.rotation.z = sin(_t * 1.1) * 0.025 + step * 0.04
	_head.rotation.x = sin(_t * 1.7) * 0.015 - body.rotation.x * 0.7
	if _tail:
		_tail.rotation.y = sin(_t * (13.0 if moving else 7.0)) * 0.4  # he is NOT a dog
	if _float:
		_float.position.y = 1.86 + sin(_t * 1.5) * 0.025
		for k in 2:
			_bolts[k].visible = _swinging or fmod(_t + k * 0.9, 1.9) < 0.22


## One blow with the hero's own weapon.
func swing() -> void:
	_swinging = true
	var tw := create_tween()
	if is_slime:
		tw.tween_property(body, "scale", Vector3(1.3, 0.7, 1.3), 0.1)
		tw.tween_property(body, "scale", Vector3.ONE, 0.2)
	elif id == "sasuro":  # doesn't even uncross his arms, his cloud does the work
		tw.tween_property(_float, "scale", Vector3.ONE * 1.6, 0.08)
		tw.tween_interval(0.14)
		tw.tween_property(_float, "scale", Vector3.ONE, 0.2)
	else:
		var turn := 0.35 if _weapon == 0 else -0.35
		tw.tween_property(_arms[_weapon], "rotation:x", _strike[0], 0.1)
		tw.parallel().tween_property(body, "rotation:y", -turn, 0.1)
		tw.tween_property(_arms[_weapon], "rotation:x", _strike[1], 0.12)
		tw.parallel().tween_property(body, "rotation:y", turn, 0.12)
		tw.tween_property(_arms[_weapon], "rotation:x", _strike[2], 0.2)
		tw.parallel().tween_property(body, "rotation:y", 0.0, 0.2)
		if id == "haruto":
			var flame := _flames[0]
			var small := flame.scale
			var tw2 := create_tween()
			tw2.tween_property(flame, "scale", small * 1.9, 0.15)
			tw2.tween_property(flame, "scale", small, 0.3)
	tw.tween_callback(func(): _swinging = false)


## Rüstella's armor change: silver, gold, black, pink...
func set_armor(tint: Color) -> void:
	paint.set_shader_parameter("armor_tint", tint)


func _show(parent: Node3D, mesh: Mesh, at := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = paint
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 0.3
	parent.add_child(mi)
	return mi


func _glow(parent: Node3D, c: Color, core: Color, mode: int, at: Vector3, size: Vector2, strength: float) -> MeshInstance3D:
	var m := ShaderMaterial.new()
	m.shader = GlowShader
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("core", core)
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("strength", strength)
	var mi := MeshInstance3D.new()
	mi.mesh = QuadMesh.new()
	mi.material_override = m
	mi.position = at
	mi.scale = Vector3(size.x, size.y, 1)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Haruto's status window: pops up when he shouts "Status!"
func _build_status_window() -> void:
	status_window = Node3D.new()
	status_window.position = Vector3(0.8, 1.5, 0.2)
	status_window.visible = false
	add_child(status_window)
	var pane := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.9, 0.6, 0.02)
	pane.mesh = box
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.3, 0.6, 1.0, 0.55)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pane.material_override = m
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	status_window.add_child(pane)
	var text := Label3D.new()
	text.text = "STATUS\nLevel: 999\nHP: ∞   MP: ∞\nSkill: Übertreiben"
	text.font_size = 32
	text.pixel_size = 0.0035
	text.position = Vector3(0, 0, 0.02)
	text.modulate = Color(0.9, 0.97, 1.0)
	status_window.add_child(text)


# ---------------------------------------------------------------- shared body parts

func _build_human() -> Dictionary:
	var parts := {}
	for part: String in ["body", "leg_l", "leg_r", "arm_l", "arm_r", "head"]:
		parts[part] = InkMesh.new()
	parts["head"].ball(Vector3.ZERO, HEAD_R * 2.0, SKIN, FACE, Vector3.ZERO, 28)
	for sx in [-1.0, 1.0]:  # ears
		parts["head"].ball(Vector3(sx * 0.262, -0.07, -0.02), Vector3(0.06, 0.11, 0.08), SKIN)
	parts["body"].tube([Vector3(0, 0.9, 0), Vector3(0, 1.04, 0)], [0.055, 0.05], SKIN)
	call("_build_" + id, parts)
	for part in parts:
		parts[part] = parts[part].commit()
	return parts


## Arm from the shoulder over the elbow to the hand (in shoulder space). Bare below the sleeve.
func _arm(b: InkMesh, elbow: Vector3, wrist: Vector3, sleeve: Color, r := 0.062, bare := 0.0, hand := SKIN) -> void:
	if bare > 0.0:
		b.tube([elbow, wrist], [0.04, 0.034], hand)
		var cuff := elbow.lerp(wrist, 1.0 - bare)
		b.tube([Vector3(0, 0, 0), elbow, cuff], [r, r * 0.95, r], sleeve)
	else:
		b.tube([Vector3(0, 0, 0), elbow, wrist], [r, r * 0.95, r * 0.85], sleeve)
	var dir := (wrist - elbow).normalized()
	b.ball(wrist + dir * 0.03, Vector3(0.085, 0.085, 0.085), hand)


## A wide kimono sleeve hanging from the forearm, with a pale lining.
func _wide_sleeve(b: InkMesh, elbow: Vector3, wrist: Vector3, c: Color, lining: Color, stitches := false) -> void:
	var dir := (wrist - elbow).normalized()
	var down := (Vector3.DOWN - dir * Vector3.DOWN.dot(dir)).normalized()
	var side := dir.cross(down)
	b.tube([Vector3.ZERO, elbow * 0.6, elbow], [0.07, 0.085, 0.085], c)
	for inner in 2:
		b.cloth(func(u: float, v: float) -> Vector3:
			var a := u * TAU
			var r := lerpf(0.07, 0.085, v) - inner * 0.014
			var drop := maxf(0.0, cos(a)) * v * 0.15
			return elbow.lerp(wrist, v * (0.86 - inner * 0.03) - 0.12) + side * sin(a) * r + down * (cos(a) * r + drop), 14, 5, c if inner == 0 else lining, 0.35, true)
	if stitches:
		for k in 7:
			var a := (k - 3) * 0.42
			var at := elbow.lerp(wrist, 0.66) + side * sin(a) * 0.09 + down * (cos(a) * 0.09 + maxf(0.0, cos(a)) * 0.12)
			b.line = 0.0
			b.ball(at, Vector3(0.012, 0.03, 0.012), PAPER, CLOTH, Vector3(0, 0, a), 6)
			b.line = 1.0


func _strands(c: Color, light: Color) -> Callable:
	# painted hair: dark at the root, a shine band, thin dark edges
	var shine := _rng.randf_range(0.2, 0.42)
	var tone := _rng.randf_range(0.9, 1.06)
	return func(u: float, v: float) -> Color:
		var k := c.darkened(0.22).lerp(c, smoothstep(0.0, 0.3, v)).lerp(c.darkened(0.12), smoothstep(0.7, 1.0, v))
		k = k.lerp(light, (1.0 - smoothstep(0.03, 0.09, absf(v - shine))) * 0.75)
		k = k.darkened(0.16 * absf(sin(u * TAU)))
		return Color(k.r * tone, k.g * tone, k.b * tone)


## Point on the head: az 0 = front, + = towards +x, el 90 = top of the head; k = distance (1 = skin).
func _on_head(az: float, el: float, k := 1.0) -> Vector3:
	var a := deg_to_rad(az)
	var e := deg_to_rad(el)
	return Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e)) * HEAD_R * k


## One lock of hair: runs over the head from el0 to el1, then leaves it with "tip".
func _lock(b: InkMesh, az: float, el0: float, el1: float, w: float, tip: Vector3, c: Color, light: Color, k := 1.13, az_shift := 0.0, flow := 0.25) -> void:
	var pts := []
	for i in 4:
		var t := i / 3.0
		pts.append(_on_head(az + az_shift * t, lerpf(el0, el1, t), lerpf(k - 0.04, k + 0.03, t)))
	pts.append(pts[-1] + tip * 0.55 + (pts[-1] - pts[-2]) * 0.3)
	pts.append(pts[3] + tip + (pts[3] - pts[2]) * 0.25)
	var out := _on_head(az + az_shift, (el0 + el1) * 0.5)
	b.tube(pts, [w * 0.55, w * 0.95, w, w * 0.85, w * 0.5, 0.004], _strands(c, light), HAIR, flow, 0.45, out, 8, 13)


## The hair on the skull. hairline = lowest elevation in front; the sides and the back go lower.
func _cap(b: InkMesh, c: Color, light: Color, hairline := 34.0, back := -45.0, k := 1.1) -> void:
	b.grid(func(u: float, v: float) -> Vector3:
		var az := u * 360.0
		var front := smoothstep(-0.1, 0.75, cos(deg_to_rad(az)))
		return _on_head(az, lerpf(90.0, lerpf(back, hairline, front), minf(v * 1.12, 1.0)), k if v < 0.95 else 0.9), 26, 12, func(u: float, v: float) -> Color:
			var s := c.darkened(0.12 + 0.1 * sin(u * TAU * 13.0))
			return s.lerp(light, 0.35 * (1.0 - smoothstep(0.05, 0.12, absf(v - 0.42 + 0.03 * sin(u * TAU * 7.0))))), HAIR)


## Messy boys' hair: layers of pointed locks all around, bangs in front.
func _messy_hair(b: InkMesh, c: Color, light: Color, spike := 1.0, bangs: Array = []) -> void:
	_cap(b, c, light)
	# lower layer: around the sides and the back
	for i in 14:
		var az := 60.0 + i * (240.0 / 13.0)
		var out := _on_head(az, 0.0).normalized()
		_lock(b, az, 50.0, -12.0 - 14.0 * _rng.randf(), 0.058, out * (0.045 + 0.05 * _rng.randf()) * spike + Vector3(0, -0.06, 0), c, light, 1.12, _rng.randf_range(-12, 12))
	# middle layer: longer, the tips stick out sideways
	for i in 13:
		var az := 50.0 + i * (260.0 / 12.0) + _rng.randf_range(-6, 6)
		var out := _on_head(az, 0.0).normalized()
		_lock(b, az, 82.0, 4.0 + _rng.randf_range(-8, 10), 0.062, out * (0.08 + 0.06 * _rng.randf()) * spike + Vector3(0, -0.045 + _rng.randf_range(0.0, 0.07) * spike, 0), c, light, 1.17, _rng.randf_range(-20, 20))
	# crown: tousled, falling over the other layers
	for i in 11:
		var az := i * 32.7 + _rng.randf_range(-8, 8)
		var out := _on_head(az, 0.0).normalized()
		_lock(b, az, 88.0, 40.0 + _rng.randf_range(-8, 8), 0.058, out * 0.105 * spike + Vector3(0, -0.02 + _rng.randf_range(0.0, 0.05) * spike, 0), c, light, 1.2, _rng.randf_range(-28, 28))
	if bangs.is_empty():
		bangs = [[-60, -22, 0.05, -0.02], [-46, -2, 0.05, -0.03], [-28, 10, 0.05, -0.02], [-11, -4, 0.05, 0.02], [4, -8, 0.046, 0.0], [20, 6, 0.05, 0.03], [36, 10, 0.05, 0.03], [49, -4, 0.05, 0.03], [61, -22, 0.05, 0.02]]
	for a in bangs:
		_lock(b, a[0], 74.0, a[1] + 18.0, a[2], Vector3(a[3], -0.075, 0.004), c, light, 1.16, a[3] * 300.0, 0.12)


## The cheeky single hair on top.
func _ahoge(b: InkMesh, c: Color, light: Color, side := 1.0, size := 1.0) -> void:
	var top := Vector3(0, HEAD_R.y * 1.1, 0)
	b.tube([top, top + Vector3(-0.03 * side, 0.1, 0) * size, top + Vector3(0.05 * side, 0.17, 0.02) * size, top + Vector3(0.15 * side, 0.13, 0.03) * size, top + Vector3(0.18 * side, 0.06, 0.03) * size],
		[0.02, 0.024, 0.024, 0.016, 0.003], _strands(c, light), HAIR, 0.3, 0.6, Vector3(0, 0, 1), 6, 12)


func _strawberry(b: InkMesh, at: Vector3, s: float) -> void:
	b.tube([at + Vector3(0, 0.5, 0) * s, at, at - Vector3(0, 0.6, 0) * s], [0.36 * s, 0.5 * s, 0.1 * s], func(u: float, v: float) -> Color:
		return Color(0.95, 0.75, 0.5) if sin(u * TAU * 4.0) * sin(v * 22.0) > 0.86 else Color(0.85, 0.14, 0.12), CLOTH, 0.0, 1.0, Vector3.ZERO, 12, 8)
	for i in 5:
		var a := i * TAU / 5.0
		var o := Vector3(sin(a), 0, cos(a))
		b.tube([at + Vector3(0, 0.6, 0) * s, at + (o * 0.28 + Vector3(0, 0.68, 0)) * s, at + (o * 0.55 + Vector3(0, 0.5, 0)) * s], [0.06 * s, 0.13 * s, 0.01], Color(0.33, 0.52, 0.2), CLOTH, 0.0, 0.4, Vector3.UP, 6)


## Turns shapes that were built along +y into the given direction. wide = where their x axis should point.
func _aim(at: Vector3, dir: Vector3, wide: Vector3) -> Transform3D:
	var y := dir.normalized()
	var x := (wide - y * wide.dot(y)).normalized()
	return Transform3D(Basis(x, y, x.cross(y)), at)


## Leg with a trouser of any width; returns where the ankle is (hip space).
func _trouser(b: InkMesh, radii: Array, c: Color, end_y := -0.44) -> void:
	var pts := []
	for i in radii.size():
		pts.append(Vector3(0, lerpf(0.02, end_y, float(i) / (radii.size() - 1)), 0))
	b.tube(pts, radii, func(u: float, v: float) -> Color: return c.darkened(0.14 * (0.5 + 0.5 * sin(u * TAU * 3.0 + v * 5.0))), CLOTH, 0.0, 0.95, Vector3(0, 0, 1), 14)


func _sandal(b: InkMesh, strap: Color) -> void:
	var straw := Color(0.8, 0.65, 0.4)
	b.tube([Vector3(0, -0.36, 0), Vector3(0, -0.45, 0)], [0.04, 0.036], SKIN)
	b.ball(Vector3(0, -0.452, 0.045), Vector3(0.09, 0.055, 0.17), SKIN)
	for i in 4:
		b.ball(Vector3(-0.03 + i * 0.02, -0.46, 0.125), Vector3(0.024, 0.028, 0.03), SKIN, CLOTH, Vector3.ZERO, 6)
	b.grid(func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r: float = [0.0, 1.0, 1.0, 0.0][roundi(v * 3)]
		return Vector3(sin(a) * 0.06 * r, -0.476 if v < 0.5 else -0.5, 0.045 + cos(a) * 0.118 * r), 14, 3, func(u: float, _v: float) -> Color: return straw.darkened(0.15 * (0.5 + 0.5 * sin(u * TAU * 12.0))))
	for sx in [-1.0, 1.0]:
		b.tube([Vector3(0, -0.44, 0.11), Vector3(sx * 0.03, -0.42, 0.06), Vector3(sx * 0.052, -0.465, 0.0)], [0.011, 0.012, 0.011], strap, CLOTH, 0.0, 1.0, Vector3.ZERO, 6)


## A round collar of cloth lying on the shoulders (cloaks, neckerchiefs).
func _shawl(b: InkMesh, c: Color, r: float, top: float, drop: float) -> void:
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var k := lerpf(0.075, r, sqrt(v))
		var fold := sin(a * 7.0 + v * 2.0) * 0.012 * v
		return Vector3(sin(a) * (k * 1.12 + fold), top - drop * v * v + 0.015 * sin(v * 9.0), cos(a) * (k * 0.86 + fold)), 26, 6, func(u: float, v: float) -> Color: return c.darkened(0.2 * (0.5 + 0.5 * sin(u * TAU * 7.0 + v * 2.0))), 0.0, true)


## A long cape from the shoulders. spread = half opening angle at the hem in degrees.
func _cape(b: InkMesh, c: Color, top: float, bottom: float, r0: float, r1: float, spread: float, color_fn := Callable()) -> void:
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := PI + deg_to_rad(spread) * lerpf(0.85, 1.0, v) * (u * 2.0 - 1.0)
		var r := lerpf(r0, r1, pow(v, 0.65)) * (1.0 + 0.09 * v * sin(u * TAU * 4.5))
		return Vector3(sin(a) * r * 1.1, lerpf(top, bottom, v) + 0.02 * sin(u * TAU * 4.5) * v, cos(a) * r * 0.95), 30, 9,
		color_fn if color_fn.is_valid() else func(u: float, v: float) -> Color: return c.darkened(0.28 * v * (0.5 - 0.5 * sin(u * TAU * 4.5))), 1.0)


# ---------------------------------------------------------------- the heroes

func _build_ruestella(p: Dictionary) -> void:
	var red := Color(0.76, 0.15, 0.14)
	var light := Color(0.97, 0.5, 0.42)
	var navy := Color(0.24, 0.25, 0.47)
	var b: InkMesh = p["body"]
	# breastplate, waist, gorget
	b.lathe([Vector2(0.07, 1.0), Vector2(0.12, 0.96), Vector2(0.16, 0.88), Vector2(0.158, 0.8), Vector2(0.12, 0.7), Vector2(0.125, 0.62), Vector2(0.15, 0.56)], Vector2(1.05, 0.82), SILVER, ARMOR)
	for sx in [-1.0, 1.0]:
		b.ball(Vector3(sx * 0.055, 0.86, 0.09), Vector3(0.12, 0.12, 0.1), SILVER, ARMOR)
	b.ring(Vector3(0, 1.0, 0), Vector2(0.07, 0.065), 0.03, 0.012, GOLD, METAL)
	b.ring(Vector3(0, 0.71, 0), Vector2(0.122, 0.097), 0.025, 0.012, GOLD, METAL)
	_strawberry(b, Vector3(0, 0.93, 0.135), 0.042)
	# navy skirt with a golden line
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := lerpf(0.13, 0.29, pow(v, 0.8)) * (1.0 + sin(a * 11.0) * 0.07 * v)
		return Vector3(sin(a) * r, lerpf(0.63, 0.38, v), cos(a) * r * 0.9), 66, 16, func(u: float, v: float) -> Color:
			return GOLD if v > 0.8 and v < 0.89 else navy.darkened(0.3 * (0.5 - 0.5 * sin(u * TAU * 11.0))), 0.3, true)
	# hip plates, two layers with golden rims
	for a0: float in [-90.0, -38.0, 38.0, 90.0, 180.0]:
		for layer in 2:
			b.cloth(func(u: float, v: float) -> Vector3:
				var a := deg_to_rad(a0 + (u - 0.5) * 48.0 * (1.0 + v * 0.1))
				var y0 := 0.62 - layer * 0.075
				var r := lerpf(0.15 + layer * 0.035, 0.205 + layer * 0.035, v) + 0.012 * (1 - layer)
				return Vector3(sin(a) * r, y0 - v * (0.1 + 0.025 * (1.0 - absf(u * 2.0 - 1.0))), cos(a) * r * 0.9), 8, 5, func(u: float, v: float) -> Color:
					return GOLD if v > 0.85 or u < 0.08 or u > 0.92 else SILVER, 0.0, false, 0.018, ARMOR)
	for side: String in ["leg_l", "leg_r"]:
		var l: InkMesh = p[side]
		l.tube([Vector3(0, 0.02, 0), Vector3(0, -0.14, 0)], [0.07, 0.066], SILVER.darkened(0.25), ARMOR)
		l.lathe([Vector2(0.082, -0.1), Vector2(0.086, -0.15), Vector2(0.07, -0.21)], Vector2(1, 1.05), SILVER, ARMOR)
		l.lathe([Vector2(0.07, -0.2), Vector2(0.078, -0.28), Vector2(0.062, -0.4)], Vector2(1, 1.05), SILVER, ARMOR)
		l.ball(Vector3(0, -0.19, 0.055), Vector3(0.12, 0.13, 0.08), SILVER, ARMOR)  # knee
		l.ring(Vector3(0, -0.1, 0), Vector2(0.08, 0.084), 0.02, 0.01, GOLD, METAL)
		l.ring(Vector3(0, -0.245, 0), Vector2(0.073, 0.077), 0.018, 0.01, GOLD, METAL)
		l.ring(Vector3(0, -0.4, 0), Vector2(0.063, 0.066), 0.02, 0.012, GOLD, METAL)
		for k in 3:
			l.ball(Vector3(0, -0.455, 0.0 + k * 0.045), Vector3(0.125 - k * 0.012, 0.1 - k * 0.018, 0.12), SILVER, ARMOR)
	# the shoulders are far too big, of course
	for side: String in ["arm_l", "arm_r"]:
		var sx := -1.0 if side == "arm_l" else 1.0
		var m: InkMesh = p[side]
		for layer in 3:
			m.xf = Transform3D(Basis.from_euler(Vector3(0, 0, sx * 0.55)), Vector3(sx * 0.02, 0.02, 0))
			m.cloth(func(u: float, v: float) -> Vector3:
				var a := u * TAU
				var e := v * (1.25 - layer * 0.05)
				var r := 0.118 - layer * 0.012
				return Vector3(sin(a) * sin(e) * r, cos(e) * r - layer * 0.045, cos(a) * sin(e) * r * 1.1), 18, 6, func(_u: float, v: float) -> Color:
					return GOLD if v > 0.84 else SILVER, 0.0, true, 0.014, ARMOR)
			m.xf = Transform3D.IDENTITY
	# sword arm with a gauntlet
	var arm: InkMesh = p["arm_l"]
	var hand := Vector3(-0.1, -0.23, 0.2)
	_gauntlet(arm, Vector3(-0.07, -0.21, 0.0), hand)
	arm.xf = _aim(hand + Vector3(-0.01, -0.01, 0.04), Vector3(-0.22, 1, 0.35), Vector3(1, 0, 0.2))
	_sword(arm)
	arm.xf = Transform3D.IDENTITY
	# the other one carries what really matters
	arm = p["arm_r"]
	var plate := Vector3(-0.04, -0.1, 0.25)
	_gauntlet(arm, Vector3(0.07, -0.2, 0.05), plate + Vector3(0.02, -0.035, -0.03))
	arm.xf = Transform3D(Basis.IDENTITY, plate)
	arm.lathe([Vector2(0.135, 0.02), Vector2(0.13, 0.012), Vector2(0.07, -0.008), Vector2(0.05, -0.01)], Vector2.ONE, PAPER)
	arm.line = 0.0
	arm.ring(Vector3(0, 0.02, 0), Vector2(0.125, 0.125), 0.008, 0.01, Color(0.85, 0.45, 0.42))
	arm.line = 1.0
	var cake := [Vector2(-0.07, 0.07), Vector2(0.085, 0.0), Vector2(-0.07, -0.07)]
	for k in 5:
		var h: float = [0.034, 0.02, 0.034, 0.02, 0.022][k]
		var y: float = [0.035, 0.062, 0.089, 0.116, 0.136][k]
		var tone: Color = [Color(0.93, 0.76, 0.43), Color(0.9, 0.35, 0.33), Color(0.93, 0.76, 0.43), PAPER, Color(1.0, 0.97, 0.92)][k]
		arm.xf = Transform3D(Basis.from_euler(Vector3(PI / 2, 0, 0)).rotated(Vector3.UP, 2.2).scaled(Vector3.ONE * (1.06 if k == 4 else 1.0)), plate + Vector3(0, y, 0))
		arm.plate(cake, h, tone)
	arm.xf = Transform3D(Basis.IDENTITY, plate)
	for k in 5:
		arm.ball(Vector3(cos(k * 1.26) * 0.035 + 0.02, 0.15, sin(k * 1.26) * 0.03), Vector3(0.04, 0.03, 0.04), Color(1.0, 0.97, 0.92), CLOTH, Vector3.ZERO, 8)
	_strawberry(arm, Vector3(0.02, 0.185, 0), 0.05)
	arm.xf = Transform3D.IDENTITY
	# hair: a long scarlet mane down to the knees
	var h: InkMesh = p["head"]
	_cap(h, red, light, 38.0, -50.0, 1.12)
	for i in 17:
		var az := 78.0 + i * (204.0 / 16.0)
		var out := _on_head(az, 0.0).normalized()
		var len := 0.76 - 0.16 * absf(i - 8) / 8.0 + _rng.randf_range(-0.1, 0.06)
		var wide := 1.0 + 0.16 * (i % 2) + _rng.randf_range(-0.05, 0.05)
		var pts := [_on_head(az, 66.0, 1.1), _on_head(az, 20.0, 1.2), _on_head(az, -25.0, 1.24) + out * 0.02,
			Vector3(out.x * 0.29 * wide, -0.22 - len * 0.3, out.z * 0.2 * wide - 0.1), Vector3(out.x * 0.35 * wide, -0.22 - len * 0.62, out.z * 0.19 * wide - 0.13),
			Vector3(out.x * 0.34 * wide + _rng.randf_range(-0.09, 0.09), -0.22 - len, out.z * 0.26 - 0.14)]
		h.tube(pts, [0.04, 0.07, 0.076, 0.07, 0.048, 0.003], _strands(red, light), HAIR, 0.7, 0.45, out, 8, 16)
	for sx in [-1.0, 1.0]:  # locks beside the face, over the shoulders
		h.tube([_on_head(sx * 58, 60, 1.12), _on_head(sx * 70, 10, 1.2), _on_head(sx * 72, -35, 1.22), Vector3(sx * 0.235, -0.3, 0.1), Vector3(sx * 0.2, -0.45, 0.13)], [0.04, 0.055, 0.05, 0.036, 0.004], _strands(red, light), HAIR, 0.3, 0.5, Vector3(sx, 0, 0.6), 8, 13)
		_lock(h, sx * 95, 50, 0, 0.05, Vector3(sx * 0.1, -0.12, 0.02), red, light, 1.2)
	for a: Array in [[-56, -24, 0.056, -0.04], [-40, -12, 0.058, -0.045], [-22, -10, 0.058, -0.035], [-6, -10, 0.054, -0.02], [10, -2, 0.05, 0.0], [28, 4, 0.05, 0.05], [44, -8, 0.054, 0.05], [58, -24, 0.05, 0.03]]:
		_lock(h, a[0], 78.0, a[1] + 20.0, a[2], Vector3(a[3], -0.075, 0.004), red, light, 1.17, a[3] * 220.0, 0.12)
	_ahoge(h, red, light, 1.0, 1.05)
	h.line = 0.0
	h.ball(Vector3(-0.055, -0.155, 0.205), Vector3(0.014, 0.012, 0.012), Color(0.85, 0.6, 0.25), CLOTH, Vector3.ZERO, 6)  # a crumb
	h.line = 1.0


func _gauntlet(m: InkMesh, elbow: Vector3, wrist: Vector3) -> void:
	m.tube([Vector3.ZERO, elbow], [0.05, 0.05], SILVER.darkened(0.3), ARMOR)
	m.ball(elbow, Vector3(0.12, 0.12, 0.12), SILVER, ARMOR)
	m.tube([elbow, wrist], [0.058, 0.048], SILVER, ARMOR)
	var dir := (wrist - elbow).normalized()
	m.tube([wrist - dir * 0.02, wrist], [0.057, 0.057], GOLD, METAL)
	m.ball(wrist + dir * 0.035, Vector3(0.09, 0.09, 0.09), SILVER.darkened(0.1), ARMOR)


func _sword(m: InkMesh) -> void:
	m.tube([Vector3(0, -0.1, 0), Vector3(0, 0.07, 0)], [0.02, 0.02], LEATHER)
	m.ball(Vector3(0, -0.12, 0), Vector3(0.055, 0.055, 0.055), GOLD, METAL)
	m.box(Vector3(0, 0.09, 0), Vector3(0.24, 0.035, 0.04), GOLD, METAL)
	m.box(Vector3(0, 0.09, 0), Vector3(0.05, 0.05, 0.055), GOLD, METAL, Vector3(0, 0, PI / 4))
	for sx in [-1.0, 1.0]:
		m.ball(Vector3(sx * 0.125, 0.09, 0), Vector3(0.05, 0.05, 0.05), GOLD, METAL, Vector3.ZERO, 8)
	m.grid(func(u: float, v: float) -> Vector3:
		var w: float = [0.0, 0.048, 0.045, 0.036, 0.0][roundi(v * 4)]
		var y: float = [0.1, 0.1, 0.4, 0.76, 0.88][roundi(v * 4)]
		return Vector3(sin(u * TAU) * w, y, cos(u * TAU) * w * 0.28), 4, 4, SILVER.lightened(0.15), METAL, 0.0, true)
	# a tea towel over the guard
	m.cloth(func(u: float, v: float) -> Vector3:
		return Vector3(-0.095 + u * 0.075, 0.112 - v * 0.2 - 0.01 * sin(u * 9.0), 0.028 + 0.008 * sin(u * 12.0) + v * 0.01), 6, 8, func(_u: float, v: float) -> Color:
			return Color(0.8, 0.3, 0.27) if absf(v - 0.8) < 0.07 else PAPER, 0.15)


func _build_haruto(p: Dictionary) -> void:
	var hair := Color(0.28, 0.26, 0.34)
	var light := Color(0.72, 0.7, 0.84)
	var navy := Color(0.29, 0.28, 0.4)
	var grey := Color(0.32, 0.3, 0.35)
	var green := Color(0.44, 0.46, 0.26)
	var shirt := Color(0.95, 0.93, 0.9)
	var b: InkMesh = p["body"]
	b.lathe([Vector2(0.06, 1.0), Vector2(0.12, 0.95), Vector2(0.135, 0.85), Vector2(0.125, 0.7), Vector2(0.135, 0.52), Vector2(0.12, 0.47)], Vector2(1.05, 0.8), func(_u: float, v: float) -> Color: return grey if v > 0.86 else shirt)
	# open school blazer with golden buttons
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := deg_to_rad(lerpf(24, 336, u) + (lerpf(14, -4, v) if u < 0.5 else -lerpf(14, -4, v)) * absf(u - 0.5) * 2.0)
		var r := lerpf(0.09, 0.158, minf(1.0, v * 4.0)) + v * 0.022
		return Vector3(sin(a) * r * 1.06, lerpf(0.985, 0.47, v), cos(a) * r * 0.86), 40, 24, func(u: float, v: float) -> Color:
			return Color(0.6, 0.55, 0.5) if u < 0.03 or u > 0.97 or v > 0.965 else navy, 0.1, false, 0.018)
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.115, 0.6, 0.128), Vector3(0.075, 0.035, 0.02), navy.darkened(0.15), CLOTH, Vector3(0, sx * 0.55, sx * 0.06))
		b.plate([Vector2(sx * 0.01, 0.995), Vector2(sx * 0.07, 1.0), Vector2(sx * 0.06, 0.94)], 0.03, shirt)
		b.tube([Vector3(sx * 0.02, 0.985, 0.07), Vector3(sx * 0.075, 0.985, 0.05)], [0.02, 0.024], shirt)
	for y in [0.7, 0.62]:
		b.ball(Vector3(-0.075, y, 0.142), Vector3(0.028, 0.028, 0.016), GOLD, METAL, Vector3.ZERO, 8)
	b.xf = Transform3D(Basis.from_euler(Vector3(-0.07, 0, 0)), Vector3(0, 0.96, 0.105))
	b.plate([Vector2(-0.022, 0.015), Vector2(0.022, 0.015), Vector2(0.016, -0.025), Vector2(-0.016, -0.025)], 0.03, Color(0.2, 0.32, 0.6))
	b.plate([Vector2(-0.015, -0.02), Vector2(0.015, -0.02), Vector2(0.036, -0.25), Vector2(0, -0.3), Vector2(-0.036, -0.25)], 0.018, Color(0.23, 0.37, 0.66))
	b.xf = Transform3D.IDENTITY
	# the green traveller's cloak, slightly on fire
	_cape(b, green, 0.99, 0.09, 0.2, 0.42, 88.0, func(u: float, v: float) -> Color:
		var c := green.darkened(0.28 * v * (0.5 - 0.5 * sin(u * TAU * 4.5)))
		var burn := Vector2((u - 0.2) * 3.2, (v - 1.0) * 1.9).length()
		return c.lerp(Color(0.1, 0.07, 0.06), 1.0 - smoothstep(0.24, 0.42, burn)))
	_shawl(b, green, 0.2, 1.01, 0.12)
	b.ball(Vector3(-0.09, 0.95, 0.14), Vector3(0.05, 0.05, 0.025), GOLD, METAL)
	for side: String in ["leg_l", "leg_r"]:
		var l: InkMesh = p[side]
		_trouser(l, [0.085, 0.078, 0.07, 0.068], grey)
		# sneakers
		l.ball(Vector3(0, -0.45, 0.03), Vector3(0.115, 0.085, 0.2), Color(0.27, 0.27, 0.36))
		l.ball(Vector3(0, -0.462, 0.105), Vector3(0.1, 0.06, 0.09), shirt)
		l.ball(Vector3(0, -0.485, 0.035), Vector3(0.13, 0.035, 0.24), shirt)
		for k in 3:
			l.tube([Vector3(-0.03, -0.42 - k * 0.008, 0.06 + k * 0.02), Vector3(0.03, -0.415 - k * 0.008, 0.055 + k * 0.02)], [0.007, 0.007], shirt, CLOTH, 0.0, 1.0, Vector3.ZERO, 5)
	# one hand holds the "ganz normale" fireball, the other scratches his head
	var arm: InkMesh = p["arm_l"]
	_arm(arm, Vector3(-0.09, -0.15, 0.08), Vector3(-0.14, -0.13, 0.24), navy, 0.058)
	arm.tube([Vector3(-0.134, -0.133, 0.225), Vector3(-0.14, -0.13, 0.25)], [0.055, 0.055], shirt)
	for k in 4:
		var o := Vector3(-0.045 + k * 0.03, 0, 0)
		arm.tube([Vector3(-0.15, -0.12, 0.3) + o, Vector3(-0.155, -0.11, 0.34) + o * 1.3, Vector3(-0.155, -0.085, 0.36) + o * 1.4], [0.016, 0.014, 0.01], SKIN, CLOTH, 0.0, 1.0, Vector3.ZERO, 6)
	arm.ball(Vector3(-0.15, -0.045, 0.3), Vector3(0.13, 0.13, 0.13), Color(1.0, 0.62, 0.2), GLOW)
	arm = p["arm_r"]
	_arm(arm, Vector3(0.23, 0.1, -0.02), Vector3(0.17, 0.3, -0.05), navy, 0.058)
	arm.tube([Vector3(0.178, 0.27, -0.045), Vector3(0.17, 0.3, -0.05)], [0.056, 0.054], shirt)
	for k in 2:
		arm.ball(Vector3(0.235, 0.21 + k * 0.035, 0.0), Vector3(0.022, 0.022, 0.022), GOLD, METAL, Vector3.ZERO, 6)
	var h: InkMesh = p["head"]
	_messy_hair(h, hair, light, 1.1)
	_ahoge(h, hair, light, 1.0, 0.95)
	h.tube([Vector3(0.2, 0.045, 0.21), Vector3(0.205, -0.0, 0.215)], [0.004, 0.02], Color(0.85, 0.94, 1.0), WET)  # drop of sweat


func _build_nudoruto(p: Dictionary) -> void:
	var hair := Color(0.93, 0.72, 0.32)
	var light := Color(1.0, 0.92, 0.62)
	var orange := Color(0.9, 0.46, 0.16)
	var seam := Color(0.98, 0.68, 0.3)
	var shirt := Color(0.93, 0.89, 0.8)
	var dark := Color(0.29, 0.25, 0.28)
	var scarf := Color(0.62, 0.16, 0.16)
	var stripe := Color(0.8, 0.25, 0.22)
	var b: InkMesh = p["body"]
	b.lathe([Vector2(0.06, 1.0), Vector2(0.12, 0.95), Vector2(0.135, 0.85), Vector2(0.13, 0.7), Vector2(0.14, 0.54), Vector2(0.12, 0.47)], Vector2(1.05, 0.8), func(_u: float, v: float) -> Color: return dark if v > 0.86 else shirt)
	# open orange jacket
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := deg_to_rad(lerpf(30, 330, u))
		var r := lerpf(0.09, 0.162, minf(1.0, v * 4.0)) + v * v * 0.05
		return Vector3(sin(a) * r * 1.06, lerpf(0.985, 0.5, v), cos(a) * r * 0.88), 40, 24, func(u: float, v: float) -> Color:
			return seam if u < 0.04 or u > 0.96 or v > 0.95 or absf(v - 0.42) < 0.03 else orange, 0.2, false, 0.02)
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.165, 0.6, 0.092), Vector3(0.09, 0.09, 0.03), orange.darkened(0.08), CLOTH, Vector3(0, sx * 0.95, 0))
		b.box(Vector3(sx * 0.17, 0.64, 0.096), Vector3(0.1, 0.03, 0.035), seam, CLOTH, Vector3(0, sx * 0.95, 0))
	# cook's apron with soup stains, tied with a bow
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := deg_to_rad(lerpf(-58, 58, u))
		var r := 0.152 + v * 0.05
		return Vector3(sin(a) * r * 1.05, lerpf(0.68, 0.33 + 0.02 * sin(u * 8.0), v), cos(a) * r * 0.86 + 0.012), 14, 7, func(u: float, v: float) -> Color:
			return Color(0.88, 0.67, 0.38) if sin(u * 17.0) * sin(v * 13.0 + 1.0) > 0.72 and v > 0.4 else shirt.lightened(0.15), 0.25)
	b.ring(Vector3(0, 0.68, 0), Vector2(0.142, 0.118), 0.035, 0.012, shirt)
	for sx in [-1.0, 1.0]:
		b.tube([Vector3(0, 0.68, 0.145), Vector3(sx * 0.05, 0.705, 0.16), Vector3(sx * 0.085, 0.675, 0.15)], [0.01, 0.026, 0.022], shirt.lightened(0.15), CLOTH, 0.0, 0.5, Vector3(0, 0, 1))
		b.tube([Vector3(0, 0.68, 0.145), Vector3(sx * 0.03, 0.62, 0.165), Vector3(sx * 0.05, 0.56, 0.17)], [0.01, 0.018, 0.022], shirt.lightened(0.15), CLOTH, 0.3, 0.4, Vector3(0, 0, 1))
	b.ball(Vector3(0, 0.68, 0.15), Vector3(0.04, 0.04, 0.035), shirt)
	# red neckerchief
	_shawl(b, scarf, 0.155, 1.02, 0.075)
	b.ball(Vector3(0.01, 0.92, 0.14), Vector3(0.06, 0.055, 0.045), scarf)
	for sx in [-1.0, 1.0]:
		b.tube([Vector3(0.01, 0.92, 0.14), Vector3(0.01 + sx * 0.05, 0.86, 0.16), Vector3(0.01 + sx * 0.075, 0.78, 0.165)], [0.015, 0.036, 0.004], scarf, CLOTH, 0.4, 0.35, Vector3(0, 0, 1))
	for side: String in ["leg_l", "leg_r"]:
		var l: InkMesh = p[side]
		_trouser(l, [0.09, 0.115, 0.12, 0.11, 0.06], dark, -0.33)
		l.ring(Vector3(0, -0.34, 0), Vector2(0.048, 0.048), 0.04, 0.012, dark.darkened(0.1))
		_sandal(l, Color(0.72, 0.55, 0.32))
	# chopsticks with a noodle; in the other hand the bowl
	var arm: InkMesh = p["arm_l"]
	var wrist := Vector3(-0.16, 0.0, 0.16)
	_arm(arm, Vector3(-0.12, -0.17, 0.04), wrist, orange, 0.064, 0.72)
	arm.tube([Vector3(-0.115, -0.16, 0.03), Vector3(-0.132, -0.115, 0.072)], [0.072, 0.074], shirt)
	var grip := wrist + Vector3(-0.01, 0.03, 0.03)
	for k in 2:
		arm.tube([grip + Vector3(-0.09, 0.06 + k * 0.02, -0.03), grip + Vector3(0.2, -0.01 + k * 0.012, 0.13)], [0.01, 0.007], Color(0.6, 0.38, 0.2), CLOTH, 0.0, 1.0, Vector3.ZERO, 6)
	for k in 2:
		arm.tube([grip + Vector3(0.17, 0.0, 0.12), grip + Vector3(0.18 + k * 0.02, -0.08, 0.125), grip + Vector3(0.165 + k * 0.03, -0.15 - k * 0.03, 0.12)], [0.011, 0.011, 0.01], Color(0.97, 0.83, 0.42), CLOTH, 0.5, 1.0, Vector3.ZERO, 6)
	arm = p["arm_r"]
	var bowl := Vector3(0.15, 0.02, 0.27)
	_arm(arm, Vector3(0.1, -0.18, 0.06), bowl + Vector3(0, -0.075, -0.02), orange, 0.064, 0.72)
	arm.tube([Vector3(0.1, -0.17, 0.05), Vector3(0.114, -0.145, 0.1)], [0.072, 0.074], shirt)
	arm.xf = Transform3D(Basis.IDENTITY, bowl)
	arm.lathe([Vector2(0.125, 0.075), Vector2(0.115, 0.065), Vector2(0.118, 0.06), Vector2(0.105, 0.03), Vector2(0.095, 0.02), Vector2(0.06, -0.03), Vector2(0.045, -0.035), Vector2(0.045, -0.055)], Vector2.ONE, func(_u: float, v: float) -> Color:
		return stripe if absf(v - 0.33) < 0.05 else PAPER)
	arm.lathe([Vector2(0.112, 0.078), Vector2(0.11, 0.07)], Vector2.ONE, Color(0.86, 0.6, 0.27))
	for k in 5:
		var a := k * 1.1
		arm.tube([Vector3(sin(a) * 0.08, 0.08, cos(a) * 0.08), Vector3(sin(a + 1.2) * 0.04, 0.09, cos(a + 1.2) * 0.04), Vector3(sin(a + 2.6) * 0.085, 0.08, cos(a + 2.6) * 0.085)], [0.011, 0.012, 0.011], Color(0.98, 0.85, 0.48), CLOTH, 0.0, 1.0, Vector3.ZERO, 5)
	arm.ball(Vector3(0.045, 0.09, 0.03), Vector3(0.085, 0.04, 0.07), PAPER, CLOTH, Vector3(0.35, 0, 0))
	arm.ball(Vector3(0.045, 0.1, 0.04), Vector3(0.045, 0.03, 0.04), Color(0.97, 0.6, 0.16), CLOTH, Vector3(0.35, 0, 0))
	for k in 7:
		arm.ball(Vector3(-0.045 + 0.03 * sin(k * 2.4), 0.095, 0.02 + 0.03 * cos(k * 2.4)), Vector3(0.022, 0.018, 0.022), Color(0.4, 0.62, 0.22), CLOTH, Vector3.ZERO, 6)
	arm.xf = Transform3D.IDENTITY
	var h: InkMesh = p["head"]
	_messy_hair(h, hair, light, 1.3, [[-56, -18, 0.05, -0.03], [-36, 4, 0.05, -0.03], [-14, -4, 0.046, 0.03], [4, 4, 0.046, 0.03], [24, -2, 0.046, -0.03], [44, 0, 0.048, 0.03], [58, -18, 0.05, 0.03]])
	_ahoge(h, hair, light, -1.0, 0.8)
	# cook's headband with its knot, and a slice of narutomaki stuck in the hair
	var tilt := Vector3(-0.2, 0, 0)
	h.ring(Vector3(0, 0.1, 0.0), Vector2(0.292, 0.272), 0.075, 0.018, func(_u: float, v: float) -> Color:
		return PAPER, CLOTH, tilt)
	for y: float in [0.013, -0.013]:
		h.ring(Vector3(0, 0.1, 0.0) + Basis.from_euler(tilt) * Vector3(0, y, 0), Vector2(0.3, 0.28), 0.012, 0.015, stripe, CLOTH, tilt)
	var knot := Vector3(-0.31, 0.08, -0.06)
	h.ball(knot, Vector3(0.07, 0.07, 0.07), PAPER)
	for k in 2:
		h.tube([knot, knot + Vector3(-0.09, 0.05 - k * 0.09, -0.02), knot + Vector3(-0.17, 0.05 - k * 0.17, -0.04)], [0.018, 0.034, 0.046], func(_u: float, v: float) -> Color:
			return stripe if absf(v - 0.62) < 0.05 or absf(v - 0.78) < 0.05 else PAPER, CLOTH, 0.4, 0.35, Vector3(0, 0, 1))
	h.xf = _aim(_on_head(-32, 44, 1.32), Vector3(-0.42, 0.55, 0.75), Vector3(1, 0, 0.4))
	h.grid(func(u: float, v: float) -> Vector3:
		var r: float = [0.0, 1.0, 1.0, 0.0][roundi(v * 3)] * (0.075 + 0.007 * sin(u * TAU * 10.0))
		return Vector3(sin(u * TAU) * r, 0.012 if v < 0.5 else -0.012, cos(u * TAU) * r), 40, 3, Color(0.98, 0.95, 0.9))
	var swirl := []
	for k in 12:
		var a := k * 0.85
		swirl.append(Vector3(sin(a), 0, cos(a)) * (0.006 + k * 0.0042) + Vector3(0, 0.014, 0))
	h.line = 0.0
	h.tube(swirl, [0.007, 0.007], Color(0.92, 0.38, 0.36), CLOTH, 0.0, 1.0, Vector3.ZERO, 5, 30)
	h.line = 1.0
	h.xf = Transform3D.IDENTITY


func _build_sasuro(p: Dictionary) -> void:
	var hair := Color(0.28, 0.25, 0.44)
	var light := Color(0.55, 0.52, 0.78)
	var dark := Color(0.29, 0.26, 0.29)
	var purple := Color(0.41, 0.24, 0.42)
	var b: InkMesh = p["body"]
	b.lathe([Vector2(0.06, 1.0), Vector2(0.12, 0.95), Vector2(0.135, 0.86), Vector2(0.115, 0.7), Vector2(0.135, 0.58), Vector2(0.165, 0.46), Vector2(0.15, 0.46)], Vector2(1.05, 0.8), dark, CLOTH, 7, 0.05)
	for y in [0.7, 0.67]:
		b.ring(Vector3(0, y, 0), Vector2(0.123, 0.098), 0.035, 0.014, dark.darkened(0.15), CLOTH, Vector3(0, 0, 0.05))
	# high collar and the big dramatic cape
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := PI + deg_to_rad(158.0) * (u * 2.0 - 1.0)
		var r := lerpf(0.23, 0.13, v)
		return Vector3(sin(a) * r * 1.08, lerpf(1.13 - 0.03 * cos(a), 0.94, v), cos(a) * r * 0.98 - 0.01), 24, 5, func(_u: float, v: float) -> Color: return purple.lightened(0.05).darkened(0.15 * v))
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := PI + deg_to_rad(lerpf(150.0, 112.0, smoothstep(0.0, 0.5, v))) * (u * 2.0 - 1.0)
		var r := lerpf(0.16, 0.285, minf(1.0, v * 12.0)) + 0.2 * v * v
		r *= 1.0 + 0.08 * v * sin(u * TAU * 5.0)
		return Vector3(sin(a) * r * 1.08, 0.97 - 0.04 * sin(minf(v * 5.0, 1.0) * PI * 0.5) - v * 0.83, cos(a) * r * 0.9 - 0.02), 34, 12, func(u: float, v: float) -> Color:
			return purple.darkened(0.3 * v * (0.5 - 0.5 * sin(u * TAU * 5.0))), 1.3)
	b.ball(Vector3(-0.02, 0.95, 0.145), Vector3(0.06, 0.06, 0.035), SILVER, METAL)
	for side: String in ["leg_l", "leg_r"]:
		var l: InkMesh = p[side]
		_trouser(l, [0.08, 0.07, 0.06, 0.056], dark)
		l.tube([Vector3(0, -0.32, 0), Vector3(0, -0.38, 0)], [0.076, 0.08], dark.lightened(0.08))
		l.tube([Vector3(0, -0.36, 0), Vector3(0, -0.45, 0)], [0.062, 0.06], dark.darkened(0.2))
		l.ball(Vector3(0, -0.455, 0.045), Vector3(0.115, 0.09, 0.2), dark.darkened(0.2))
		l.ball(Vector3(0, -0.488, 0.04), Vector3(0.12, 0.025, 0.22), dark.darkened(0.5))
	# crossed arms, of course
	var arm: InkMesh = p["arm_l"]
	_arm(arm, Vector3(-0.045, -0.2, 0.07), Vector3(0.17, -0.165, 0.21), dark, 0.064, 0.3)
	for k in 4:
		arm.tube([Vector3(0.19, -0.15 - k * 0.018, 0.21), Vector3(0.25, -0.13 - k * 0.018, 0.2)], [0.013, 0.01], SKIN, CLOTH, 0.0, 1.0, Vector3.ZERO, 5)
	arm = p["arm_r"]
	_arm(arm, Vector3(0.045, -0.2, 0.05), Vector3(-0.15, -0.21, 0.16), dark, 0.064, 0.3)
	var h: InkMesh = p["head"]
	_cap(h, hair, light, 36.0, -42.0, 1.12)
	for i in 14:
		var az := 66.0 + i * (228.0 / 13.0)
		var out := _on_head(az, 0.0).normalized()
		_lock(h, az, 76.0, -22.0 - _rng.randf() * 8.0, 0.068, out * 0.03 + Vector3(0, -0.075, 0), hair, light, 1.15, _rng.randf_range(-6, 6))
	for i in 8:
		var az := 80.0 + i * (200.0 / 7.0)
		var out := _on_head(az, 0.0).normalized()
		_lock(h, az, 80.0, 0.0, 0.06, out * 0.07 + Vector3(0, -0.03, 0), hair, light, 1.2, _rng.randf_range(-12, 12))
	# the long bangs hide one eye
	for a: Array in [[-62, -20, 0.05, -0.02, -4], [-46, 6, 0.045, -0.03, -14], [-6, 26, 0.045, -0.03, -30], [4, -16, 0.06, 0.0, 12], [18, -24, 0.066, 0.0, 14], [32, -26, 0.066, 0.01, 12], [46, -24, 0.062, 0.01, 8], [60, -22, 0.055, 0.02, 4]]:
		_lock(h, a[0], 80.0, a[1] + 10.0, a[2], Vector3(a[3], -0.05, 0.0), hair, light, 1.17, a[4], 0.1)
	# his private rain cloud
	var c := InkMesh.new()
	var grey := Color(0.5, 0.45, 0.54)
	for q: Array in [[0, 0.02, 0.17], [-0.11, 0, 0.13], [0.11, 0, 0.13], [-0.05, 0.065, 0.12], [0.06, 0.06, 0.13]]:
		c.ball(Vector3(q[0], q[1], 0), Vector3(q[2], q[2] * 0.85, q[2]) * 1.1, grey)
	for k in 4:
		c.tube([Vector3(-0.13 + k * 0.085, -0.09 - 0.03 * (k % 2), 0.02), Vector3(-0.13 + k * 0.085, -0.13 - 0.03 * (k % 2), 0.02)], [0.002, 0.011], Color(0.6, 0.72, 0.95), WET, 0.0, 1.0, Vector3.ZERO, 6)
	p["cloud"] = c
	c = InkMesh.new()
	c.plate([Vector2(0.01, 0.04), Vector2(-0.03, -0.04), Vector2(-0.005, -0.035), Vector2(-0.025, -0.12), Vector2(0.035, -0.01), Vector2(0.008, -0.015), Vector2(0.04, 0.04)], 0.015, Color(0.82, 0.6, 1.0), GLOW)
	p["bolt"] = c


func _build_erdbeero(p: Dictionary) -> void:
	var hair := Color(0.9, 0.42, 0.18)
	var light := Color(1.0, 0.74, 0.5)
	var black := Color(0.31, 0.28, 0.34)
	var white := Color(0.94, 0.91, 0.86)
	var b: InkMesh = p["body"]
	b.lathe([Vector2(0.065, 1.0), Vector2(0.13, 0.95), Vector2(0.155, 0.86), Vector2(0.14, 0.7), Vector2(0.15, 0.6)], Vector2(1.05, 0.82), black)
	# crossed collar
	for sx in [1.0, -1.0]:
		b.tube([Vector3(sx * 0.07, 1.0, 0.02), Vector3(sx * 0.05, 0.93, 0.115), Vector3(-sx * 0.03, 0.82, 0.14)], [0.022, 0.026, 0.02], white, CLOTH, 0.0, 0.5, Vector3(0, 0, 1))
		b.tube([Vector3(sx * 0.1, 1.0, 0.02), Vector3(sx * 0.08, 0.93, 0.118), Vector3(0, 0.8, 0.145), Vector3(-sx * 0.06, 0.7, 0.13)], [0.03, 0.034, 0.03, 0.02], black.lightened(0.05), CLOTH, 0.0, 0.5, Vector3(0, 0, 1))
	# wide trousers like a skirt
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := lerpf(0.14, 0.31, pow(v, 0.85)) * (1.0 + sin(a * 9.0) * 0.075 * v)
		return Vector3(sin(a) * r * 1.04, lerpf(0.68, 0.16 + 0.015 * sin(a * 9.0), v), cos(a) * r * 0.86), 54, 8, func(u: float, v: float) -> Color:
			return black.darkened(0.35 * v * (0.5 - 0.5 * sin(u * TAU * 9.0))), 0.6, true)
	# white sash with a knot
	b.ring(Vector3(0, 0.67, 0), Vector2(0.142, 0.118), 0.06, 0.018, white)
	b.ball(Vector3(-0.02, 0.67, 0.15), Vector3(0.07, 0.06, 0.05), white)
	for k in 2:
		b.tube([Vector3(-0.02, 0.66, 0.15), Vector3(-0.045 + k * 0.05, 0.58, 0.19), Vector3(-0.07 + k * 0.075, 0.47, 0.225)], [0.015, 0.027, 0.036], white, CLOTH, 0.4, 0.35, Vector3(0, 0, 1))
	# the school satchel: strap across the chest, strawberry charm
	b.tube([Vector3(-0.09, 1.0, -0.02), Vector3(-0.09, 0.96, 0.1), Vector3(0.0, 0.83, 0.17), Vector3(0.12, 0.69, 0.165), Vector3(0.215, 0.6, 0.09)], [0.026, 0.026], LEATHER, CLOTH, 0.0, 0.35, Vector3(0, 0.1, 1), 8, 14)
	b.tube([Vector3(-0.09, 1.0, -0.02), Vector3(-0.05, 0.93, -0.15), Vector3(0.08, 0.76, -0.17), Vector3(0.215, 0.6, -0.04)], [0.026, 0.026], LEATHER, CLOTH, 0.0, 0.35, Vector3(0, 0.1, -1), 8, 14)
	b.xf = Transform3D(Basis.from_euler(Vector3(0, 1.05, 0)), Vector3(0.285, 0.5, 0.075))
	b.box(Vector3.ZERO, Vector3(0.24, 0.18, 0.09), LEATHER.lightened(0.05))
	b.box(Vector3(0, 0.035, 0.03), Vector3(0.255, 0.13, 0.055), LEATHER.lightened(0.12))
	for sx in [-1.0, 1.0]:
		b.box(Vector3(sx * 0.065, -0.03, 0.062), Vector3(0.024, 0.09, 0.012), LEATHER.darkened(0.2))
		b.box(Vector3(sx * 0.065, -0.035, 0.07), Vector3(0.034, 0.03, 0.01), GOLD, METAL)
	b.xf = Transform3D.IDENTITY
	b.tube([Vector3(0.19, 0.57, 0.16), Vector3(0.19, 0.51, 0.185)], [0.006, 0.006], Color(0.8, 0.2, 0.2), CLOTH, 0.0, 1.0, Vector3.ZERO, 5)
	_strawberry(b, Vector3(0.19, 0.475, 0.19), 0.045)
	for side: String in ["leg_l", "leg_r"]:
		var l: InkMesh = p[side]
		_trouser(l, [0.09, 0.105, 0.125, 0.14], black.darkened(0.12), -0.33)
		_sandal(l, black)
	# one hand on the strap, one on the cleaver
	var arm: InkMesh = p["arm_l"]
	var elbow := Vector3(-0.09, -0.17, 0.05)
	var wrist := Vector3(0.11, -0.1, 0.19)
	_wide_sleeve(arm, elbow, wrist, black, white)
	_arm(arm, elbow, wrist, black, 0.05, 0.6)
	arm = p["arm_r"]
	elbow = Vector3(0.12, -0.15, 0.09)
	wrist = Vector3(0.2, 0.03, 0.17)
	_wide_sleeve(arm, elbow, wrist, black, white)
	_arm(arm, elbow, wrist, black, 0.05, 0.6)
	arm.xf = _aim(wrist + Vector3(0.0, 0.05, 0.02), Vector3(-0.8, 0.26, -0.56), Vector3(0.1, 1, 0))
	arm.tube([Vector3(0, -0.15, 0), Vector3(0, 0.08, 0)], [0.022, 0.022], LEATHER.darkened(0.15))
	arm.tube([Vector3(0, -0.17, 0), Vector3(0, -0.14, 0)], [0.032, 0.032], GOLD.darkened(0.1), METAL)
	arm.box(Vector3(0, 0.1, 0), Vector3(0.24, 0.03, 0.05), GOLD.darkened(0.1), METAL)
	arm.plate([Vector2(-0.085, 0.11), Vector2(0.095, 0.11), Vector2(0.105, 1.22), Vector2(-0.085, 1.4)], 0.035, Color(0.55, 0.53, 0.57), METAL)
	arm.plate([Vector2(-0.11, 0.11), Vector2(-0.075, 0.11), Vector2(-0.075, 1.38), Vector2(-0.11, 1.43)], 0.018, Color(0.88, 0.87, 0.9), METAL)
	arm.xf = Transform3D.IDENTITY
	# two little ghosts are hitching a ride
	var blade := _aim(wrist + Vector3(0.0, 0.05, 0.02), Vector3(-0.8, 0.26, -0.56), Vector3(0.1, 1, 0))
	for k in 2:
		var s := 1.0 - 0.16 * k
		arm.xf = Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * s), blade * Vector3(0.1, 1.05 - k * 0.2, 0))
		arm.lathe([Vector2(0.03, 0.145), Vector2(0.055, 0.13), Vector2(0.072, 0.09), Vector2(0.076, 0.04), Vector2(0.092, 0.0)], Vector2.ONE, Color(0.98, 0.97, 0.98), CLOTH, 6, 0.09)
		arm.line = 0.0
		for back in 2:  # a face on both sides, Ysabael mostly sees the hero from behind
			var f := 1.0 - back * 2.0
			for sx in [-1.0, 1.0]:
				arm.ball(Vector3(sx * 0.025, 0.095, f * 0.069), Vector3(0.013, 0.02, 0.01), Color(0.15, 0.1, 0.12), CLOTH, Vector3.ZERO, 6)
				arm.ball(Vector3(sx * 0.043, 0.073, f * 0.064), Vector3(0.02, 0.012, 0.01), Color(0.97, 0.6, 0.55), CLOTH, Vector3.ZERO, 6)
			arm.ball(Vector3(0, 0.073, f * 0.075), Vector3(0.02, 0.022, 0.01), Color(0.7, 0.25, 0.22), CLOTH, Vector3.ZERO, 6)
		arm.line = 1.0
		arm.tube([Vector3(-0.06, 0.06, 0), Vector3(-0.105, 0.1, 0)], [0.018, 0.013], Color(0.98, 0.97, 0.98), CLOTH, 0.0, 1.0, Vector3.ZERO, 6)
	arm.xf = Transform3D.IDENTITY
	var h: InkMesh = p["head"]
	_messy_hair(h, hair, light, 1.2)
	_ahoge(h, hair, light, 1.0, 0.8)


func _build_inuboro(p: Dictionary) -> void:
	var hair := Color(0.9, 0.87, 0.89)
	var light := Color(1.0, 1.0, 1.0)
	var red := Color(0.68, 0.17, 0.15)
	var thread := Color(0.97, 0.85, 0.7)
	var b: InkMesh = p["body"]
	b.lathe([Vector2(0.065, 1.0), Vector2(0.13, 0.95), Vector2(0.155, 0.86), Vector2(0.14, 0.7), Vector2(0.15, 0.6)], Vector2(1.05, 0.82), red)
	b.plate([Vector2(-0.045, 0.99), Vector2(0.045, 0.99), Vector2(0.0, 0.86)], 0.262, SKIN)
	for sx in [1.0, -1.0]:
		b.tube([Vector3(sx * 0.09, 1.0, 0.03), Vector3(sx * 0.065, 0.93, 0.125), Vector3(-sx * 0.02, 0.8, 0.15), Vector3(-sx * 0.07, 0.7, 0.13)], [0.028, 0.03, 0.03, 0.02], red.lightened(0.06), CLOTH, 0.0, 0.5, Vector3(0, 0, 1))
	b.line = 0.0
	b.tube([Vector3(0.05, 0.97, 0.115), Vector3(0.025, 0.88, 0.152), Vector3(-0.035, 0.78, 0.168)], [0.008, 0.008], thread, CLOTH, 0.0, 1.0, Vector3.ZERO, 5)
	b.line = 1.0
	# jacket flaps below the sash, with big seams
	b.cloth(func(u: float, v: float) -> Vector3:
		var a := u * TAU
		var r := lerpf(0.145, 0.25, v) * (1.0 + sin(a * 6.0) * 0.06 * v)
		var hem := 0.4 - 0.09 * maxf(0.0, cos(a))
		return Vector3(sin(a) * r * 1.05, lerpf(0.68, hem, v), cos(a) * r * 0.88), 96, 16, func(u: float, v: float) -> Color:
			return thread if absf(v - 0.82) < 0.05 and fmod(u * 24.0, 1.0) < 0.55 else red.darkened(0.25 * v * (0.5 - 0.5 * sin(u * TAU * 6.0))), 0.4, true)
	b.ring(Vector3(0, 0.67, 0), Vector2(0.142, 0.118), 0.065, 0.02, red.darkened(0.12))
	b.ball(Vector3(0.03, 0.67, 0.15), Vector3(0.08, 0.07, 0.06), red.darkened(0.05))
	for k in 2:
		b.tube([Vector3(0.03, 0.66, 0.155), Vector3(0.0 + k * 0.06, 0.56, 0.2), Vector3(-0.01 + k * 0.08, 0.43, 0.235)], [0.02, 0.034, 0.04], red.darkened(0.05), CLOTH, 0.4, 0.35, Vector3(0, 0, 1))
	# collar with a bone tag (he says it's fashion)
	b.ring(Vector3(0, 1.0, 0), Vector2(0.075, 0.07), 0.05, 0.018, Color(0.27, 0.33, 0.47))
	b.box(Vector3(0.0, 1.0, 0.092), Vector3(0.05, 0.05, 0.012), GOLD, METAL)
	b.ball(Vector3(0, 0.955, 0.12), Vector3(0.03, 0.03, 0.02), GOLD, METAL, Vector3.ZERO, 8)
	b.tube([Vector3(-0.035, 0.925, 0.145), Vector3(0.035, 0.925, 0.145)], [0.014, 0.014], PAPER)
	for q: Array in [[-1, 1], [-1, -1], [1, 1], [1, -1]]:
		b.ball(Vector3(q[0] * 0.04, 0.925 + q[1] * 0.012, 0.145), Vector3(0.03, 0.03, 0.026), PAPER, CLOTH, Vector3.ZERO, 8)
	for side: String in ["leg_l", "leg_r"]:
		var l: InkMesh = p[side]
		_trouser(l, [0.09, 0.115, 0.135, 0.15, 0.13], red, -0.34)
		for k in 14:
			var a := k * TAU / 14.0
			l.line = 0.0
			l.ball(Vector3(sin(a) * 0.147, -0.27, cos(a) * 0.14), Vector3(0.034, 0.01, 0.012), thread, CLOTH, Vector3(0, a, 0), 6)
			l.line = 1.0
		l.tube([Vector3(0, -0.3, 0), Vector3(0, -0.45, 0)], [0.045, 0.038], SKIN)
		l.ball(Vector3(0, -0.465, 0.05), Vector3(0.105, 0.07, 0.2), SKIN)
		for k in 4:
			l.ball(Vector3(-0.036 + k * 0.024, -0.478, 0.14), Vector3(0.03, 0.036, 0.04), SKIN, CLOTH, Vector3.ZERO, 6)
	# the giant tooth
	var arm: InkMesh = p["arm_l"]
	var elbow := Vector3(-0.11, -0.17, 0.04)
	var wrist := Vector3(-0.17, -0.17, 0.2)
	_wide_sleeve(arm, elbow, wrist, red, red.darkened(0.3), true)
	_arm(arm, elbow, wrist, red, 0.05, 0.6)
	arm.xf = _aim(wrist + Vector3(-0.005, 0.0, 0.035), Vector3(-0.2, 1, 0.42), Vector3(1, 0, 0.5))
	arm.tube([Vector3(0, -0.13, 0), Vector3(0, 0.09, 0)], [0.028, 0.026], func(_u: float, v: float) -> Color: return Color(0.28, 0.25, 0.26).darkened(0.4 * absf(sin(v * 20.0))))
	arm.tube([Vector3(0, 0.1, 0), Vector3(-0.01, 0.3, 0), Vector3(-0.005, 0.52, 0), Vector3(0.05, 0.72, 0), Vector3(0.15, 0.88, 0)], [0.075, 0.09, 0.085, 0.06, 0.006], func(_u: float, v: float) -> Color:
		return Color(0.86, 0.74, 0.5).lerp(Color(0.98, 0.96, 0.9), smoothstep(0.1, 0.45, v)), CLOTH, 0.0, 0.5, Vector3(0, 0, 1), 12, 14)
	arm.line = 0.0
	arm.tube([Vector3(0.02, 0.16, 0.05), Vector3(0.0, 0.24, 0.053), Vector3(0.03, 0.3, 0.05), Vector3(0.02, 0.36, 0.05)], [0.003, 0.004, 0.002], Color(0.55, 0.42, 0.28), CLOTH, 0.0, 1.0, Vector3.ZERO, 4)
	arm.line = 1.0
	for k in 11:  # a fluffy guard
		var a := k * TAU / 11.0
		var o := Vector3(sin(a), 0, cos(a) * 0.7)
		arm.tube([Vector3(0, 0.1, 0) + o * 0.03, Vector3(0, 0.12, 0) + o * 0.075, Vector3(0, 0.085, 0) + o * 0.115], [0.03, 0.034, 0.004], _strands(hair, light), HAIR, 0.2, 0.7, Vector3.UP, 6)
	arm.xf = Transform3D.IDENTITY
	# the other hand shows its claws
	arm = p["arm_r"]
	elbow = Vector3(0.14, -0.12, 0.05)
	wrist = Vector3(0.2, 0.05, 0.16)
	_wide_sleeve(arm, elbow, wrist, red, red.darkened(0.3), true)
	_arm(arm, elbow, wrist, red, 0.05, 0.6)
	arm.ball(wrist + Vector3(0.01, 0.045, 0.02), Vector3(0.1, 0.1, 0.07), SKIN)
	for k in 4:
		var o := Vector3(-0.045 + k * 0.032, 0.08 + 0.012 * sin(k * PI / 3.0), 0.03)
		arm.tube([wrist + o, wrist + o * Vector3(1.4, 1.35, 1.5), wrist + o * Vector3(1.4, 1.3, 2.4)], [0.02, 0.021, 0.018], SKIN, CLOTH, 0.0, 1.0, Vector3.ZERO, 6)
		arm.tube([wrist + o * Vector3(1.4, 1.3, 2.4), wrist + o * Vector3(1.4, 1.05, 3.1)], [0.013, 0.002], Color(1.0, 0.95, 0.85), CLOTH, 0.0, 1.0, Vector3.ZERO, 5)
	var h: InkMesh = p["head"]
	_messy_hair(h, hair, light, 0.95, [[-60, -28, 0.05, -0.02], [-46, -8, 0.05, -0.03], [-28, 8, 0.05, -0.02], [-10, -8, 0.052, 0.02], [5, -12, 0.05, 0.01], [22, 6, 0.05, 0.03], [38, 6, 0.05, 0.03], [50, -10, 0.05, 0.03], [61, -28, 0.05, 0.02]])
	_ahoge(h, hair, light, 1.0, 0.75)
	for i in 13:  # long mane down the back
		var az := 96.0 + i * (168.0 / 12.0)
		var out := _on_head(az, 0.0).normalized()
		var len := 0.6 - 0.12 * absf(i - 6) / 6.0 + _rng.randf_range(-0.07, 0.07)
		h.tube([_on_head(az, 40.0, 1.1), _on_head(az, -10.0, 1.18), _on_head(az, -40.0, 1.2) + out * 0.03, Vector3(out.x * 0.27, -0.22 - len * 0.4, out.z * 0.19 - 0.1),
			Vector3(out.x * 0.34 + _rng.randf_range(-0.04, 0.04), -0.22 - len, out.z * 0.24 - 0.13)], [0.05, 0.068, 0.07, 0.06, 0.004], _strands(hair, light), HAIR, 0.7, 0.45, out, 8, 15)
	# big floppy ears. Do not touch.
	for sx in [-1.0, 1.0]:
		var root := _on_head(sx * 74, 50, 1.16)
		var path := [root + Vector3(-sx * 0.03, -0.01, 0), root + Vector3(sx * 0.09, 0.05, 0.01), root + Vector3(sx * 0.19, -0.05, 0.03), root + Vector3(sx * 0.215, -0.2, 0.05), root + Vector3(sx * 0.18, -0.31, 0.06)]
		h.tube(path, [0.04, 0.075, 0.1, 0.105, 0.05], _strands(hair, light), HAIR, 0.35, 0.36, Vector3(sx * 0.3, 0.1, 1), 12, 14)
		var inner := []
		for q: Vector3 in path.slice(2):
			inner.append(q + Vector3(-sx * 0.04, -0.02, 0.024))
		h.tube(inner, [0.02, 0.055, 0.03], Color(0.95, 0.66, 0.6), HAIR, 0.3, 0.3, Vector3(sx * 0.3, 0.1, 1), 10, 8)
		for k in 3:
			h.tube([path[3] + Vector3(-0.04 + k * 0.04, -0.03, 0), path[4] + Vector3(-0.045 + k * 0.045, -0.01, 0), path[4] + Vector3(-0.06 + k * 0.06 - sx * 0.02, -0.085, 0)], [0.03, 0.036, 0.004], _strands(hair, light), HAIR, 0.35, 0.5, Vector3(0, 0, 1), 6)
	# and a tail that wags no matter what he says
	var t := InkMesh.new()
	var spine := [Vector3(0, 0, 0), Vector3(0.12, -0.02, -0.15), Vector3(0.3, 0.05, -0.25), Vector3(0.42, 0.24, -0.27), Vector3(0.38, 0.47, -0.22)]
	var fluff := [0.03, 0.085, 0.115, 0.1, 0.01]
	t.tube(spine, fluff, _strands(hair, light), HAIR, 0.1, 1.0, Vector3.ZERO, 12, 14)
	t.line = 0.45  # finer pen for the fluff
	for k in 40:
		var v := 0.12 + 0.76 * k / 40.0
		var at := InkMesh._curve(spine, v)
		var dir := (InkMesh._curve(spine, v + 0.05) - at).normalized()
		var o := dir.cross(Vector3.UP).normalized().rotated(dir, k * 2.4)
		var r := InkMesh._mix(fluff, v)
		t.tube([at + o * r * 0.7 - dir * 0.03, at + o * r * 0.97 + dir * 0.05, at + o * r * 1.12 + dir * 0.17], [0.03, 0.045, 0.003], _strands(hair, light), HAIR, 0.1, 0.5, o, 6)
	p["tail"] = t


## Schlabbert: a slime with an office job.
func _build_slime() -> Dictionary:
	var blue := Color(0.4, 0.55, 0.88)
	var b := InkMesh.new()
	var profile := [Vector2(0.03, 0.845), Vector2(0.12, 0.815), Vector2(0.22, 0.75), Vector2(0.31, 0.65), Vector2(0.37, 0.52), Vector2(0.4, 0.38), Vector2(0.41, 0.24), Vector2(0.415, 0.13), Vector2(0.45, 0.06), Vector2(0.475, 0.025), Vector2(0.45, 0.0)]
	b.grid(func(u: float, v: float) -> Vector3:
		var t := v * profile.size()
		var r := 0.0
		var y := 0.85
		if t >= 0.5:
			var k := clampf(t - 1.0, 0.0, profile.size() - 1.0)
			var i := mini(int(k), profile.size() - 2)
			var q: Vector2 = profile[i].lerp(profile[i + 1], k - i)
			r = q.x if v < 0.999 else 0.0
			y = q.y
		var a := u * TAU
		var foot := smoothstep(0.12, 0.0, y)
		r *= 1.0 + foot * (0.05 * sin(a * 5.0) + 0.03 * sin(a * 9.0 + 1.0))
		return Vector3(sin(a) * r * 1.08, y, cos(a) * r * 0.92), 40, 22, func(_u: float, v: float) -> Color:
			return blue.lightened(0.12 * (1.0 - v)).darkened(0.14 * smoothstep(0.6, 1.0, v)), FACE)
	# the curl on top, two stubby arms
	b.tube([Vector3(0.02, 0.8, 0), Vector3(0.0, 0.88, 0), Vector3(-0.04, 0.935, 0), Vector3(-0.1, 0.93, 0)], [0.09, 0.045, 0.026, 0.004], blue.lightened(0.12), WET, 0.0, 1.0, Vector3.ZERO, 10, 10)
	b.ball(Vector3(-0.32, 0.4, 0.26), Vector3(0.24, 0.16, 0.17), blue.lightened(0.06), WET, Vector3(0, 0.4, 0.2), 16)
	b.ball(Vector3(0.4, 0.27, 0.3), Vector3(0.23, 0.17, 0.17), blue.lightened(0.06), WET, Vector3(0, -0.4, -0.2), 16)
	for q: Array in [[-0.2, 0.73, 0.16, 0.13], [-0.13, 0.78, 0.13, 0.05], [0.3, 0.6, 0.12, 0.08], [-0.36, 0.2, 0.17, 0.09]]:  # shine
		var n := Vector3(q[0], q[1] - 0.4, q[2]).normalized()
		b.xf = _aim(Vector3(q[0], q[1], q[2]), n, Vector3(1, 0.6, 0))
		b.line = 0.0
		b.ball(Vector3.ZERO, Vector3(q[3], 0.012, q[3] * 0.5), Color(0.95, 0.97, 1.0), GLOW)
		b.line = 1.0
		b.xf = Transform3D.IDENTITY
	# round glasses
	for sx in [-1.0, 1.0]:
		var c := Vector3(sx * 0.135, 0.51, 0.352)
		var rim := []
		for k in 17:
			var a := k * TAU / 16.0
			var o := Vector3(cos(a) * 0.088, sin(a) * 0.088, 0)
			rim.append(c + o + Vector3(0, 0, -o.x * sx * 0.42 - o.y * 0.35 + 0.025))
		b.tube(rim, [0.0085, 0.0085], GOLD, METAL, 0.0, 1.0, Vector3(0, 0, 1), 6, 32)
		b.tube([c + Vector3(sx * 0.088, 0, -0.01), Vector3(sx * 0.31, 0.53, 0.2)], [0.009, 0.007], GOLD, METAL, 0.0, 1.0, Vector3.ZERO, 6)
	b.tube([Vector3(-0.05, 0.525, 0.39), Vector3(0, 0.545, 0.4), Vector3(0.05, 0.525, 0.39)], [0.009, 0.009], GOLD, METAL, 0.0, 1.0, Vector3.ZERO, 6)
	# striped office tie
	b.xf = Transform3D(Basis.from_euler(Vector3(-0.09, 0, 0)), Vector3(0, 0.335, 0.4))
	b.plate([Vector2(-0.045, 0.03), Vector2(0.045, 0.03), Vector2(0.028, -0.02), Vector2(-0.028, -0.02)], 0.045, Color(0.95, 0.75, 0.25))
	for k in 5:
		var y0 := -0.02 - k * 0.04
		var y1 := y0 - 0.04
		var w0 := 0.026 + k * 0.0075
		var w1 := w0 + 0.0075
		var c := Color(0.95, 0.75, 0.25) if k % 2 == 1 else Color(0.76, 0.2, 0.17)
		if k == 4:
			b.plate([Vector2(-w0, y0 + 0.02), Vector2(w0, y0 - 0.02), Vector2(w0 + 0.002, y1), Vector2(0, y1 - 0.045), Vector2(-w0 - 0.002, y1)], 0.03, c)
		else:
			b.plate([Vector2(-w0, y0 + (0.02 if k > 0 else 0.0)), Vector2(w0, y0 - (0.02 if k > 0 else 0.0)), Vector2(w1, y1 - 0.02), Vector2(-w1, y1 + 0.02)], 0.03, c)
	b.xf = Transform3D.IDENTITY
	# fountain pen, held like a sword
	b.xf = _aim(Vector3(-0.31, 0.43, 0.35), Vector3(-0.38, 1, 0.1), Vector3(1, 0, 0))
	b.tube([Vector3(0, -0.15, 0), Vector3(0, 0.0, 0), Vector3(0, 0.16, 0)], [0.026, 0.032, 0.03], Color(0.2, 0.14, 0.15))
	for y: float in [-0.13, 0.05, 0.15]:
		b.tube([Vector3(0, y - 0.008, 0), Vector3(0, y + 0.008, 0)], [0.034, 0.034], GOLD, METAL)
	b.plate([Vector2(-0.022, 0.16), Vector2(0.022, 0.16), Vector2(0.036, 0.21), Vector2(0, 0.31), Vector2(-0.036, 0.21)], 0.02, GOLD, METAL)
	b.ball(Vector3(0, 0.205, 0.008), Vector3(0.014, 0.014, 0.012), Color(0.15, 0.1, 0.1), CLOTH, Vector3.ZERO, 6)
	b.xf = Transform3D.IDENTITY
	# a stack of forms, and one he has absorbed by accident
	for k in 4:
		_form(b, Transform3D(Basis.from_euler(Vector3(-0.12, 0.35, -0.24 - k * 0.09)), Vector3(0.36 + k * 0.012, 0.36 + k * 0.012, 0.37 - k * 0.016)), Vector2(0.21, 0.29), PAPER.darkened(k * 0.05), k == 0)
	_form(b, Transform3D(Basis.from_euler(Vector3(-0.05, -0.5, 0.5)), Vector3(-0.235, 0.17, 0.335)), Vector2(0.17, 0.2), Color(0.62, 0.72, 0.86), true)
	return {"body": b.commit()}


func _form(b: InkMesh, at: Transform3D, size: Vector2, c: Color, lines: bool) -> void:
	b.xf = at
	b.box(Vector3.ZERO, Vector3(size.x, size.y, 0.008), c)
	if lines:
		b.line = 0.0
		var ink := Color(0.42, 0.34, 0.33).lerp(c, 0.25)
		for k in 7:
			b.box(Vector3(0, size.y * (0.36 - k * 0.12), 0.006), Vector3(size.x * 0.82, 0.004, 0.003), ink)
		for x: float in [-0.41, -0.05, 0.2, 0.41]:
			b.box(Vector3(size.x * x, 0, 0.006), Vector3(0.004, size.y * 0.72, 0.003), ink)
		b.line = 1.0
	b.xf = Transform3D.IDENTITY
