// What the city shows of somebody it pays for (core/world/on_air/on_air.gd): one of five pictures on the left,
// the price on the right. Every board, Votive and screen draws it out of the same sheet
// (tools/sign_kit/make_signs.py, notices), so they all change at once and nothing is handed round.

global uniform sampler2D air_sheet : filter_linear_mipmap, repeat_disable;
/// Which of them, -1: nobody is looked for here.
global uniform float air_picture;
global uniform float air_price;

const vec2 AIR_CELLS = vec2(3.0, 2.0);
/// Where the price stands, and how much of it one digit takes.
const vec4 AIR_PRICE = vec4(0.53, 0.37, 0.42, 0.38);

vec2 air_cell(float which, vec2 at, vec2 across, vec2 down) {
	vec2 cell = vec2(mod(which, AIR_CELLS.x), floor(which / AIR_CELLS.x));
	return textureGrad(air_sheet, (cell + clamp(at, 0.004, 0.996)) / AIR_CELLS, across / AIR_CELLS, down / AIR_CELLS).rg;
}

/// x the drawing, y its glow. `uv` from the upper left corner.
vec2 air_notice(vec2 uv, vec2 across, vec2 down) {
	vec2 seen = air_cell(air_picture, uv, across, down);
	vec2 at = (uv - AIR_PRICE.xy) / AIR_PRICE.zw;
	if (at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0) {
		float price = floor(air_price + 0.5);
		float digits = price > 99.5 ? 3.0 : price > 9.5 ? 2.0 : 1.0;
		float turn = floor(at.x * 3.0 - (3.0 - digits) * 0.5);
		if (turn >= 0.0 && turn < digits) {
			float digit = mod(floor(price / pow(10.0, digits - 1.0 - turn) + 0.001), 10.0);
			vec2 inside = vec2(fract(at.x * 3.0 - (3.0 - digits) * 0.5), at.y);
			vec2 by = vec2(3.0, 1.0) / AIR_PRICE.zw / vec2(5.0, 2.0);
			seen = max(seen, air_cell(5.0, (vec2(mod(digit, 5.0), floor(digit / 5.0)) + inside) / vec2(5.0, 2.0), across * by, down * by));
		}
	}
	return seen;
}
