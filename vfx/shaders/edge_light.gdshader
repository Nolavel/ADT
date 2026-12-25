shader_type spatial;

// The line of light along the edge of a deck (world/ways/deck_builder.gd), by night
// what one sees of the decks from afar. A strip thinner than a pixel breaks up into
// dots, so it never gets that thin: farther off it grows, and dims as much.
//
// The mesh is a box along Z, a unit long, its middle at HEIGHT over the origin.

global uniform float city_lights;

uniform vec3 tint : source_color = vec3(0.549, 0.898, 0.875);
uniform float energy = 3.2;
uniform float height = 0.05;
uniform float half_width = 0.05;
/// Pixels it is wide at the least.
uniform float least = 1.6;

varying float share;

void vertex() {
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float pixel = distance(at, CAMERA_POSITION_WORLD) * 2.0 / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float grown = max(pixel * least * 0.5 - half_width, 0.0);
	VERTEX.xy += sign(vec2(VERTEX.x, VERTEX.y - height)) * grown;
	share = half_width / (half_width + grown);
}

void fragment() {
	ALBEDO = tint * 0.55;
	ROUGHNESS = 0.6;
	EMISSION = tint * energy * smoothstep(0.0, 0.25, city_lights) * mix(0.12, 1.0, share);
}
