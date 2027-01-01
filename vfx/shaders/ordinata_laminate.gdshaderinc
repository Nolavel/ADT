#include "res://vfx/shaders/ordinata_sky.gdshaderinc"

uniform bool windshield = false;
uniform vec2 blade = vec2(1.0);
uniform vec4 film = vec4(0.0); // moisture, blade fraction, dry fraction, returning
varying vec3 panel;

void vertex() {
	panel = VERTEX;
}

vec2 bead_seed(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.103, 0.113, 0.097));
	q += dot(q, q.yzx + 19.19);
	return fract((q.xx + q.yz) * q.zy);
}

// Water stays on the glass when the camera turns. The first outward stroke
// must not clean the upper part of the pane before the blade reaches it.
vec2 moisture(vec2 p) {
	float height = (p.y + 1.148 - 0.46 * p.x * p.x) / blade.y;
	float lane = (1.0 - smoothstep(blade.x - 0.004, blade.x, abs(p.x))) * step(0.0, height) * step(height, 1.0);
	float passed = max(film.w, 1.0 - smoothstep(film.y, film.y + 0.006, height));
	float swept = lane * max(passed, film.z);
	float drag = smoothstep(0.83, 0.98, bead_seed(vec2(floor(p.x * 181.0), 2.0)).x);
	float fog = film.x * (1.0 - swept * (0.96 - 0.19 * drag));
	vec2 cell = p * vec2(68.0, 55.0);
	vec2 seed = bead_seed(floor(cell));
	vec2 local = fract(cell) - (0.22 + 0.56 * seed);
	float radius = length(local) / (0.06 + 0.16 * seed.x);
	float bead = (1.0 - smoothstep(0.72, 1.12, radius)) * smoothstep(0.15, 0.88, seed.y);
	return vec2(fog, fog * bead * (0.49 + smoothstep(0.0, 0.17, local.y)));
}

// Bonded smoke glass. Light through the cabin at eye height, darker as it turns away.
void fragment() {
	if (!FRONT_FACING) {
		NORMAL = -NORMAL;
	}
	float edge = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = vec3(0.011, 0.028, 0.044);
	METALLIC = 0.32;
	ROUGHNESS = 0.15;
	vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, NORMAL);
	vec3 fill = reflected_sky(ray, edge) * (FRONT_FACING ? 0.83 : 0.12);
	EMISSION = OUTPUT_IS_SRGB ? sqrt(fill) * 0.77 : fill;
	ALPHA = FRONT_FACING ? 0.61 + edge * 0.35 : 0.13 + edge * 0.18;
	if (windshield && panel.z < 0.0 && film.x > 0.001) {
		vec2 water = moisture(panel.xz);
		ALPHA = min(0.98, ALPHA + 0.18 * water.x + 0.59 * water.y);
		ROUGHNESS += 0.19 * water.x;
		EMISSION += vec3(0.45, 0.63, 0.73) * (0.11 * water.x + 0.71 * water.y);
	}
}
