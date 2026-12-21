shader_type spatial;
// Procedural stone tiles / bricks based on world position, so floor and walls need no textures.

uniform vec3 color_a : source_color = vec3(0.42, 0.38, 0.47);
uniform vec3 color_b : source_color = vec3(0.52, 0.47, 0.55);
uniform vec3 grout : source_color = vec3(0.16, 0.13, 0.19);
uniform vec2 tile_size = vec2(1.0, 1.0);
uniform float offset_rows = 0.0; // 1.0 = shift every second row by half a tile (bricks)

varying vec3 wpos;
varying vec3 wnorm;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = abs(wnorm);
	vec2 p;
	if (n.y > 0.5) {
		p = wpos.xz;
	} else if (n.x > n.z) {
		p = vec2(wpos.z, wpos.y);
	} else {
		p = vec2(wpos.x, wpos.y);
	}
	vec2 uv = p / tile_size;
	uv.x += offset_rows * 0.5 * mod(floor(uv.y), 2.0);
	vec2 cell = floor(uv);
	vec2 f = fract(uv);
	vec3 c = mix(color_a, color_b, hash(cell));
	c *= 0.93 + 0.07 * hash(floor(uv * 9.0) + cell * 3.1);
	// thin highlight on the top edge of each tile
	c += vec3(0.04) * smoothstep(0.9, 1.0, f.y);
	vec2 edge2 = min(f, 1.0 - f) * tile_size;
	float edge = min(edge2.x, edge2.y);
	ALBEDO = mix(grout, c, smoothstep(0.01, 0.025, edge));
	ROUGHNESS = 0.9;
}
