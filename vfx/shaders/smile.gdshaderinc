// The lenders have no face, only this (world/trade/loan/): a smile, in the pink of everybody who lends.

/// `at` has its middle in the smile and is as tall as it is wide, `wide` is half of it. x: teeth, y: lips and the light round them.
vec2 smile(vec2 at, float wide, float open) {
	float x = at.x / wide;
	float ends = 1.0 - x * x;
	/// The corners go up, and the lower lip hangs farther down than the upper one.
	float bend = 0.34 * wide * (1.0 - ends);
	float upper = -bend + 0.05 * wide * ends;
	float lower = -bend + (0.05 + 0.62 * open) * wide * ends;
	float inside = step(0.0, ends) * smoothstep(0.0, 0.012, at.y - upper) * smoothstep(0.0, 0.012, lower - at.y);
	float many = 5.5;
	float gap = abs(fract(x * many + 0.5) - 0.5) * 2.0;
	float halfway = mix(upper, lower, 0.52);
	float tooth = inside * smoothstep(0.02, 0.16, 1.0 - gap) * smoothstep(0.0, 0.010, abs(at.y - halfway));
	float off = max(max(upper - at.y, at.y - lower), 0.0) + max(abs(x) - 1.0, 0.0) * wide;
	float lip = (1.0 - inside) * exp(-off * 26.0 / wide * 0.5);
	return vec2(tooth, lip);
}
