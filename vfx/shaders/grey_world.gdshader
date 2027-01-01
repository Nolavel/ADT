shader_type canvas_item;

// The colours are pawned (GreyWorld). Only the pink of the pawnshops is left.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float gone : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec3 seen = texture(screen, SCREEN_UV).rgb;
	float grey = dot(seen, vec3(0.2126, 0.7152, 0.0722));
	float most = max(seen.r, max(seen.g, seen.b));
	float least = min(seen.r, min(seen.g, seen.b));
	/// Pink: red leads, blue follows, and green is far behind both.
	float pink = smoothstep(0.35, 0.6, (most - least) / max(most, 0.001)) * step(seen.b, seen.r)
			* smoothstep(0.25, 0.42, (seen.b - seen.g) / max(seen.r - seen.g, 0.001)) * smoothstep(0.12, 0.3, most);
	COLOR = vec4(mix(seen, mix(vec3(grey), seen, pink), gone), 1.0);
}
