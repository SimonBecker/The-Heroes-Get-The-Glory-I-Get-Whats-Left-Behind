// Shared by hero_ink.gdshader (colors) and hero_outline.gdshader (ink line), so both move the same way.
// The meshes come from ink_mesh.gd: COLOR.rgb = paint, COLOR.a = how much hair or cloth swings,
// UV + UV2.x = direction of the ink line, UV2.y = material number.

uniform float wind = 0.3; // how lively hair and cloth move
uniform float trail = 0.0; // how far they are blown backwards while running

vec3 sway(vec3 v, float w) {
	float t = TIME * (2.0 + wind * 5.0);
	v.x += sin(t + v.y * 5.0 + v.z * 3.0) * w * (0.012 + 0.03 * wind);
	v.z += cos(t * 0.8 + v.x * 6.0) * w * (0.01 + 0.025 * wind) - w * trail;
	v.y += w * trail * 0.35;
	return v;
}
