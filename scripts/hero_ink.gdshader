shader_type spatial;
// The heroes' paint: soft watercolor with two light steps, and the face drawn straight onto the head,
// so the figures look like their hand-drawn portraits in Lumina's hero book.
#include "res://scripts/hero_ink.gdshaderinc"

uniform vec3 armor_tint : source_color = vec3(1.0); // Rüstella's armor changes

// the face, in units of half a head: -1..1
uniform vec2 face_center = vec2(0.0);
uniform vec2 face_size = vec2(0.26, 0.25);
uniform vec3 iris_top : source_color = vec3(0.3, 0.2, 0.5);
uniform vec3 iris_bottom : source_color = vec3(0.6, 0.45, 0.8);
uniform vec3 lash : source_color = vec3(0.16, 0.08, 0.09);
uniform vec2 eye_pos = vec2(0.43, -0.13);
uniform vec2 eye_r = vec2(0.225, 0.3);
uniform float lid = 0.3; // height of the upper lid: small = sleepy or grim
uniform float lid_tilt = 0.0; // > 0 = angry
uniform float brow_y = 0.36;
uniform float brow_tilt = 0.0; // > 0 = angry, < 0 = worried
uniform vec2 look = vec2(0.0);
uniform float pupil_w = 0.07;
uniform int mouth = 0; // 0 smile, 1 big grin, 2 flat, 3 pout, 4 snarl with fangs, 5 awkward laugh
uniform vec2 mouth_pos = vec2(0.0, -0.56);
uniform float blush_amount = 0.6;
uniform bool plaster = false;
uniform float blink = 0.0;

varying vec3 lp;
varying float mat_id;

