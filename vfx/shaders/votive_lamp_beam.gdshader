shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

// =============================================================================
// votive_lamp_beam.gdshader — Soft feathered volumetric mist cone for the
// restrained right-temple Votive optical light. Smooth axial fade from lens
// to tip + view-dependent Fresnel edge feathering so zero hard cylinder edges
// ever appear.
// =============================================================================

uniform vec4 beam_color : source_color = vec4(0.95, 0.90, 0.78, 1.0);
uniform float intensity : hint_range(0.0, 1.0) = 0.14;

void fragment() {
	// UV.y = 0 at narrow temple lens, 1 at far open tip of CylinderMesh.
	float axial = smoothstep(0.0, 0.08, UV.y) * pow(1.0 - UV.y, 2.2);
	float edge = pow(abs(dot(normalize(NORMAL), normalize(VIEW))), 2.4);
	float alpha = axial * edge * intensity;
	ALBEDO = beam_color.rgb;
	ALPHA = clamp(alpha, 0.0, 0.35);
}
