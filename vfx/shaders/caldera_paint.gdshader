shader_type spatial;

// Positions are metres in FeederLane, including the incline. Continuous across
// joined meshes and locked to the architecture when the camera moves.
uniform vec3 tint : source_color;
uniform bool pavement = false;
uniform bool enamel = false;
varying vec3 local_pos;
varying vec3 local_normal;

float patch_id(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(patch_id(i), patch_id(i + vec2(1,0)), f.x),
			mix(patch_id(i + vec2(0,1)), patch_id(i + 1.0), f.x), f.y);
}

void vertex() {
	local_pos = VERTEX;
	local_normal = NORMAL;
}

void fragment() {
	vec2 p = local_pos.xz;
	bool top = abs(local_normal.y) > 0.7;
	if (!top) {
		p = vec2(abs(local_normal.x) > 0.7 ? local_pos.z : local_pos.x, local_pos.y);
	}
	// Large, chipped strokes. Drop the thin marks before they shimmer.
	float detail = 1.0 - smoothstep(0.012, 0.085, length(fwidth(p)));
	float broad = wash(p * vec2(1.2, 0.83));
	float drag = wash(p * vec2(9.0, 4.5) + broad * 1.8);
	float brush = mix(broad, drag, 0.4 * detail);
	vec3 color = tint * (0.84 + 0.24 * smoothstep(0.25, 0.64, brush));
	float rough = 0.66 + 0.16 * brush;
	float metal = 0.14;
	if (pavement && top) {
		// Three runs of cast panels. Repairs are lighter and slightly warmer.
		vec2 grid = vec2((p.x + 6.0) / 2.65, (p.y - 1.0) / 2.0);
		grid.y += mod(floor(grid.x), 2.0) * 0.5;
		vec2 panel = abs(fract(grid) - 0.5);
		float join = max(panel.x, panel.y);
		float batch = patch_id(floor(grid));
		float repair = smoothstep(0.76, 0.91, batch);
		color *= 0.76 + batch * 0.38;
		color = mix(color, vec3(0.16, 0.16, 0.15), repair * 0.44);
		color *= 1.0 - detail * 0.57 * smoothstep(0.489, 0.5, join);
		// Tar around patches, worn paths, soot under the overpass.
		float tar = smoothstep(0.43, 0.49, join + (drag - 0.5) * 0.055);
		color *= 1.0 - repair * tar * 0.55;
		color *= 1.0 - 0.43 * (1.0 - smoothstep(1.4, 4.6, abs(p.y - 25.0)));
		color *= 1.0 - 0.64 * smoothstep(4.3, 6.0, abs(p.x));
		float drain = abs(abs(p.x) - 5.35);
		// Where everybody walks, from the way in to the station, past the pump.
		float trodden = 1.0 - smoothstep(0.5, 2.1, abs(p.x - 1.7
				- 1.5 * (wash(vec2(p.y * 0.13, 7.0)) - 0.5)) + 0.7 * (drag - 0.5));
		color *= 1.0 + trodden * 0.13;
		float rain = 0.62 * wash(p * vec2(2.1, 0.58)) + 0.38 * brush;
		float wet = smoothstep(0.56, 0.61, rain + 0.21 * exp(-drain) - 0.11);
		color *= 1.0 - 0.33 * wet;
		rough = mix(0.81 - trodden * 0.16, 0.27, wet);
		metal = 0.04;
	} else if (enamel) {
		float chip = smoothstep(0.64, 0.74, drag * 0.52 + broad * 0.48);
		color = mix(color, vec3(0.067, 0.082, 0.094), chip * detail);
		rough = 0.48 + 0.25 * chip;
	} else if (!top) {
		float streak = smoothstep(0.65, 0.78, wash(p * vec2(6.0, 0.45)));
		color *= 1.0 - 0.17 * streak;
	}
	ALBEDO = color;
	ROUGHNESS = rough;
	METALLIC = metal;
}
