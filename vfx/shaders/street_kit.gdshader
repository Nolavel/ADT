shader_type spatial;

// What the streets of the island are made of: plaster, tin, stone, lit glass (tools/street_kit).
//   COLOR.rgb  the warm light of the street that falls there, COLOR.a how much of the sky does; both by their square root
//   UV         which of the paints, and the cold light of the floodlights over it, by its square root
// All light that never moves is baked: it is brighter than any lamp the frame could pay for, and
// lies in corners no screen effect finds. Whoever walks there is lit by StreetLights.
// Wet stone mirrors lit canopies, signs and shops: it knows where those near to it are. That shows more
// of them than the screen could, and costs a fraction of a screen effect.
// The measures are metres in the frame of the piece. Pictures: tools/street_kit/make_grain.py.

const int PLASTER = 0;
const int TIN = 1;
const int PAINT = 2;
const int SLABS = 3;
const int GLASS = 4;
const int PANE = 5;
const int LANTERN = 6;
const int GLOW = 7;
const int WATER = 8;
const int ROCK = 9;

const vec3 RUST = vec3(0.17, 0.060, 0.024);
/// The camera of the sketches: what is one there is that much here.
const float EXPOSED = 1.74;

global uniform float city_lights;

uniform sampler2D grain : filter_linear_mipmap, repeat_enable;
uniform sampler2D cells : filter_linear_mipmap, repeat_enable;
/// Colour and share of rust; which kind, roughness (or how wet), metal, how bright it burns.
uniform vec4 paints[64];
uniform vec4 finish[64];
uniform float warm_top = 6.0;
uniform float cold_top = 4.0;
uniform vec3 cold_tint : source_color = vec3(0.71, 0.92, 0.96);
/// The light from above by day, where mirrors bring the sun down (StreetPiece.is_sunny). Black: floodlights, and they sleep.
uniform vec3 brought_sun = vec3(0.0);
/// The sky of the game is one flat colour, no brighter where there is all of it. What little of it gets into a
/// slot between houses has to count for more by day, or it is always night in there.
uniform float skylight = 1.0;
uniform float skylight_by_day = 7.0;
/// Lit rectangles, four each (StreetPiece.shines), and which of them lie nearest to a group.
uniform vec4 shines[256];
instance uniform ivec4 mirrored = ivec4(-1);
instance uniform ivec4 mirrored_too = ivec4(-1);
/// What stands in the air at the far end of the street: wet stone takes it at a low angle.
uniform vec3 haze : source_color = vec3(0.42, 0.54, 0.56);
/// How much of it burns while the sun is up.
uniform float by_day : hint_range(0.0, 1.0) = 0.6;

varying flat vec4 paint;
varying flat vec4 look;
varying flat vec3 facing;
varying flat vec3 eye;
varying vec3 at;
varying float away;
varying float cold;

/// A noise is stored two and a half times as strong round its middle.
float from_to(float noise, float low, float high) {
	return smoothstep(0.5 + (low - 0.5) * 2.5, 0.5 + (high - 0.5) * 2.5, noise);
}

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

/// What a ray from the ground meets of them. A rough stone smears that, upwards far more than sideways: `smear` is how far
/// a ray goes astray both ways, to a metre of its length. How bright the warm ones burn, and the cold ones from above.
vec3 mirror(vec3 from, vec3 ray, vec3 up, vec2 smear, float warm, float chill) {
	vec3 aside = normalize(cross(ray, up)) * smear.x;
	vec3 upward = normalize(up - ray * dot(up, ray)) * smear.y;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < 8; i++) {
		int which = 4 * (i < 4 ? mirrored[i] : mirrored_too[i - 4]);
		if (which < 0) {
			break;
		}
		vec4 middle = shines[which];
		vec4 wide = shines[which + 1];
		vec3 high = shines[which + 2].xyz;
		vec3 face = cross(wide.xyz, high);
		float slant = dot(ray, face);
		float long = dot(middle.xyz - from, face) / slant;
		if (long <= 0.0 || (slant > 0.0 && middle.w < 0.5)) {
			continue;
		}
		vec3 hit = from + ray * long - middle.xyz;
		vec3 a = long * (aside - ray * dot(aside, face) / slant);
		vec3 b = long * (upward - ray * dot(upward, face) / slant);
		// One is the edge.
		vec2 out_there = abs(vec2(dot(hit, wide.xyz), dot(hit, high)));
		vec2 blur = abs(vec2(dot(a, wide.xyz), dot(a, high))) + abs(vec2(dot(b, wide.xyz), dot(b, high))) + 0.01;
		vec2 share = (1.0 - smoothstep(1.0 - blur, 1.0 + blur, out_there)) / max(vec2(1.0), blur);
		sum += shines[which + 3].rgb * share.x * share.y * mix(warm, chill, wide.w);
	}
	return sum;
}

