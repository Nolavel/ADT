shader_type spatial;

// The ring of light round the pupil of a Watcher (world/watchers/watcher.gd): how it stands with whoever it looks at.

instance uniform vec3 tint : source_color = vec3(0.45, 0.88, 1.0);
instance uniform float power = 1.0;

void fragment() {
	ALBEDO = tint * 0.35;
	ROUGHNESS = 0.4;
	EMISSION = tint * power * 3.4;
}