void vertex() {
	lp = VERTEX;
	mat_id = UV2.y;
	VERTEX = sway(VERTEX, COLOR.a);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float noise(vec3 x) {
	vec3 i = floor(x);
	vec3 f = fract(x);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y),
		mix(mix(hash(i + vec3(0, 0, 1)), hash(i + vec3(1, 0, 1)), f.x), mix(hash(i + vec3(0, 1, 1)), hash(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float seg(vec2 p, vec2 a, vec2 b) {
	vec2 pa = p - a;
	vec2 ba = b - a;
	return length(pa - ba * clamp(dot(pa, ba) / dot(ba, ba), 0.0, 1.0));
}

float ell(vec2 p, vec2 r) {
	return (length(p / r) - 1.0) * min(r.x, r.y);
}

// 1 inside, 0 outside, with a soft edge of one pixel
float ink(float d, float px) {
	return 1.0 - smoothstep(-px, px, d);
}

vec3 paint_face(vec3 col, vec2 p, float px, inout float shine) {
	vec3 red = vec3(0.72, 0.13, 0.12);
	for (int s = -1; s <= 1; s += 2) {
		float sx = float(s);
		// blush with a few pen strokes
		vec2 bp = p - vec2(sx * 0.6, -0.47);
		col = mix(col, vec3(0.95, 0.32, 0.27), (1.0 - smoothstep(0.2, 1.0, length(bp / vec2(0.24, 0.14)))) * blush_amount);
		for (int k = -1; k <= 1; k++) {
			vec2 o = vec2(float(k) * 0.08, 0.0);
			col = mix(col, red, ink(seg(bp, o - vec2(0.025, 0.045), o + vec2(0.025, 0.045)) - 0.007, px) * 0.6 * blush_amount);
		}
		// the eye: an oval, cut off by the upper lid
		vec2 q = p - vec2(sx * eye_pos.x, eye_pos.y);
		float inner = -sx * q.x; // towards the nose
		float top = mix(lid - lid_tilt * inner, -eye_r.y * 0.6, blink);
		float d = max(ell(q, eye_r), q.y - top);
		vec3 white = mix(vec3(0.97, 0.94, 0.9), vec3(0.75, 0.68, 0.72), smoothstep(top - 0.16, top, q.y));
		vec2 iq = q - look;
		float di = ell(iq, vec2(eye_r.x * 0.72, eye_r.y * 0.86));
		float g = clamp((iq.y / eye_r.y + 0.8) / 1.5, 0.0, 1.0);
		vec3 iris = mix(iris_bottom, iris_top, g);
		iris = mix(iris, iris_top * 0.25, ink(abs(di) - 0.014, px));
		iris = mix(iris, iris_top * 0.12, ink(ell(iq, vec2(pupil_w, eye_r.y * 0.42)), px));
		vec3 eye = mix(white, iris, ink(di, px));
		float hl = min(ell(iq - vec2(-0.05, min(0.09, top - 0.07)), vec2(0.045, 0.055)), ell(iq - vec2(0.05, -0.12), vec2(0.022, 0.025)));
		eye = mix(eye, vec3(1.0), ink(hl, px));
		float in_eye = ink(d, px);
		col = mix(col, eye, in_eye);
		shine = max(shine, in_eye);
		// lashes: thick above, a thin line below, a flick at the outer corner
		float up = smoothstep(-0.06, 0.1, q.y + eye_r.y * 0.35);
		float line = max(d, -d - 0.012) - mix(0.004, 0.034, up);
		vec2 corner = vec2(sx * eye_r.x * 0.93, min(eye_r.y * 0.35, top + lid_tilt * eye_r.x * 0.5));
		line = min(line, seg(q, corner, corner + vec2(sx * 0.075, 0.035)) - 0.018);
		col = mix(col, lash, ink(line, px));
		// eyebrow
		vec2 b0 = vec2(sx * (eye_pos.x - 0.17), brow_y - brow_tilt * 0.17);
		vec2 b1 = vec2(sx * (eye_pos.x + 0.17), brow_y + brow_tilt * 0.17 - 0.03);
		vec2 bend = vec2(0.0, 0.035 * (1.0 - pow((p.x * sx - eye_pos.x) / 0.17, 2.0)));
		col = mix(col, lash, ink(seg(p - bend, b0, b1) - 0.017, px) * 0.9);
	}
	// a hint of a nose
	col = mix(col, red, ink(seg(p, vec2(0.0, -0.36), vec2(0.015, -0.375)) - 0.01, px) * 0.6);
	// mouth
	vec2 m = p - mouth_pos;
	vec3 line_c = vec3(0.17, 0.05, 0.05);
	vec3 deep = vec3(0.42, 0.07, 0.07);
	vec3 tongue = vec3(0.85, 0.32, 0.3);
	if (mouth == 0) {
		float d = max(abs(length(m - vec2(0.0, 0.13)) - 0.15) - 0.012, m.y - 0.05);
		col = mix(col, line_c, ink(d, px));
	} else if (mouth == 1 || mouth == 5) {
		vec2 r = mouth == 1 ? vec2(0.3, 0.27) : vec2(0.23, 0.17);
		float roof = m.y - 0.09 - m.x * m.x * 0.5;
		float d = max(ell(m - vec2(0.0, 0.08), r), roof);
		vec3 c = mix(deep, tongue, ink(ell(m - vec2(0.0, 0.08 - r.y), vec2(r.x * 0.7, r.y * 0.55)), px));
		c = mix(c, vec3(0.96, 0.93, 0.88), ink(-(roof + r.y * 0.3), px));
		col = mix(col, c, ink(d, px));
		col = mix(col, line_c, ink(abs(d) - 0.012, px));
	} else if (mouth == 2) {
		col = mix(col, line_c, ink(seg(m, vec2(-0.09, 0.0), vec2(0.09, 0.005)) - 0.011, px));
	} else if (mouth == 3) {
		float d = max(abs(length(m + vec2(0.0, 0.08)) - 0.09) - 0.011, -m.y - 0.035);
		col = mix(col, line_c, ink(d, px));
	} else {
		// snarl: a crooked box with four fangs
		vec2 a = abs(m - vec2(0.0, 0.02));
		float d = max(a.x - 0.21 + m.y * 0.35, a.y - 0.13 + a.x * a.x * 0.8) ;
		vec3 c = mix(deep, tongue, ink(ell(m + vec2(0.0, 0.11), vec2(0.15, 0.08)), px));
		float f1 = max(abs(abs(m.x) - 0.12) - (m.y + 0.02) * 0.3, -m.y - 0.02);
		float f2 = max(abs(abs(m.x) - 0.15) + (m.y + 0.03) * 0.35, m.y + 0.03);
		c = mix(c, vec3(0.98, 0.95, 0.9), ink(min(f1, f2), px));
		col = mix(col, c, ink(d, px));
		col = mix(col, line_c, ink(abs(d) - 0.013, px));
	}
	if (plaster) {
		vec2 q = p - vec2(0.66, -0.5);
		q = vec2(q.x * 0.94 - q.y * 0.34, q.x * 0.34 + q.y * 0.94);
		vec2 a = abs(q) - vec2(0.11, 0.035);
		float d = length(max(a, 0.0)) - 0.03;
		col = mix(col, vec3(0.88, 0.62, 0.4), ink(d, px));
		col = mix(col, vec3(0.96, 0.82, 0.62), ink(max(abs(q.x) - 0.045, d), px));
		col = mix(col, line_c, ink(abs(d) - 0.007, px) * 0.8);
	}
	return col;
}

void fragment() {
	int id = int(mat_id + 0.5);
	vec3 srgb = COLOR.rgb;
	float self_light = 0.42;
	float rough = 0.85;
	// watercolor: pigment gathers in soft clouds, with some paper grain on top
	float cloud = noise(lp * 9.0) * 0.6 + noise(lp * 26.0) * 0.4;
	float grain = noise(lp * 160.0);
	if (id == 1 || id == 6) {
		// metal: slanted light and dark brush strokes that slide with the view
		float band = sin((lp.y + lp.x * 0.7) * 24.0 + NORMAL.x * 5.0 + NORMAL.y * 3.0);
		srgb *= mix(0.72, 1.12, smoothstep(-0.5, 0.6, band));
		srgb = mix(srgb, vec3(1.0), smoothstep(0.88, 0.97, band) * 0.55);
		if (id == 1) srgb *= pow(armor_tint, vec3(1.0 / 1.4));
	} else if (id == 3) {
		self_light = 0.9;
	}
	srgb *= mix(0.86, 1.1, cloud) * mix(0.96, 1.03, grain);
	// soft, light watercolor tones: the violet dungeon light darkens and saturates them enough
	srgb = mix(srgb, vec3(dot(srgb, vec3(0.3, 0.59, 0.11))), 0.14) * 0.95 + 0.05;
	vec3 col = pow(clamp(srgb, 0.0, 1.0), vec3(1.4));
	float shine = 0.0;
	if (id == 5) {
		vec2 p = (lp.xy - face_center) / face_size;
		float px = max(fwidth(p.x), fwidth(p.y)) * 0.8 + 0.002;
		if (lp.z > 0.02) {
			vec3 painted = paint_face(col, p, px, shine);
			col = mix(col, painted, smoothstep(0.02, 0.06, lp.z));
		}
	}
	// the paint gets darker towards the edges, like in the portraits
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	col *= mix(0.72, 1.0, smoothstep(0.1, 0.6, facing));
	if (id == 4) { // wet slime highlights
		col = mix(col, vec3(0.75, 0.88, 1.0), smoothstep(0.7, 0.74, noise(lp * 5.0 + NORMAL * 1.3)) * smoothstep(0.1, 0.6, NORMAL.y) * 0.8);
		self_light = 0.42;
	}
	ALBEDO = col;
	EMISSION = col * (self_light + shine * 0.25);
	ROUGHNESS = rough;
	SPECULAR = 0.1;
}

void light() {
	// two soft steps of light instead of a smooth gradient
	float l = dot(NORMAL, LIGHT);
	float s = smoothstep(-0.08, 0.1, l) * 0.55 + smoothstep(0.35, 0.55, l) * 0.35;
	DIFFUSE_LIGHT += s * ATTENUATION * LIGHT_COLOR / PI;
}
