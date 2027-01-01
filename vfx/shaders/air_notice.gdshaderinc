// What the city shows of somebody it pays for (core/world/on_air/on_air.gd): on the left what a witness's Votive
// has taken (VotiveCamera), on the right the price. Every board, Votive and screen draws it out of the same globals,
// so they all change at once and nothing is handed round. The words and digits: tools/sign_kit/make_signs.py, air().

global uniform sampler2D air_sheet : filter_linear_mipmap, repeat_disable;
global uniform sampler2D air_photo : filter_linear, repeat_disable;
/// 1 while somebody is looked for here.
global uniform float air_is_on;
global uniform float air_price;
/// What was done (Incident.Kind), and what he is known by (AirNotice.Known).
global uniform float air_deed;
global uniform float air_known;

/// Where the picture is, and where the price stands: upper left corner and size.
const vec4 AIR_PHOTO = vec4(0.022, 0.036, 0.660, 0.928);
const vec4 AIR_PRICE = vec4(0.700, 0.285, 0.265, 0.285);
const vec4 AIR_DEED = vec4(0.696, 0.055, 0.276, 0.205);
const vec4 AIR_KNOWN = vec4(0.696, 0.745, 0.276, 0.205);

vec2 air_words(vec2 at, vec2 across, vec2 down) {
	return textureGrad(air_sheet, clamp(at, 0.004, 0.996) * vec2(0.5), across * 0.5, down * 0.5).rg;
}

vec2 air_digit(float digit, vec2 inside, vec2 across, vec2 down) {
	vec2 cell = vec2(mod(digit, 5.0), floor(digit / 5.0));
	vec2 by = vec2(0.1, 0.25);
	return textureGrad(air_sheet, vec2(0.5, 0.0) + (cell + clamp(inside, 0.01, 0.99)) * by, across * by, down * by).rg;
}

/// One of the words in the lower half: `row` 0 what was done, 1 what he is known by.
vec2 air_word(float which, float row, vec2 inside, vec2 across, vec2 down) {
	vec2 by = vec2(0.25);
	return textureGrad(air_sheet, (vec2(clamp(which, 0.0, 3.0), 2.0 + row) + clamp(inside, 0.01, 0.99)) * by, across * by, down * by).rg;
}

/// Taken from afar it is a handful of dots, and one sees them.
float air_picture(vec2 at) {
	vec2 dots = vec2(textureSize(air_photo, 0));
	vec2 dot_at = at * dots;
	float blocky = smoothstep(190.0, 120.0, dots.x);
	return texture(air_photo, mix(at, (floor(dot_at) + 0.5) / dots, blocky)).r;
}

/// x what burns white, y what glows in the colour of the board. `uv` from the upper left corner.
vec2 air_notice(vec2 uv, vec2 across, vec2 down) {
	vec2 seen = air_words(uv, across, down);
	vec2 at = (uv - AIR_PHOTO.xy) / AIR_PHOTO.zw;
	if (at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0) {
		float light = air_picture(at);
		return vec2(smoothstep(0.55, 1.1, light) * 0.75, pow(light, 0.9) * 1.8);
	}
	at = (uv - AIR_PRICE.xy) / AIR_PRICE.zw;
	if (at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0) {
		float price = floor(air_price + 0.5);
		float digits = price > 99.5 ? 3.0 : price > 9.5 ? 2.0 : 1.0;
		float place = at.x * 3.0 - (3.0 - digits) * 0.5;
		float turn = floor(place);
		if (turn >= 0.0 && turn < digits) {
			float digit = mod(floor(price / pow(10.0, digits - 1.0 - turn) + 0.001), 10.0);
			vec2 by = vec2(3.0, 1.0) / AIR_PRICE.zw;
			seen = max(seen, air_digit(digit, vec2(fract(place), at.y), across * by, down * by));
		}
	}
	at = (uv - AIR_DEED.xy) / AIR_DEED.zw;
	if (at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0) {
		seen = max(seen, air_word(air_deed, 0.0, at, across / AIR_DEED.zw, down / AIR_DEED.zw));
	}
	at = (uv - AIR_KNOWN.xy) / AIR_KNOWN.zw;
	if (at.x > 0.0 && at.x < 1.0 && at.y > 0.0 && at.y < 1.0) {
		seen = max(seen, air_word(air_known, 1.0, at, across / AIR_KNOWN.zw, down / AIR_KNOWN.zw));
	}
	return seen;
}
