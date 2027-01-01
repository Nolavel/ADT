shader_type spatial;
render_mode unshaded, cull_back, fog_disabled;

// Two small phosphor tubes behind the physical bezels. The horizon stays
// level in a bank. The amber repeaters follow the common landing gear stroke.
uniform vec3 pilot = vec3(0.0); // captured km/h, light level, hazard phase
uniform bool secondary = false;
uniform float gear = 0.0;
uniform vec4 cant = vec4(0.0);
uniform float pitch = 0.0;
uniform vec4 flight = vec4(0.0); // roll, pitch (rad), km/h, altitude (m)

float stroke(float x, float width) {
	float aa = max(0.002, fwidth(x) * 0.65);
	return 1.0 - smoothstep(width - aa, width + aa, abs(x));
}

float number(vec2 p, float value, float digits) {
	// A seven segment tube, with the least significant place at the right.
	vec2 cell = vec2(fract(p.x) - 0.5, p.y);
	int digit = int(mod(floor(value / pow(10.0, clamp(floor(-p.x), 0.0, 3.0))), 10.0));
	const int masks[10] = int[10](63,6,91,79,102,109,125,7,127,111);
	int bit = abs(cell.y) > 0.45 ? (cell.y > 0.0 ? 1 : 8) : 64;
	int side = cell.x > 0.0 ? (cell.y > 0.0 ? 2 : 4) : (cell.y > 0.0 ? 32 : 16);
	float horizontal = stroke(min(abs(cell.y), abs(abs(cell.y) - 0.79)), 0.085);
	float vertical = stroke(abs(cell.x) - 0.31, 0.085);
	float a = (masks[digit] & bit) != 0 && abs(cell.x) < 0.31 ? horizontal : 0.0;
	float b = (masks[digit] & side) != 0 && abs(cell.y) < 0.78 ? vertical : 0.0;
	return p.x < 0.0 && p.x > -digits && abs(p.y) < 0.92 ? max(a,b) : 0.0;
}

void fragment() {
	vec2 p = vec2(UV.x - 0.5, 0.5 - UV.y);
	vec2 q = p * vec2(secondary ? 0.90 : 2.37, 1.0);
	vec2 grid = abs(fract(q * 10.0 + 0.5) - 0.5);
	float ink = 0.12 * stroke(min(grid.x, grid.y), 0.018);
	if (secondary) {
		// Four ducts around the hull and a travel scale for the belly pan.
		vec2 d = abs(q);
		float edge = 0.17 - 0.36 * pow(d.y * 2.0, 4.0) - 0.036 * cos(12.0 * d.y);
		ink += stroke(d.x - edge, 0.006);
		vec2 wheel = d - vec2(0.215, 0.212);
		ink += stroke(length(wheel) - 0.079, 0.008);
		ink += 0.84 * (1.0 - smoothstep(0.018, 0.039, length(wheel))) * (1.0 - gear);
		if (pilot.x > 0.5) {
			ink += number((q - vec2(0.102, 0.0)) * 14.6, pilot.x, 3.0);
			ink += stroke(q.y + 0.092, 0.009) * step(d.x, 0.096);
		}
		ink += step(1.0, pilot.y) * stroke(q.y - 0.39, 0.015) * step(abs(q.x + 0.20), 0.052);
		ink += step(6.0, pilot.y) * stroke(q.y - 0.39, 0.015) * step(abs(q.x + 0.07), 0.052);
		ink += pilot.z * stroke(q.y - 0.39, 0.015) * step(abs(q.x - 0.20), 0.062);
		// Nose up on the repeater. The four moving pips indicate exhaust direction.
		float roll = q.x < 0.0 ? (q.y > 0.0 ? cant.x : cant.y) : (q.y > 0.0 ? cant.z : cant.w);
		vec2 nozzle = sign(q) * wheel - vec2(sin(roll), sin(pitch) * cos(roll)) * 0.087;
		ink += (1.0 - smoothstep(0.011, 0.026, length(nozzle))) * gear;
		ink += step(d.x, 0.3) * stroke(q.y + 0.406, 0.012) * step(q.x, gear * 0.60 - 0.30);
		ink += step(d.x, 0.37) * stroke(abs(q.y) - 0.45, 0.005);
	} else {
		vec2 line = vec2(sin(flight.x), cos(flight.x));
		float horizon = dot(line, q) + flight.y;
		float bars = abs(fract(horizon * 6.0 + 0.5) - 0.5);
		ink += stroke(horizon, 0.011) * step(abs(q.x), 0.63);
		ink += stroke(bars, 0.047) * step(abs(q.x), 0.22) * step(0.075, abs(q.x));
		ink += stroke(abs(q.y) - 0.423, 0.007);
		ink += stroke(q.y - 0.346, 0.023) * stroke(fract(q.x * 12.0 + 0.5) - 0.5, 0.075);
		ink += stroke(abs(q.x) - 0.658, 0.008) * step(abs(q.y), 0.42);
		ink += number((q - vec2(-0.721, 0.0)) * 7.55, flight.z, 3.0);
		ink += number((q - vec2(1.125, 0.0)) * 9.9, flight.w, 4.0);
		ink += stroke(q.y + 0.025 - 0.64 * max(0.0, 0.11 - abs(q.x)), 0.014) * step(abs(q.x), 0.34);
	}
	vec3 phosphor = secondary ? vec3(1.0, 0.53, 0.18) : vec3(0.34, 0.78, 1.0);
	vec3 fill = phosphor * (0.083 + min(1.0, ink)) * (1.0 - 0.63 * dot(p,p));
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(fill) : fill;
}
