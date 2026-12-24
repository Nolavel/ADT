// =============================================================================
// figure.gdshader — a passer-by as a picture (FigureSheet), many to a MultiMesh.
//
// The CPU says once where somebody stands, which way they face and how fast they
// go; from then on they walk by themselves until it says something else.
//
//   COLOR (instance)   rgb  what they wear        a  which face, 0 to 1
//   INSTANCE_CUSTOM    x    clip + part of the cycle they are in
//                      y    metres a second, forward
//                      z    metres a second, up
//                      w    since when, on the clock `now`
//
// UV.x is the column of the vertex in the textures, UV.y what it is part of: suit,
// skin, gear, the light of the Votive.
// =============================================================================
shader_type spatial;

uniform sampler2D positions : filter_linear, repeat_disable;
uniform sampler2D normals : filter_linear, repeat_disable;
/** First row, frames, seconds a cycle, metres a cycle; by FigureSheet.Clip. */
uniform vec4 clips[8];
/** Rows in the textures. */
uniform float rows = 1.0;
/** Seconds, the same clock the CPU stamps people with. */
uniform float now = 0.0;

varying flat float part;

const vec3 SKINS[3] = vec3[](
	vec3(0.386, 0.165, 0.091), vec3(0.665, 0.332, 0.181), vec3(0.227, 0.102, 0.063));
const vec3 GEAR = vec3(0.019, 0.027, 0.038);
const vec3 VOTIVE = vec3(0.051, 0.263, 1.0);

void vertex() {
	vec4 clip = clips[int(INSTANCE_CUSTOM.x)];
	float since = now - INSTANCE_CUSTOM.w;
	float cycles = clip.w > 0.0 ? INSTANCE_CUSTOM.y * since / clip.w : now / clip.z;
	float row = clip.x + fract(INSTANCE_CUSTOM.x + cycles) * clip.y;
	vec2 at = vec2(UV.x, (row + 0.5) / rows);
	VERTEX = textureLod(positions, at, 0.0).xyz + vec3(0.0, INSTANCE_CUSTOM.zy * since);
	NORMAL = normalize(textureLod(normals, at, 0.0).xyz * 2.0 - 1.0);
	part = UV.y;
}

void fragment() {
	if (part < 0.17) {
		ALBEDO = COLOR.rgb;
		ROUGHNESS = 0.84;
	} else if (part < 0.5) {
		ALBEDO = SKINS[int(COLOR.a * 2.99)];
		ROUGHNESS = 1.0;
	} else if (part < 0.84) {
		ALBEDO = GEAR;
		ROUGHNESS = 0.54;
	} else {
		ALBEDO = vec3(0.0);
		SPECULAR = 0.0;
		EMISSION = VOTIVE;
	}
}