void vertex() {
	eye = (CAMERA_POSITION_WORLD - MODEL_MATRIX[3].xyz) * mat3(MODEL_MATRIX);
	int which = int(UV.x + 0.5);
	paint = paints[which];
	look = finish[which];
	facing = NORMAL;
	at = VERTEX;
	cold = UV.y;
	away = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	int kind = int(look.x + 0.5);
	bool is_flat = abs(facing.y) > 0.7;
	// Along the wall and up it, whichever way it faces.
	vec3 along = is_flat ? vec3(1.0, 0.0, 0.0) : normalize(vec3(facing.z, 0.0, -facing.x));
	vec3 up = is_flat ? vec3(0.0, 0.0, 1.0) : vec3(0.0, 1.0, 0.0);
	vec2 p = vec2(dot(at, along), dot(at, up));
	vec3 base = paint.rgb;
	vec3 color = base;
	vec3 lit = vec3(0.0);
	float rough = look.y;
	float metal = look.z;
	float gleam = 0.35;
	vec2 slope = vec2(0.0);
	float dusk = smoothstep(0.0, 0.25, city_lights);
	float burning = mix(by_day, 1.0, dusk);

	if (kind == PLASTER) {
		float big = texture(grain, p / 24.0).r;
		float stain = from_to(texture(grain, p * vec2(2.1 / 25.0, 0.13 / 2.0)).g, 0.52, 0.72);
		color = mix(base, base * 0.62, from_to(big, 0.35, 0.68));
		color = mix(color, min(base * 1.55, 1.0), 0.55 * texture(cells, p * vec2(0.42, 0.62) / 16.0).r);
		color = mix(color, base * 0.22, 0.62 * stain);
		color = mix(color, min(base * 1.9, 1.0), 0.35 * from_to(texture(grain, p * vec2(1.3 / 25.0, 0.1 / 2.0) + vec2(0.37, 0.61)).g, 0.60, 0.74));
		color = mix(color, vec3(0.20, 0.075, 0.03), paint.a * from_to(texture(grain, p * vec2(1.7 / 20.0, 0.22 / 3.0)).b, 0.60, 0.70));
		float height = at.y - 1.6 * (0.5 + (big - 0.5) / 2.5);
		color = mix(color, vec3(0.018, 0.022, 0.022), 0.7 * (1.0 - smoothstep(-0.6, 1.5, height)));
		rough = mix(look.y, look.y - 0.32 - look.z, stain);
		metal = 0.0;
		slope = (texture(cells, p / 4.0).ba - 0.5) * 0.22;
	} else if (kind == TIN) {
		const float WAVE = 0.105;
		float fine = 1.0 - smoothstep(0.18, 0.45, fwidth(p.x) / WAVE);
		float wave = sin(p.x * TAU / WAVE);
		color = base * mix(0.55, 1.35, hash(vec2(floor(p.x / 0.92), 7.0)));
		color = mix(color, vec3(0.17, 0.058, 0.022), paint.a * from_to(texture(grain, p * vec2(1.6 / 20.0, 0.5 / 3.0)).b, 0.47, 0.62));
		color = mix(color, vec3(0.03, 0.026, 0.024), 0.5 * from_to(texture(grain, p * 0.8 / 8.0 + 0.3).r, 0.55, 0.75));
		color = mix(color, vec3(0.02, 0.018, 0.018), mix(0.27, 0.55 * (1.0 - smoothstep(-1.0, 0.2, wave)), fine));
		slope = vec2(-cos(p.x * TAU / WAVE) * 0.9 * fine, 0.0);
	} else if (kind == PAINT || kind == ROCK) {
		color = mix(base, base * 0.55, from_to(texture(grain, p * 0.9 / 8.0).r, 0.35, 0.70));
		color = mix(color, RUST, paint.a * from_to(texture(grain, p * 2.3 / 8.0 + 0.7).r, 0.53, 0.66));
		slope = (texture(cells, p / 2.2).ba - 0.5) * 0.12;
	} else if (kind == SLABS) {
		// Stones that have sunk unevenly; water stands in the hollows.
		vec2 stone = vec2(look.z, look.y);
		vec2 q = p / stone;
		q.x += 0.5 * mod(floor(q.y), 2.0);
		vec2 joint = (0.5 - abs(fract(q) - 0.5)) * stone;
		float fine = 1.0 - smoothstep(0.015, 0.09, max(fwidth(p.x), fwidth(p.y)));
		float gap = (1.0 - smoothstep(0.011, 0.026, min(joint.x, joint.y))) * fine;
		float broad = texture(grain, p * 0.42 / 8.0).r;
		float pool = from_to(broad + (texture(grain, p * 2.2 / 8.0).r - 0.5) * 0.16, 0.665 - 0.13 * paint.a, 0.70 - 0.13 * paint.a);
		float damp = from_to(texture(grain, p * 0.34 / 8.0 + 0.43).r, 0.30, 0.60);
		color = base * mix(mix(0.62, 1.25, hash(floor(q))), 0.12, gap);
		color = mix(color, base * 0.45, 0.6 * from_to(texture(grain, p * 0.5 / 8.0 + 0.17).r, 0.42, 0.70));
		color = mix(color, vec3(0.10, 0.062, 0.036), 0.55 * from_to(texture(grain, p * 1.7 / 8.0 + 0.61).r, 0.60, 0.72));
		color = mix(color, vec3(0.02, 0.024, 0.025), 0.45 * damp);
		color = mix(color, vec3(0.012, 0.015, 0.016), 0.8 * pool);
		rough = (1.0 - pool) * mix(0.50, 0.19, damp) + 0.035;
		gleam = 0.55;
		metal = 0.0;
		slope = (texture(cells, p / 5.0).ba - 0.5) * 0.045 * (1.0 - pool);
		float low = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
		lit = haze * COLOR.a * 0.4 * pow(low, 5.0) * (1.0 - smoothstep(0.05, 0.6, rough)) * dusk / EXPOSED;
	} else if (kind == WATER) {
		float streak = from_to(texture(grain, p.yx * vec2(1.5 / 20.0, 0.35 / 3.0) + vec2(0.0, TIME * 0.05)).b, 0.53, 0.64);
		color = mix(base, vec3(0.62, 0.72, 0.72), paint.a * streak);
		rough = 0.07;
		gleam = 0.55;
		metal = 0.0;
		slope = (texture(cells, p / 3.0 + vec2(TIME * 0.03, 0.0)).ba - 0.5) * 0.4;
	} else if (kind == PANE) {
		// Every room has a light of its own, a blind, a shape behind the glass.
		vec2 room = floor(vec2(p.x * 0.36 + 0.13, at.y * 0.36));
		float who = hash(room + 11.0);
		lit = mix(base, vec3(base.r, base.g * 0.72, base.b * 0.42), hash(room + 3.0));
		lit = mix(lit, vec3(0.55, 0.85, 0.80), smoothstep(0.80, 0.86, hash(room + 29.0)));
		float shape = from_to(texture(grain, p * vec2(1.4, 0.8) * 1.5 / 8.0).r, 0.50, 0.56);
		lit *= look.w * (0.35 + 0.95 * who) * (1.0 - 0.62 * shape);
		// People put out the light when they leave, and somebody is always up.
		lit *= mix(0.35 * step(0.7, who), 1.0, dusk);
		color = vec3(0.012);
		rough = 0.08;
	} else if (kind == LANTERN) {
		// Tubes behind the skin show as brighter bands, dirt has settled at its foot.
		float band = 0.62 + 0.22 * sin(at.y * 9.0);
		float dirt = from_to(texture(grain, p * vec2(1.1, 0.5) / 8.0 + 0.21).r, 0.30, 0.62);
		// Here and there a tube has gone out.
		float dead = from_to(texture(grain, p * vec2(0.5, 0.2) / 8.0 + 0.57).r, 0.36, 0.47);
		lit = mix(vec3(base.r * 0.9, base.g * 0.56, base.b * 0.35), vec3(base.r, min(base.g * 1.15, 1.0), base.b * 1.5), 0.8 * dirt);
		lit *= 0.86 * look.w * band * (0.38 + 0.75 * dirt) * (0.45 + 0.75 * dead) * burning;
		color = vec3(0.05, 0.03, 0.02);
		rough = 0.35;
	} else if (kind == GLOW) {
		float uneven = paint.a;
		lit = base * look.w * (1.0 - uneven + 2.0 * uneven * texture(grain, p * 0.8 / 8.0).r) * burning;
		color = vec3(0.02);
		rough = 0.4;
	}

	float near = 1.0 - smoothstep(18.0, 60.0, away);
	vec3 bent = normalize(facing - (along * slope.x + up * slope.y) * near);
	if (kind == SLABS || kind == WATER) {
		vec3 ray = normalize(at - eye);
		float low = clamp(-dot(ray, bent), 0.05, 1.0);
		float least = 0.16 * gleam * gleam;
		float shiny = least + (max(1.0 - rough, least) - least) * pow(1.0 - low, 5.0);
		// Under a roof nothing comes from above.
		float open = smoothstep(0.05, 0.2, COLOR.a * COLOR.a);
		lit += shiny * mirror(at, reflect(ray, bent), facing, vec2(low, 1.0) * (2.0 * rough * rough + 0.004), burning, dusk * open);
		// At night that is all it shows: the sky the engine would add is not to be seen from down there.
		RADIANCE = vec4(vec3(0.0), dusk);
	}

	vec3 warm = COLOR.rgb * COLOR.rgb * warm_top;
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
	SPECULAR = gleam;
	AO = COLOR.a * COLOR.a * mix(skylight_by_day, skylight, dusk);
	vec3 chill = cold * cold * cold_top * mix(brought_sun, cold_tint * (brought_sun.r > 0.0 ? 0.35 : 1.0), dusk);
	EMISSION = (color * (1.0 - metal) * (warm * burning + chill) + lit) * EXPOSED;
	if (slope != vec2(0.0)) {
		NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(bent, 0.0)).xyz);
	}
}
