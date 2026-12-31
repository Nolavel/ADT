shader_type spatial;
render_mode unshaded, depth_draw_never;
uniform sampler2D depth_buffer : hint_depth_texture, repeat_disable, filter_nearest;
uniform vec3 sole;
uniform vec2 stations;
uniform float extension = 1.0;
varying vec2 local_position;

void vertex() {
	local_position = VERTEX.xz;
}

void fragment() {
	// Only the actual deck beneath the pan receives this short-range occlusion.
	float depth = textureLod(depth_buffer, SCREEN_UV, 0.0).r;
	vec4 p = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, mix(CLIP_SPACE_FAR, 1.0, depth), 1.0);
	vec3 offset = mat3(INV_VIEW_MATRIX) * (p.xyz / p.w - VERTEX);
	float floor_mask = 1.0 - smoothstep(0.035, 0.075, abs(offset.y + 0.018));
	// At a low camera angle the receiving point can sit well behind the quad.
	vec2 deck = local_position + (transpose(mat3(MODEL_MATRIX)) * offset).xz;
	vec2 foot = vec2(abs(deck.x) - sole.x, deck.y - (deck.y < 0.0 ? stations.x : stations.y));
	vec2 q = abs(foot) - sole.yz + 0.045;
	float sd = length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - 0.045;
	float contact = (1.0 - smoothstep(0.012, 0.132, sd)) * smoothstep(0.7, 1.0, extension);
	float penumbra = 1.0 - smoothstep(0.48, 1.0, length(deck / vec2(1.64, 2.5)));
	float pan = 1.0 - smoothstep(0.0, 0.30, max(abs(deck.x) - 0.42, abs(deck.y) - 1.23));
	// Downward service lamps give the black edge a readable neighbour at night.
	vec2 pool = (foot - vec2(0.31, 0.0)) / vec2(0.64, 0.62);
	float spill = exp2(-3.8 * dot(pool, pool)) * (1.0 - contact) * extension;
	float shade = mix(0.42 * penumbra, 0.82, pan * extension);
	float opacity = mix(shade, 0.95, contact);
	vec3 color = vec3(0.001, 0.002, 0.003) + vec3(0.160, 0.091, 0.042) * spill;
	ALBEDO = OUTPUT_IS_SRGB ? sqrt(color) : color;
	ALPHA = floor_mask * extension * max(opacity, spill * 0.40);
}
