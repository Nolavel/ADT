shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled;

// The end of a well in the great gallery (world/ways/gallery.gd): by day the sky the light
// comes from, after dusk lamps that stand in for it. Brightest at the top.

global uniform float city_lights;

uniform vec3 day : source_color = vec3(0.80, 0.84, 0.90);
uniform vec3 haze : source_color = vec3(0.62, 0.60, 0.60);
uniform vec3 lamp : source_color = vec3(1.0, 0.62, 0.32);

varying float up;

void vertex() {
	// From the feet of the pillars to the top of the well.
	up = clamp((VERTEX.y - 2.4) / 11.0, 0.0, 1.0);
}

void fragment() {
	float high = up;
	float dusk = smoothstep(0.0, 0.25, city_lights);
	vec3 sky = mix(haze * 0.42, day * 1.25, smoothstep(0.0, 0.85, high));
	vec3 night = lamp * mix(0.015, 0.42, high * high * high);
	ALBEDO = mix(sky, night, dusk);
}
