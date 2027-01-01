shader_type spatial;

// The lenses of a Comb (world/watchers/watcher.gd). It cannot turn. Those of them light up that look at him, as the dark
// spot in the eye of a dragonfly goes with whoever walks past it.

instance uniform vec3 tint : source_color = vec3(0.45, 0.88, 1.0);
instance uniform float power = 1.0;
/// From the comb to him, in the world.
instance uniform vec3 towards = vec3(0.0, 0.0, 1.0);

void fragment() {
	vec3 out_of_it = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float on_him = smoothstep(0.80, 0.97, dot(normalize(out_of_it), normalize(towards)));
	ALBEDO = mix(vec3(0.02, 0.035, 0.045), tint * 0.5, on_him);
	ROUGHNESS = 0.08;
	METALLIC = 0.2;
	EMISSION = tint * power * (0.05 + 4.2 * on_him);
}
