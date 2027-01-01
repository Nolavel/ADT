shader_type spatial;

// The floor one walks on (world/ways/), all from where on it a point is:
//   UV     metres across and along
//   UV2.x  0 the floor, 1 what is below its edge, 2 a row of windows along a hull (hull_builder.gd)
// Slabs on the ground, steel plates on a deck. Nothing here is a texture, and joints
// fade out before they shimmer.

global uniform float city_lights;

uniform float is_deck = 0.0;
uniform vec3 slab : source_color = vec3(0.47, 0.485, 0.50);
uniform vec3 steel : source_color = vec3(0.415, 0.45, 0.465);
uniform vec3 amber : source_color = vec3(0.83, 0.60, 0.24);

float patch_id(vec2 cell) {
	vec3 p = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = smoothstep(vec2(0.0), vec2(1.0), fract(p));
	return mix(mix(patch_id(i), patch_id(i + vec2(1.0, 0.0)), f.x),
			mix(patch_id(i + vec2(0.0, 1.0)), patch_id(i + 1.0), f.x), f.y);
}

/// Of the Manifold and of the Glare, as in tower_facade.gdshader.
varying flat vec2 up;

void vertex() {
	float altitude = (MODEL_MATRIX * vec4(VERTEX, 1.0)).y;
	up = vec2(step(1000.0, altitude) - step(2500.0, altitude), step(2500.0, altitude));
}

void fragment() {
	vec2 p = UV;
	vec2 pixel = max(fwidth(p), vec2(1e-4));
	float detail = 1.0 - smoothstep(0.02, 0.25, max(pixel.x, pixel.y));
	float broad = wash(p * vec2(0.33, 0.12) + 7.0);
	vec3 color;
	float rough;
	float rooms = 0.0;
	if (UV2.x > 1.5) {
		// Panes three metres wide behind white posts. The light in them is on by night, in most.
		float post = abs(fract(p.y / 3.0) - 0.5) * 3.0;
		rooms = smoothstep(1.28, 1.24 - pixel.y, post);
		color = mix(vec3(0.52, 0.55, 0.585), vec3(0.03, 0.055, 0.075), rooms);
		rough = mix(0.6, 0.12, rooms);
		EMISSION = vec3(1.0, 0.88, 0.70) * rooms * city_lights * 1.5 * step(0.3, patch_id(vec2(floor(p.y / 3.0), 3.0)));
	} else if (UV2.x > 0.5) {
		color = mix(slab, steel, is_deck) * (0.50 + 0.18 * wash(vec2(p.y * 0.6, p.x * 2.0)));
		rough = 0.85;
	} else {
		vec2 size = mix(vec2(1.05), vec2(1.6, 3.2), is_deck);
		vec2 cell = p / size;
		cell.y += 0.5 * mod(floor(cell.x), 2.0);
		vec2 edge = (0.5 - abs(fract(cell) - 0.5)) * size;
		float shade = patch_id(floor(cell));
		color = mix(slab, steel, is_deck) * (0.62 + 0.22 * shade + 0.20 * broad);
		color *= 1.0 - 0.5 * detail * (1.0 - smoothstep(0.012, 0.03, min(edge.x, edge.y)));
		// Rivets along the plates of a deck, and paint worn off them.
		if (is_deck > 0.5) {
			if (detail > 0.0) {
				float rivet = length((fract(p / 0.4) - 0.5) * 0.4) - 0.022;
				color *= 1.0 + 0.35 * detail * (1.0 - smoothstep(0.0, 0.01, rivet))
						* (1.0 - step(0.12, min(edge.x, edge.y)));
			}
			color = mix(color, amber * 0.7, 0.35 * smoothstep(0.80, 0.88, wash(p * vec2(0.21, 0.09) + 91.0)));
		}
		float wet = 0.7 * smoothstep(0.70, 0.80, wash(p * vec2(0.7, 0.35) + 51.0));
		rough = mix(mix(0.84, 0.62, is_deck), 0.2, wet);
	}
	// Below the plates have never been cleaned, above they are washed every night.
	float grey = dot(color, vec3(0.30, 0.59, 0.11));
	vec3 dirty = color * mix(vec3(0.74, 0.62, 0.48), vec3(0.42, 0.33, 0.25), smoothstep(0.45, 0.85, broad) * is_deck);
	vec3 washed = vec3(0.52, 0.55, 0.585) * (0.70 + grey * 0.95);
	color = dirty * (1.0 - up.x - up.y) + color * up.x + mix(color, washed, is_deck * (1.0 - rooms)) * up.y;
	ALBEDO = color;
	ROUGHNESS = rough;
	SPECULAR = 0.4;
}
