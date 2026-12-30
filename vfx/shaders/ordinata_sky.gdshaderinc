// The same broad reflection across glass and lacquer. All directions are in world
// space, so the band travels across the door seam as the camera or leaf moves.
// Model the cool sky, warm low windows and dark shelf without a per-car cubemap.
global uniform float city_lights;

vec3 reflected_sky(vec3 direction, float grazing) {
	float h = direction.y;
	float sky = smoothstep(0.04, 0.65, h);
	float cloud = 1.0 - smoothstep(0.0, 0.32, abs(h - 0.32));
	float shelf = 1.0 - smoothstep(0.0, 0.075, abs(h + 0.11));
	vec3 soft = vec3(0.082, 0.149, 0.215) * (sky + 0.63 * cloud);
	vec3 horizon = vec3(0.18, 0.146, 0.104) * shelf;
	return (soft * mix(1.0, 0.17, city_lights) + horizon * (0.52 + 0.22 * city_lights))
			* (0.62 + 2.1 * grazing);
}
