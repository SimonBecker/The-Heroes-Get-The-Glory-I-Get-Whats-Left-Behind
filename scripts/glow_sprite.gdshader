shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, fog_disabled;
// Soft additive glow on a quad. mode 0: round glow, 1: torch flame (flickering teardrop), 2: magic circle on the floor.

uniform vec4 color : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform vec4 core : source_color = vec4(1.0, 1.0, 0.9, 1.0);
uniform int mode = 0;
uniform float strength = 1.0;
uniform float seed = 0.0;
uniform bool billboard = true;

void vertex() {
	if (billboard) {
		// keep upright, turn only around the vertical axis towards the camera
		vec3 scale = vec3(length(MODEL_MATRIX[0].xyz), length(MODEL_MATRIX[1].xyz), length(MODEL_MATRIX[2].xyz));
		vec3 to_cam = normalize((INV_VIEW_MATRIX[3].xyz - MODEL_MATRIX[3].xyz) * vec3(1.0, 0.0, 1.0) + vec3(0.0001));
		vec3 right = normalize(cross(vec3(0.0, 1.0, 0.0), to_cam));
		vec3 world = MODEL_MATRIX[3].xyz + right * VERTEX.x * scale.x + vec3(0.0, 1.0, 0.0) * VERTEX.y * scale.y;
		POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(world, 1.0);
	} else {
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	}
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = fract(sin(dot(i, vec2(127.1, 311.7))) * 43758.5);
	float b = fract(sin(dot(i + vec2(1, 0), vec2(127.1, 311.7))) * 43758.5);
	float c = fract(sin(dot(i + vec2(0, 1), vec2(127.1, 311.7))) * 43758.5);
	float d = fract(sin(dot(i + vec2(1, 1), vec2(127.1, 311.7))) * 43758.5);
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	vec3 c = vec3(0.0);
	if (mode == 0) {
		float r = length(p);
		float a = pow(max(0.0, 1.0 - r), 2.2);
		c = mix(color.rgb, core.rgb, pow(max(0.0, 1.0 - r), 6.0)) * a;
	} else if (mode == 1) {
		float t = TIME * 3.0 + seed;
		vec2 q = vec2(p.x, -p.y);
		q.x += (noise(vec2(q.y * 2.0 - t * 1.2, seed)) - 0.5) * 0.22 * (q.y + 1.0);
		float w = 0.75 * pow(max(0.0, 1.0 - (q.y + 1.0) * 0.5), 0.8) * smoothstep(-1.05, -0.55, q.y) + 0.0001;
		float n = noise(vec2(q.x * 4.0, q.y * 3.0 - t * 2.0));
		float f = 1.0 - smoothstep(0.35, 1.0, abs(q.x) / w + n * 0.25);
		f += pow(max(0.0, 1.0 - length(p * vec2(1.0, 0.8))), 2.0) * 0.35;
		float hot = 1.0 - smoothstep(0.0, 0.6, abs(q.x) / w + (q.y + 0.6) * 0.5);
		c = mix(color.rgb, core.rgb, hot) * f;
	} else {
		float r = length(p);
		float a = atan(p.y, p.x);
		float ring = (1.0 - smoothstep(0.0, 0.03, abs(r - 0.92))) + (1.0 - smoothstep(0.0, 0.02, abs(r - 0.78)));
		float runes = step(0.8, r) * step(r, 0.9) * step(0.55, noise(vec2(a * 6.0 + TIME * 0.4, 1.0)) ) * 0.6;
		float star = 0.0;
		for (int i = 0; i < 3; i++) {
			float ang = float(i) * 1.0472 + TIME * 0.15;
			vec2 dir = vec2(cos(ang), sin(ang));
			star += (1.0 - smoothstep(0.0, 0.02, abs(dot(p, vec2(-dir.y, dir.x))))) * step(r, 0.78);
		}
		float inner = pow(max(0.0, 1.0 - r), 3.0) * 0.5;
		c = color.rgb * (ring + runes + star * 0.5 + inner) * step(r, 1.0);
	}
	ALBEDO = c * strength;
}
