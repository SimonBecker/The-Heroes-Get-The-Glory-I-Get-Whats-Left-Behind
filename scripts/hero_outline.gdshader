shader_type spatial;
render_mode unshaded, cull_front;
// The ink line around the heroes: the same mesh once more, a little bigger, showing only its far side.
#include "res://scripts/hero_ink.gdshaderinc"

void vertex() {
	vec3 n = vec3(UV, UV2.x);
	VERTEX = sway(VERTEX, COLOR.a);
	// about as thick on screen near and far
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	VERTEX += n * clamp(dist * 0.0013, 0.0022, 0.009);
}

void fragment() {
	vec3 c = pow(COLOR.rgb, vec3(1.8));
	ALBEDO = mix(vec3(0.035, 0.018, 0.015), c * 0.25, 0.5);
}
