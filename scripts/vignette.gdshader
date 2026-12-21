shader_type canvas_item;
// Soft dark-purple vignette around the screen edges, for a cozier, more "cinematic" look.

uniform vec4 tint : source_color = vec4(0.08, 0.03, 0.12, 1.0);
uniform float strength = 0.45;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	p.x *= 1.15;
	float v = smoothstep(0.55, 1.45, length(p));
	COLOR = vec4(tint.rgb, v * strength);
}
