shader_type spatial;

// Blender vertex alpha marks enamel (0.94), lamps (<0.85) and trim (1).
instance uniform vec3 livery : source_color = vec3(0.35, 0.38, 0.42);
instance uniform bool checks = false;
instance uniform bool cruise = false;
varying vec3 local;

void vertex() {
	local = VERTEX;
	if (cruise) { local.y -= 1.33; }
}

void fragment() {
	float footprint = length(fwidth(local.yz));
	bool enamel = COLOR.a > 0.89 && COLOR.a < 0.97;
	vec3 base = enamel ? livery : COLOR.rgb;
	if (enamel && checks && local.z > -1.122 && local.z < 1.35 && local.y > -0.897 && local.y < -0.777) {
		float tile = mod(floor(local.z / 0.06) + floor((local.y + 0.897) / 0.06), 2.0);
		float fade = smoothstep(0.02, 0.08, footprint);
		base = mix(mix(vec3(0.009), base, tile), base, fade);
	}
	float wash = sin(dot(local, vec3(3.7, 13.0, 5.1))) * 0.025;
	ALBEDO = base * (0.93 + wash);
	ROUGHNESS = enamel ? 0.35 + wash : 0.63;
	METALLIC = enamel ? 0.28 : 0.09;
	EMISSION = COLOR.a < 0.85 ? base * (1.0 - COLOR.a) * 8.0 : vec3(0.0);
}
