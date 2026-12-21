shader_type spatial;
render_mode diffuse_toon, specular_toon;
// Lumina's anime face, drawn straight onto her head sphere (no texture needed).
// Works in the sphere mesh's own space: +z is the front, the mesh has radius 0.5.

uniform vec3 skin : source_color = vec3(1.0, 0.89, 0.82);
uniform vec3 iris_top : source_color = vec3(0.42, 0.22, 0.72);
uniform vec3 iris_bottom : source_color = vec3(1.0, 0.8, 0.4);
uniform vec3 lash : source_color = vec3(0.22, 0.14, 0.26);
uniform vec3 blush : source_color = vec3(1.0, 0.55, 0.62);
uniform float blink = 0.0; // 0 = eyes open, 1 = closed

varying vec3 lp;

void vertex() {
	lp = VERTEX;
}

float ellipse(vec2 p, vec2 c, vec2 r) {
	vec2 d = (p - c) / r;
	return length(d);
}

void fragment() {
	vec3 col = skin;
	float emit = 0.0;
	vec2 p = lp.xy * 2.0; // -1..1 across the face
	if (lp.z > 0.05) {
		// soft blush under the eyes
		for (int s = -1; s <= 1; s += 2) {
			float b = ellipse(p, vec2(float(s) * 0.5, -0.36), vec2(0.17, 0.08));
			col = mix(col, blush, (1.0 - smoothstep(0.3, 1.0, b)) * 0.55);
		}
		// small smile
		vec2 m = p - vec2(0.0, -0.5);
		float smile = abs(length(m - vec2(0.0, 0.13)) - 0.13);
		float smile_mask = step(m.y, 0.04) * step(abs(m.x), 0.1);
		col = mix(col, vec3(0.75, 0.35, 0.42), (1.0 - smoothstep(0.012, 0.024, smile)) * smile_mask);
		// big anime eyes
		for (int s = -1; s <= 1; s += 2) {
			float sx = float(s);
			vec2 c = vec2(sx * 0.36, -0.04);
			float open = max(0.04, 1.0 - blink);
			vec2 q = p - c;
			q.y /= open;
			float e = ellipse(q, vec2(0.0), vec2(0.19, 0.25));
			if (e < 1.0) {
				// white of the eye, then the iris with a gradient, pupil and two highlights
				vec3 ec = vec3(0.98, 0.97, 1.0);
				float ir = ellipse(q, vec2(sx * 0.01, -0.02), vec2(0.165, 0.225));
				if (ir < 1.0) {
					float g = clamp((q.y + 0.2) / 0.42, 0.0, 1.0);
					ec = mix(iris_bottom, iris_top, g);
					ec = mix(ec, iris_top * 0.4, smoothstep(0.75, 1.0, ir));
					float pu = ellipse(q, vec2(sx * 0.01, 0.0), vec2(0.07, 0.1));
					ec = mix(ec * 0.45, ec, smoothstep(0.8, 1.0, pu));
					emit = 0.5;
				}
				float h1 = ellipse(q, vec2(sx * 0.01 - 0.06, 0.08), vec2(0.06, 0.07));
				float h2 = ellipse(q, vec2(sx * 0.01 + 0.06, -0.11), vec2(0.03, 0.03));
				ec = mix(vec3(1.0), ec, smoothstep(0.7, 1.0, min(h1, h2)));
				if (min(h1, h2) < 1.0) emit = 1.0;
				col = mix(ec, lash, smoothstep(0.86, 0.96, e));
			}
			// thick upper lash line with a little flick at the outer corner
			vec2 lq = p - c;
			float top = 0.25 * open;
			float arc = ellipse(lq, vec2(0.0, -0.02 * open), vec2(0.215, top + 0.045));
			float upper = step(0.03 * open, lq.y) * (1.0 - smoothstep(0.92, 1.0, arc)) * smoothstep(0.78, 0.86, arc);
			float flick = (1.0 - smoothstep(0.0, 0.035, length(lq - vec2(sx * 0.21, 0.14 * open + 0.03)))) ;
			col = mix(col, lash, clamp(upper + flick, 0.0, 1.0));
			// thin eyebrow
			float brow = abs(ellipse(p, vec2(sx * 0.36, 0.14), vec2(0.2, 0.3)) - 1.0);
			float brow_mask = step(0.36, p.y) * step(abs(p.x - sx * 0.36), 0.15);
			col = mix(col, lash * 1.6, (1.0 - smoothstep(0.02, 0.05, brow)) * brow_mask * 0.8);
		}
	}
	ALBEDO = col;
	EMISSION = col * emit * 0.5;
	ROUGHNESS = 0.8;
	RIM = 0.1;
	RIM_TINT = 0.6;
}
