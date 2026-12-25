// Where somebody on the arteries is, by the clock. Shared by the hovers themselves
// (artery_traffic.gdshader) and the light they leave behind them (artery_trail.gdshader).
// The same sum is done in ArteryNetwork.get_point() for those near the player, who are
// drawn and solid there and left out here.
//
//   INSTANCE_CUSTOM  first texel of the flight, its last second, when in the period it
//                    leaves, and which stretch of the way this one draws: whoever is
//                    so many periods out. After a period it draws the next to come by, so
//                    it never leaves its stretch, and the engine can leave out what is
//                    not in sight.

uniform sampler2D table : filter_nearest, repeat_disable;
uniform float period = 30.0;
/// The clock: whole periods, and seconds into this one.
uniform int periods = 0;
uniform float phase = 0.0;
/// Share of all departures that really fly at this hour.
uniform float share = 1.0;
uniform vec3 eye = vec3(0.0);
/// Nearer to the eye than this somebody else draws them.
uniform float near = 170.0;
/// Who sets out from above that is somebody of the Glare, metres.
uniform float glare = 2500.0;

struct Flight {
	bool is_there;
	/// The first texel tells flights apart, this number the ones of a flight.
	int first;
	int departure;
	/// HoverShapes.Kind.
	int kind;
	bool is_high;
	vec3 at;
	/// Metres a second.
	float speed;
	vec3 ahead;
	vec3 right;
	vec3 up;
};

float dice(int a, int b) {
	uint h = uint(a) * 73856093u ^ uint(b) * 19349663u;
	h ^= h >> 13u;
	h *= 1274126177u;
	h ^= h >> 16u;
	return float(h & 65535u) / 65536.0;
}

vec3 where(int first, int last, int i) {
	int at = first + clamp(i, 0, last);
	int columns = textureSize(table, 0).x;
	return texelFetch(table, ivec2(at % columns, at / columns), 0).xyz;
}

Flight find_flight(vec4 custom) {
	Flight f;
	f.first = int(custom.x + 0.5);
	int last = int(custom.y + 0.5);
	int stretch = int(custom.w + 0.5);
	bool has_left = phase >= custom.z;
	f.departure = periods - stretch - (has_left ? 0 : 1);
	float since = float(stretch) * period + phase - custom.z + (has_left ? 0.0 : period);

	int i = min(int(since), last - 1);
	float t = since - float(i);
	vec3 a = where(f.first, last, i - 1);
	vec3 b = where(f.first, last, i);
	vec3 c = where(f.first, last, i + 1);
	vec3 d = where(f.first, last, i + 2);
	f.at = b + 0.5 * t * (c - a + t * (2.0 * a - 5.0 * b + 4.0 * c - d + t * (3.0 * (b - c) + d - a)));
	vec3 along = 0.5 * (c - a + 2.0 * t * (2.0 * a - 5.0 * b + 4.0 * c - d) + 3.0 * t * t * (3.0 * (b - c) + d - a));
	vec3 push = (2.0 * a - 5.0 * b + 4.0 * c - d) + 3.0 * t * (3.0 * (b - c) + d - a);
	f.speed = length(along);
	// Who they are goes by where they set out from, or they would change on the way up. The
	// same sum as in ArteryTraffic._look_at().
	f.is_high = where(f.first, last, 0).y > glare;
	float roll = dice(f.departure, f.first + 7);
	f.kind = f.is_high || roll < 0.62 ? 0 : roll < 0.85 ? 1 : 2;
	f.is_there = since < float(last) && dice(f.first, f.departure) < share && distance(f.at, eye) >= near;

	// Level but for a lean into the bend and a nose up on the climb.
	f.ahead = normalize(vec3(along.x, along.y * 0.6, along.z) + vec3(1e-4, 0.0, 0.0));
	f.right = normalize(cross(f.ahead, vec3(0.0, 1.0, 0.0)));
	float bank = clamp(dot(push, f.right) / 9.8, -0.6, 0.6);
	f.up = normalize(cross(f.right, f.ahead) + f.right * bank);
	f.right = cross(f.ahead, f.up);
	return f;
}
