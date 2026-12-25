shader_type spatial;
render_mode cull_disabled;

// Glass of a cabin one can walk into (HoverBus). Near it one looks through. Farther off it
// becomes what the outline has there, before the outline takes over (AirTraffic.BUS_RANGE).

#include "res://vfx/shaders/coach_window.gdshaderinc"

/// Metres.
uniform float clear_up_to = 45.0;
uniform float closed_from = 160.0;

void fragment() {
	float away = smoothstep(clear_up_to, closed_from, length(VERTEX));
	ALBEDO = mix(vec3(0.05, 0.1, 0.12), WINDOW_GLASS, away);
	ALPHA = mix(0.16, 0.92, away);
	EMISSION = get_window_light() * away;
	SPECULAR = 0.7;
	ROUGHNESS = mix(0.14, 0.3, away);
}
