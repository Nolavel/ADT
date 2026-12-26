shader_type spatial;

// Blender vertex alpha says what it is made of (tools/coachwork/export.py): trim (1), steel
// (0.98), enamel (0.94), a window of a dark cab (0.886) or with somebody behind it (0.87),
// and lamps (<0.85), the less the brighter. Some of these have the colour of the enamel: the
// line of light along a train (0.83) and what shines over its doors (0.815). One is white
// at the head of a train and red at its end (0.73). And the police have a red one (0.40) and
// a blue one (0.44) that somebody else turns up and down.

#include "res://vfx/shaders/coach_window.gdshaderinc"

// Whose colour it is: the instance's own, or in a MultiMesh its custom data (HoverFleet).
instance uniform vec3 livery : source_color = vec3(0.35, 0.38, 0.42);
instance uniform bool checks = false;
instance uniform bool cruise = false;
/// Nobody follows it. In a MultiMesh: the alpha of its custom data is a half.
instance uniform bool is_last = false;
/// The room people sit in: half its width, from where to where along it, how high. None if 0.
instance uniform vec4 room = vec4(0.0);
/// How bright the red lamps of the police are, and the blue ones (BrpdCruiser, DroneHull).
instance uniform vec2 beacons = vec2(1.0);
/// The same for all its other lamps (DroneHull). 0 for what has been shot down.
instance uniform float power = 1.0;
/// Pixels a lamp is high at the least, 0 for as it is. The lamps in front and behind are
/// bars, and that far up the middle, metres (HoverShapes.BARS_AT).
uniform float least = 0.0;
uniform vec2 bars_at = vec2(0.395, 0.57);
const float BAR = 0.05;
/// The line along a train: how far up, how wide, and how many pixels of it one sees at the
/// least (tools/coachwork/metro.py). By it one knows a train of the metro from afar.
const float LINE_AT = 0.5775;
const float LINE_WIDE = 0.025;
const float LINE_LEAST = 1.25;
/// The middle of the lamp on the right flank of a cruiser, the other one is on its left. One
/// sees that many pixels of it any way one looks at it.
uniform vec3 beacon_at = vec3(0.0);
const float BEACON_LEAST = 1.8;
const vec3 TAIL = vec3(1.0, 0.035, 0.018);
varying vec3 local;
varying flat vec3 coat;
varying flat vec3 face;
/// Below 0 for what looks at the middle of the room.
varying float outward;

void vertex() {
	bool is_copy = INSTANCE_CUSTOM.a > 0.0;
	coat = is_copy ? INSTANCE_CUSTOM.rgb : livery;
	face = (is_copy ? INSTANCE_CUSTOM.a < 0.75 : is_last) ? TAIL : COLOR.rgb;
	local = VERTEX;
	outward = NORMAL.x * VERTEX.x;
	if (cruise) { local.y -= 1.33; }
	// Not for the sun, which looks on without perspective.
	bool is_line = COLOR.a > 0.825 && COLOR.a < 0.835;
	bool is_bar = least > 0.0 && COLOR.a > 0.5 && COLOR.a < 0.795;
	bool is_beacon = beacon_at.x > 0.0 && COLOR.a < 0.5 && abs(VERTEX.x) > beacon_at.x - 0.2;
	if ((is_line || is_bar || is_beacon) && PROJECTION_MATRIX[3][3] < 0.5) {
		float pixel = distance(MODEL_MATRIX[3].xyz, CAMERA_POSITION_WORLD) * 2.0
				/ (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
		float middle = is_line ? LINE_AT : VERTEX.z < 0.0 ? bars_at.x : bars_at.y;
		float grown = is_line ? pixel * LINE_LEAST / LINE_WIDE : pixel * least / BAR;
		if (is_beacon) {
			vec3 lamp = beacon_at * vec3(sign(VERTEX.x), 1.0, 1.0);
			vec3 corner = VERTEX - lamp;
			VERTEX = lamp + sign(corner) * max(abs(corner), vec3(0.5 * pixel * BEACON_LEAST));
		} else {
			VERTEX.y = middle + (VERTEX.y - middle) * max(1.0, grown);
		}
	}
}

void fragment() {
	float footprint = length(fwidth(local.yz));
	bool enamel = COLOR.a > 0.89 && COLOR.a < 0.97;
	bool polished = enamel || COLOR.a > 0.97 && COLOR.a < 0.99;
	vec3 base = enamel || COLOR.a > 0.81 && COLOR.a < 0.835 ? coat : COLOR.rgb;
	if (COLOR.a > 0.72 && COLOR.a < 0.74) { base = face; }
	if (enamel && checks && local.z > -1.122 && local.z < 1.35 && local.y > -0.897 && local.y < -0.777) {
		float tile = mod(floor(local.z / 0.06) + floor((local.y + 0.897) / 0.06), 2.0);
		float fade = smoothstep(0.02, 0.08, footprint);
		base = mix(mix(vec3(0.009), base, tile), base, fade);
	}
	float wash = sin(dot(local, vec3(3.7, 13.0, 5.1))) * 0.025;
	bool lamp = COLOR.a < 0.85;
	// Without power it is dark glass.
	ALBEDO = base * (0.93 + wash) * (lamp ? clamp(power, 0.12, 1.0) : 1.0);
	ROUGHNESS = polished ? 0.35 + wash : 0.63;
	METALLIC = polished ? 0.28 : 0.09;
	float lit = COLOR.a > 0.5 ? power : COLOR.a < 0.42 ? beacons.x : beacons.y;
	EMISSION = lamp ? base * (1.0 - COLOR.a) * 8.0 * lit : vec3(0.0);
	if (COLOR.a > 0.86 && COLOR.a < 0.89) {
		ALBEDO = WINDOW_GLASS;
		ROUGHNESS = 0.3;
		EMISSION = get_window_light(COLOR.a < 0.88);
	}
	// The lamps of a room fade between 28 and 40 m (HoverBus, MetroCar), and people would see
	// it go dark on its way to them. From there on it shines by itself, at night the more the
	// farther, until its glass has closed (coach_glass.gdshader).
	// Its walls look inwards. What looks outwards is a seat, or already the skin of the roof.
	bool looks_out = outward > 0.0;
	if (abs(local.x) < room.x + (looks_out ? 0.0 : 0.2) && local.z > room.y && local.z < room.z
			&& local.y > -0.01 && local.y < room.w - (looks_out ? 0.45 : 0.0)) {
		float away = length(VERTEX);
		EMISSION += ALBEDO * WINDOW_WARM * (0.4 * smoothstep(28.0, 40.0, away)
				+ 0.9 * city_lights * smoothstep(35.0, 90.0, away));
	}
}
