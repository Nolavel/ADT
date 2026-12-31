shader_type canvas_item;

// =============================================================================
// damage_vignette.gdshader — Blackrock torn India-ink + brick edge vignette.
//
// Zero-cost when hidden (DamageVignette disables visibility when healthy).
// Combines a subtle organic brushed-ink rim with a restrained brick-red pulse
// on hit impact or below 32% HP — no neon red jelly or blurred screen smear.
// =============================================================================

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float low_hp : hint_range(0.0, 1.0) = 0.0;
uniform float pulse_phase : hint_range(0.0, 1.0) = 0.0;
uniform vec4 soot_color : source_color = vec4(0.03, 0.015, 0.012, 1.0);
uniform vec4 brick_color : source_color = vec4(0.58, 0.11, 0.075, 1.0);

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void fragment() {
	vec2 centered = (UV - 0.5) * vec2(1.75, 1.0);
	float dist = length(centered);
	float n = noise(UV * vec2(9.0, 6.0)) * 0.65 + noise(UV * vec2(21.0, 15.0)) * 0.35;
	float ragged = (n - 0.5) * 0.14;

	float beat = 0.72 + 0.28 * sin(pulse_phase * 6.2831853);
	float strength = clamp(hit_flash * 0.85 + low_hp * 0.68 * beat, 0.0, 1.0);
	float inner = mix(0.86, 0.48, strength);
	float outer = 1.08;
	float mask = smoothstep(inner, outer, dist + ragged);
	mask = pow(mask, 1.25);

	float brick_mix = clamp(hit_flash * 0.82 + low_hp * 0.52 * beat, 0.0, 0.88);
	vec3 col = mix(soot_color.rgb, brick_color.rgb, brick_mix);
	float alpha = mask * clamp(hit_flash * 0.66 + low_hp * 0.54 * beat, 0.0, 0.72);
	COLOR = vec4(col, alpha);
}
