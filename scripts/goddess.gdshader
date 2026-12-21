shader_type spatial;
render_mode diffuse_toon, specular_toon, cull_disabled;
// Lumina's dress and hair: soft vertical color gradient in world space, golden trim near the hem,
// an anime "angel ring" sheen on the hair and a gentle flowing wave for skirts.

uniform vec3 color_top : source_color = vec3(1.0, 0.98, 0.95);
uniform vec3 color_bottom : source_color = vec3(0.78, 0.8, 1.0);
uniform float y_top = 1.6;
uniform float y_bottom = 0.1;
uniform vec3 trim : source_color = vec3(1.0, 0.82, 0.4);
uniform float trim_y = -10.0; // world height of the golden hem band (below = off)
uniform float sheen_y = -10.0; // world height of the hair shine band
uniform float wave = 0.0; // how much the lower part flows
uniform float glow = 0.0;
uniform float rim = 0.2;

varying vec3 wpos;
varying vec3 lpos;

void vertex() {
	lpos = VERTEX;
	float low = clamp(0.5 - VERTEX.y, 0.0, 1.0);
	VERTEX.x += sin(TIME * 1.8 + VERTEX.z * 6.0) * wave * low * 0.06;
	VERTEX.z += cos(TIME * 1.5 + VERTEX.x * 6.0) * wave * low * 0.06;
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float g = clamp((wpos.y - y_bottom) / (y_top - y_bottom), 0.0, 1.0);
	vec3 col = mix(color_bottom, color_top, smoothstep(0.0, 1.0, g));
	float em = glow;
	// golden hem: two thin lines with a little diamond pattern between them
	float d = wpos.y - trim_y;
	float a = atan(lpos.x, lpos.z);
	float lines = (1.0 - smoothstep(0.006, 0.014, abs(d - 0.0))) + (1.0 - smoothstep(0.006, 0.014, abs(d - 0.11)));
	float diamonds = 1.0 - smoothstep(0.02, 0.03, abs(d - 0.055) + abs(fract(a * 3.0) - 0.5) * 0.12);
	float tr = clamp(lines + diamonds, 0.0, 1.0) * step(-0.03, d) * step(d, 0.14);
	col = mix(col, trim, tr);
	em += tr * 0.6;
	// hair shine band
	float s = 1.0 - smoothstep(0.0, 0.035, abs(wpos.y - sheen_y - sin(a * 5.0) * 0.015));
	col = mix(col, vec3(1.0), s * 0.55);
	ALBEDO = col;
	EMISSION = col * em;
	ROUGHNESS = 0.7;
	RIM = rim;
	RIM_TINT = 0.3;
}
