extends Node3D
## Goddess Lumina's 3D figure, built from simple shapes and a few small shaders (no model files needed):
## anime face with blinking eyes, long silver-lilac hair, a layered gown with a golden hem, wings of light,
## a turning halo, a soft aura and a magic circle under her feet. Animates itself (floating, wings, halo, blinking).

const FaceShader := preload("res://scripts/anime_face.gdshader")
const GoddessShader := preload("res://scripts/goddess.gdshader")
const GlowShader := preload("res://scripts/glow_sprite.gdshader")

const GOLD := Color(1.0, 0.82, 0.4)
const SKIN := Color(1.0, 0.89, 0.82)

var body: Node3D  # everything that floats
var face_mat: ShaderMaterial
var halo: Node3D
var wings: Array = []
var aura: MeshInstance3D
var circle: MeshInstance3D
var t := 0.0
var blink_in := 2.5

var _sphere: SphereMesh
var _cyl_cache := {}
var _mats := {}


func _ready() -> void:
	_sphere = SphereMesh.new()
	_sphere.radius = 0.5
	_sphere.height = 1.0
	_sphere.radial_segments = 32
	_sphere.rings = 16
	body = Node3D.new()
	add_child(body)
	_build_gown()
	_build_head()
	_build_hair()
	_build_wings()
	_build_halo()
	_build_glow()


func _process(delta: float) -> void:
	t += delta
	body.position.y = 0.14 + sin(t * 1.7) * 0.06
	body.rotation.z = sin(t * 0.9) * 0.015
	halo.rotation.z += delta * 0.5
	halo.position.y = 1.86 + sin(t * 1.7 - 0.6) * 0.015
	for w: Node3D in wings:
		var side: float = w.get_meta("side")
		w.rotation.y = side * (0.35 + sin(t * 1.3) * 0.12)
		w.rotation.z = side * (0.12 + sin(t * 1.3 + 0.4) * 0.05)
	var pulse := 0.85 + 0.15 * sin(t * 2.0)
	(aura.material_override as ShaderMaterial).set_shader_parameter("strength", 0.33 * pulse)
	circle.rotation.y += delta * 0.25
	# blinking now and then
	blink_in -= delta
	var blink := 0.0
	if blink_in < 0.0:
		blink = 1.0 - absf(blink_in + 0.07) / 0.07
		if blink_in < -0.14:
			blink_in = randf_range(2.0, 4.5)
			blink = 0.0
	face_mat.set_shader_parameter("blink", clampf(blink, 0.0, 1.0))


# ---------------------------------------------------------------- materials and shapes

func _goddess(top: Color, bottom: Color, y_top: float, y_bottom: float, extra := {}) -> ShaderMaterial:
	var key := "%s%s%f%f%s" % [top.to_html(), bottom.to_html(), y_top, y_bottom, str(extra)]
	if _mats.has(key):
		return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = GoddessShader
	m.set_shader_parameter("color_top", top)
	m.set_shader_parameter("color_bottom", bottom)
	m.set_shader_parameter("y_top", y_top)
	m.set_shader_parameter("y_bottom", y_bottom)
	for k in extra:
		m.set_shader_parameter(k, extra[k])
	_mats[key] = m
	return m


func _toon(c: Color, metal := false, glow := 0.0) -> StandardMaterial3D:
	var key := c.to_html() + str(metal) + str(glow)
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	m.rim_enabled = true
	m.rim = 0.2
	m.roughness = 0.35 if metal else 0.8
	m.metallic = 0.6 if metal else 0.0
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = c
		m.emission_energy_multiplier = glow
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mats[key] = m
	return m


func _glow(c: Color, mode := 0, strength := 1.0, billboard := true) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = GlowShader
	m.set_shader_parameter("color", c)
	m.set_shader_parameter("core", c.lerp(Color.WHITE, 0.7))
	m.set_shader_parameter("mode", mode)
	m.set_shader_parameter("strength", strength)
	m.set_shader_parameter("billboard", billboard)
	return m


## Tapered tube: top radius, bottom radius (cached by shape).
func _tube(top: float, bottom: float) -> CylinderMesh:
	var key := Vector2(top, bottom)
	if _cyl_cache.has(key):
		return _cyl_cache[key]
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = 1.0
	m.radial_segments = 32
	m.rings = 6
	_cyl_cache[key] = m
	return m


