// =============================================================================
// figure.gdshader — a passer-by without a body (FigureRow), many to a MultiMesh.
//
// The CPU says once where somebody stands, which way they face and how fast they
// go; from then on they walk by themselves until it says something else.
//
//   COLOR (instance)   rgb  what they wear: upper, lower, accent, three bytes each
//   INSTANCE_CUSTOM    x    movement + part of the cycle they are in
//                      y    metres a second, forward
//                      z    metres a second, up
//                      w    since when, on the clock `now`
//
// CUSTOM0 holds the bones a vertex hangs on and CUSTOM1 how much on each: there is no
// skeleton here, the shader reads the bones out of CrowdMoves.poses.
// =============================================================================
shader_type spatial;

#include "person_cloth.gdshaderinc"

const int MOVES = 96;

uniform sampler2D poses : filter_linear, repeat_disable;
/** First row, frames, seconds a cycle, metres a cycle; by CrowdMoves.places. */
uniform vec4 moves[MOVES];
/** Seconds, the same clock the CPU stamps people with. */
uniform float now = 0.0;

varying flat vec3 upper;
varying flat vec3 lower;
varying flat vec3 accent;

vec3 unpack(float colour) {
	uint bytes = uint(colour + 0.5);
	vec3 srgb = vec3(float(bytes & 255u), float((bytes >> 8u) & 255u), float((bytes >> 16u) & 255u)) / 255.0;
	return pow(srgb, vec3(2.2));
}

void vertex() {
	vec4 move = moves[int(INSTANCE_CUSTOM.x)];
	float since = now - INSTANCE_CUSTOM.w;
	float cycles = move.w > 0.0 ? INSTANCE_CUSTOM.y * since / move.w : now / move.z;
	vec2 pixel = 1.0 / vec2(textureSize(poses, 0));
	float row = (move.x + fract(INSTANCE_CUSTOM.x + cycles) * move.y + 0.5) * pixel.y;
	vec3 at = vec3(0.0);
	vec3 faces = vec3(0.0);
	for (int i = 0; i < 3; i++) {
		if (CUSTOM1[i] > 0.0) {
			float first = floor(CUSTOM0[i] * 255.0 + 0.5) * 3.0 + 0.5;
			vec4 x = textureLod(poses, vec2(first * pixel.x, row), 0.0);
			vec4 y = textureLod(poses, vec2((first + 1.0) * pixel.x, row), 0.0);
			vec4 z = textureLod(poses, vec2((first + 2.0) * pixel.x, row), 0.0);
			at += vec3(dot(x, vec4(VERTEX, 1.0)), dot(y, vec4(VERTEX, 1.0)), dot(z, vec4(VERTEX, 1.0))) * CUSTOM1[i];
			faces += vec3(dot(x.xyz, NORMAL), dot(y.xyz, NORMAL), dot(z.xyz, NORMAL)) * CUSTOM1[i];
		}
	}
	VERTEX = at + vec3(0.0, INSTANCE_CUSTOM.zy * since);
	NORMAL = normalize(faces);
	upper = unpack(COLOR.r);
	lower = unpack(COLOR.g);
	accent = unpack(COLOR.b);
}

void fragment() {
	vec3 garment = texture(worn, UV).rgb;
	ALBEDO = dress(texture(painted, UV).rgb, garment, upper, lower, accent);
	ROUGHNESS = 0.84;
	SPECULAR = 0.35;
}
