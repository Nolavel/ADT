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
// After a bad night (Night): the heart closes the edges twice and lets go.
uniform float throb : hint_range(0.0, 1.0) = 0.0;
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
	vec2 centered = (UV - 0.5) * 2.0;
	float dist = length(centered);
	float n = noise(UV * vec2(10.0, 6.5)) * 0.65 + noise(UV * vec2(23.0, 15.0)) * 0.35;
	float ragged = (n - 0.5) * 0.16;

	float beat = 0.72 + 0.28 * sin(pulse_phase * 6.2831853);
	float strength = clamp(hit_flash * 0.90 + low_hp * 0.75 * beat, 0.0, 1.0);
	float inner = mix(1.08, 0.54, strength);
	float outer = 1.24;
	float mask = smoothstep(inner, outer, dist + ragged);
	mask = pow(mask, 1.15);

	float brick_mix = clamp(hit_flash * 0.85 + low_hp * 0.60 * beat, 0.0, 0.90);
	vec3 col = mix(soot_color.rgb, brick_color.rgb, brick_mix);
	float alpha = mask * clamp(hit_flash * 0.78 + low_hp * 0.62 * beat, 0.0, 0.82);
	if (throb > 0.0) {
		float at = pulse_phase * 6.2831853;
		float two = pow(max(sin(at), 0.0), 4.0) + 0.65 * pow(max(sin(at - 1.25), 0.0), 4.0);
		float tight = mix(0.95, 0.42, throb * (0.45 + 0.55 * two));
		float ring = smoothstep(tight, tight + 0.62, dist + ragged) * throb;
		col = mix(col, mix(soot_color.rgb, brick_color.rgb, 0.22 * two), ring);
		alpha = max(alpha, ring * 0.94);
	}
	COLOR = vec4(col, alpha);
}
