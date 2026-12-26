shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;

// A wide lamp high over a street that only its mirrors show (world/streets/street_view.gd): the baked light has
// come from it, and wet stone takes its sheen. The mirrors ask for the layers of the street alone, an eye asks
// for the first one as well.

global uniform float city_lights;

uniform vec3 light = vec3(1.0);

void vertex() {
	if ((CAMERA_VISIBLE_LAYERS & 1u) != 0u) {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	ALBEDO = light * 1.74 * smoothstep(0.0, 0.25, city_lights);
}
