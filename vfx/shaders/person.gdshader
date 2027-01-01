// =============================================================================
// person.gdshader — somebody near enough to have a body (PersonRig).
// =============================================================================
shader_type spatial;

#include "person_cloth.gdshaderinc"

/** Farther from the camera than that all of them is drawn, metres. */
instance uniform float all_from = 1.7;

instance uniform vec3 upper : source_color = vec3(0.4);
instance uniform vec3 lower : source_color = vec3(0.25);
instance uniform vec3 accent : source_color = vec3(0.75);

/** How much blood is on the clothes (WoundsComponent). */
instance uniform float blood = 0.0;

void fragment() {
	if (is_before_the_lens(VERTEX, FRAGCOORD.xy, all_from)) {
		discard;
	}
	vec3 garment = texture(worn, UV).rgb;
	ALBEDO = dress(texture(painted, UV).rgb, garment, upper, lower, accent);
	float cloth = clamp(garment.r + garment.g + garment.b, 0.0, 1.0);
	ROUGHNESS = mix(0.72, 0.86, cloth);
	if (blood > 0.01) {
		float wet = stained(UV, blood) * mix(0.12, 1.0, smoothstep(0.3, 0.7, cloth));
		ALBEDO = mix(ALBEDO, vec3(0.27, 0.010, 0.009), wet);
		ROUGHNESS = mix(ROUGHNESS, 0.30, wet);
	}
	SPECULAR = 0.35;
}