func _put(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, size: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.scale = size
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


# ---------------------------------------------------------------- body parts

func _build_gown() -> void:
	var white := Color(0.88, 0.86, 0.9)
	var lilac := Color(0.62, 0.6, 0.9)
	# three layers of skirt, the outer ones a bit shorter and open, with a golden hem that flows
	var skirt := _goddess(white, lilac, 1.2, 0.0, {"trim": GOLD, "trim_y": 0.07, "wave": 1.0})
	_put(body, _tube(0.13, 0.5), skirt, Vector3(0, 0.62, 0), Vector3(1, 1.24, 0.92))
	var over := _goddess(white, Color(0.86, 0.85, 1.0), 1.2, 0.2, {"trim": GOLD, "trim_y": 0.33, "wave": 1.0})
	_put(body, _tube(0.15, 0.44), over, Vector3(0, 0.82, -0.015), Vector3(1.08, 0.9, 1.0))
	# bodice, waist sash and collar
	var bodice := _goddess(white, Color(0.92, 0.9, 1.0), 1.65, 1.1)
	_put(body, _tube(0.15, 0.12), bodice, Vector3(0, 1.36, 0), Vector3(1.0, 0.42, 0.78))
	_put(body, _sphere, bodice, Vector3(0, 1.45, 0.035), Vector3(0.3, 0.2, 0.2))
	_put(body, _tube(0.135, 0.14), _toon(GOLD, true), Vector3(0, 1.17, 0), Vector3(1.0, 0.07, 0.8))
	_put(body, _sphere, _toon(Color(0.6, 0.85, 1.0), false, 1.2), Vector3(0, 1.17, 0.12), Vector3(0.06, 0.07, 0.04))
	# sash ribbons hanging from the bow at her back
	var ribbon := _toon(Color(0.7, 0.62, 0.98))
	for sx in [-1.0, 1.0]:
		_put(body, _sphere, ribbon, Vector3(sx * 0.06, 1.17, -0.12), Vector3(0.09, 0.07, 0.05), Vector3(0, 0, sx * 0.5))
		_put(body, _tube(0.025, 0.04), ribbon, Vector3(sx * 0.05, 0.85, -0.17), Vector3(1.0, 0.6, 0.3), Vector3(-0.12, 0, sx * 0.08))
	# collar with a gem
	_put(body, _tube(0.07, 0.15), _toon(GOLD, true), Vector3(0, 1.555, 0), Vector3(1.0, 0.05, 0.85))
	_put(body, _sphere, _toon(Color(0.65, 0.88, 1.0), false, 1.5), Vector3(0, 1.53, 0.115), Vector3(0.05, 0.06, 0.03))
	# shoulders and wide bell sleeves (her hands are folded inside them)
	var sleeve := _goddess(white, Color(0.82, 0.8, 1.0), 1.55, 1.0, {"trim": GOLD, "trim_y": 1.02, "wave": 0.0})
	for sx in [-1.0, 1.0]:
		_put(body, _sphere, bodice, Vector3(sx * 0.16, 1.5, 0), Vector3(0.14, 0.12, 0.14))
		var arm := Node3D.new()
		arm.position = Vector3(sx * 0.19, 1.5, 0)
		arm.rotation = Vector3(-0.55, 0, sx * 0.22)
		body.add_child(arm)
		_put(arm, _tube(0.04, 0.05), bodice, Vector3(0, -0.13, 0), Vector3(1, 0.26, 1))
		_put(arm, _tube(0.05, 0.11), sleeve, Vector3(0, -0.36, 0), Vector3(1, 0.26, 1))
	# feet just peeking out
	for sx in [-1.0, 1.0]:
		_put(body, _sphere, _toon(Color(0.98, 0.95, 0.9)), Vector3(sx * 0.08, 0.02, 0.2), Vector3(0.09, 0.05, 0.16))


func _build_head() -> void:
	_put(body, _tube(0.04, 0.05), _toon(SKIN), Vector3(0, 1.62, 0), Vector3(1, 0.12, 1))
	face_mat = ShaderMaterial.new()
	face_mat.shader = FaceShader
	face_mat.set_shader_parameter("skin", SKIN)
	_put(body, _sphere, face_mat, Vector3(0, 1.78, 0.01), Vector3(0.27, 0.3, 0.26))
	# small pointed chin
	_put(body, _sphere, _toon(SKIN), Vector3(0, 1.69, 0.04), Vector3(0.15, 0.12, 0.15))
	# ears with golden earrings
	for sx in [-1.0, 1.0]:
		_put(body, _sphere, _toon(SKIN), Vector3(sx * 0.13, 1.77, 0.0), Vector3(0.04, 0.07, 0.04))
		_put(body, _sphere, _toon(Color(0.7, 0.9, 1.0), false, 1.5), Vector3(sx * 0.135, 1.71, 0.01), Vector3(0.025, 0.035, 0.025))
	# tiara: thin golden band with a crescent and a crystal
	_put(body, _tube(0.15, 0.155), _toon(GOLD, true), Vector3(0, 1.9, 0.0), Vector3(0.95, 0.03, 0.95), Vector3(0.28, 0, 0))
	_put(body, _sphere, _toon(GOLD, true), Vector3(0, 1.95, 0.135), Vector3(0.07, 0.07, 0.03))
	_put(body, _sphere, _toon(Color(0.7, 0.92, 1.0), false, 2.0), Vector3(0, 1.96, 0.15), Vector3(0.04, 0.06, 0.025))


func _build_hair() -> void:
	var top := Color(0.84, 0.78, 1.0)
	var tips := Color(0.56, 0.44, 0.92)
	var hair := _goddess(top, tips, 1.95, 0.35, {"sheen_y": 1.86, "rim": 0.3})
	var flow := _goddess(top, tips, 1.95, 0.35, {"wave": 0.7, "rim": 0.3})
	# top of the head
	_put(body, _sphere, hair, Vector3(0, 1.83, -0.02), Vector3(0.3, 0.3, 0.3))
	# bangs: a fringe of soft strands over the forehead, middle part a bit shorter
	for i in 7:
		var x := (i - 3) * 0.04
		var len := 0.12 + absf(i - 3) * 0.012
		_put(body, _sphere, hair, Vector3(x, 1.9 - len * 0.45, 0.115 - absf(i - 3) * 0.01), Vector3(0.065, len, 0.05), Vector3(0.2, 0, -x * 1.2))
	# long locks along the face down to the chest
	for sx in [-1.0, 1.0]:
		_put(body, _sphere, flow, Vector3(sx * 0.125, 1.62, 0.05), Vector3(0.075, 0.5, 0.07), Vector3(0.1, 0, sx * 0.06))
		_put(body, _sphere, flow, Vector3(sx * 0.15, 1.4, 0.1), Vector3(0.06, 0.32, 0.05), Vector3(0.25, 0, sx * -0.05))
	# the long mane down her back, in several strands
	for i in 5:
		var x := (i - 2) * 0.07
		var l := 1.15 - absf(i - 2) * 0.12
		_put(body, _sphere, flow, Vector3(x, 1.78 - l * 0.45, -0.13 - absf(i - 2) * 0.01), Vector3(0.13, l, 0.09), Vector3(-0.08, 0, x * 0.35))
	# a little star hairpin
	_put(body, _sphere, _toon(Color(1.0, 0.85, 0.45), false, 1.5), Vector3(0.12, 1.88, 0.08), Vector3(0.04, 0.04, 0.02), Vector3(0, 0, 0.6))


## Two wings of light made of long soft feathers.
func _build_wings() -> void:
	var mat := _glow(Color(0.7, 0.72, 1.0), 0, 0.6, false)
	var mat2 := _glow(Color(1.0, 0.88, 0.65), 0, 0.5, false)
	var quad := QuadMesh.new()
	for side in [-1.0, 1.0]:
		var w := Node3D.new()
		w.position = Vector3(side * 0.1, 1.45, -0.2)
		w.set_meta("side", side)
		body.add_child(w)
		wings.append(w)
		for i in 7:
			var f := Node3D.new()
			f.rotation = Vector3(0, 0, side * deg_to_rad(-38.0 + i * 13.0))
			w.add_child(f)
			var length: float = [0.6, 0.75, 0.9, 1.05, 1.2, 1.3, 1.15][i]
			_put(f, quad, mat if i % 2 == 0 else mat2, Vector3(side * (0.1 + length * 0.5), 0, -0.015 * i), Vector3(length, 0.3, 1))


func _build_halo() -> void:
	halo = Node3D.new()
	halo.position = Vector3(0, 1.86, -0.22)
	body.add_child(halo)
	var ring := TorusMesh.new()
	ring.inner_radius = 0.9
	ring.outer_radius = 1.0
	ring.rings = 48
	ring.ring_segments = 8
	var gold := _toon(Color(1.0, 0.9, 0.55), false, 2.5)
	_put(halo, ring, gold, Vector3.ZERO, Vector3(0.24, 0.24, 0.24), Vector3(PI / 2, 0, 0))
	for i in 8:
		var a := i * TAU / 8.0
		var big := i % 2 == 0
		_put(halo, _sphere, gold, Vector3(cos(a), sin(a), 0) * 0.29, Vector3.ONE * (0.045 if big else 0.025))
	_put(halo, QuadMesh.new(), _glow(Color(1.0, 0.85, 0.5), 0, 0.5, false), Vector3(0, 0, -0.01), Vector3(0.8, 0.8, 1))


func _build_glow() -> void:
	aura = _put(self, QuadMesh.new(), _glow(Color(0.85, 0.75, 1.0), 0, 0.33), Vector3(0, 1.2, -0.25), Vector3(2.6, 3.0, 1))
	circle = _put(self, PlaneMesh.new(), _glow(Color(1.0, 0.85, 0.5), 2, 0.8, false), Vector3(0, 0.03, 0), Vector3(0.75, 1, 0.75))
