shader_type sky;

uniform vec3 sky_top_color : source_color = vec3(0.18, 0.30, 0.48);
uniform vec3 sky_horizon_color : source_color = vec3(0.45, 0.54, 0.62);
uniform vec3 ground_bottom_color : source_color = vec3(0.14, 0.17, 0.21);
uniform float sky_energy = 1.0;

uniform vec3 sun_dir = vec3(0.0, 0.8, 0.6);
uniform vec3 sun_color : source_color = vec3(1.0, 0.94, 0.84);
uniform float sun_visibility = 1.0;

uniform vec3 moon_dir = vec3(0.0, -0.8, -0.6);
uniform vec3 moon_color : source_color = vec3(0.76, 0.84, 0.98);
uniform float moon_visibility = 0.0;

uniform float star_intensity = 0.0;
uniform float haze_amount = 0.45;

float _sky_hash(vec3 p) {
	p = fract(p * 0.3183099 + vec3(0.1, 0.2, 0.3));
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

float _star_layer(vec3 dir, float scale, float threshold) {
	vec3 cell = floor(dir * scale);
	float h = _sky_hash(cell);
	if (h < threshold) {
		return 0.0;
	}
	vec3 f = fract(dir * scale) - 0.5;
	float dist = length(f);
	float spark = smoothstep(0.28, 0.04, dist);
	return spark * smoothstep(threshold, 1.0, h);
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float elev = clamp(d.y, 0.0, 1.0);
	float horizon_curve = pow(elev, mix(0.48, 0.68, clamp(haze_amount, 0.0, 1.0)));

	vec3 col = mix(sky_horizon_color, sky_top_color, horizon_curve);

	// Ground hemisphere matches misty horizon so distant sea fades naturally.
	if (d.y < 0.0) {
		float below = clamp(-d.y * 3.5, 0.0, 1.0);
		col = mix(sky_horizon_color, ground_bottom_color, below);
	}

	// Atmospheric Rayleigh/Mie scattering halo around the sun.
	vec3 s_dir = normalize(sun_dir);
	float sun_dot = max(dot(d, s_dir), 0.0);
	float horizon_band = exp(-abs(d.y) * 5.2);
	float mie = pow(sun_dot, mix(6.0, 3.0, haze_amount)) * 0.45 * (0.45 + 0.55 * horizon_band);
	col += sun_color * mie * sun_visibility;

	// Sun disc + soft corona.
	float sun_corona = pow(sun_dot, 96.0) * 0.9 * sun_visibility;
	float sun_disc = smoothstep(0.9987, 0.99945, sun_dot) * 4.5 * sun_visibility;
	col += sun_color * (sun_corona + sun_disc);

	// Procedural starfield on upper hemisphere at night and high altitudes.
	if (star_intensity > 0.005 && d.y > 0.02) {
		float star_mask = smoothstep(0.02, 0.25, d.y) * star_intensity;
		float stars = _star_layer(d, 150.0, 0.992) * 1.1 + _star_layer(d, 260.0, 0.996) * 0.7;
		col += vec3(0.86, 0.90, 1.0) * stars * star_mask;
	}

	// Moon disc with subtle lunar maria shading + cool atmospheric halo.
	vec3 m_dir = normalize(moon_dir);
	float moon_dot = max(dot(d, m_dir), 0.0);
	float moon_halo = pow(moon_dot, 42.0) * 0.24 * moon_visibility;
	float moon_disc_mask = smoothstep(0.9988, 0.99935, moon_dot);
	if (moon_disc_mask > 0.001 && moon_visibility > 0.005) {
		float maria = 0.72 + 0.28 * sin(d.x * 95.0 + d.z * 60.0) * cos(d.y * 85.0);
		col = mix(col, moon_color * maria * 1.85, moon_disc_mask * moon_visibility);
	}
	col += moon_color * moon_halo;

	COLOR = col * sky_energy;
}
