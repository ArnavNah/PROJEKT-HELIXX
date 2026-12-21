shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.48, 0.1, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float ring_width = 0.16;
uniform bool billboard = false;

void vertex() {
	if (billboard) {
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
		mv[0] = vec4(sx, 0.0, 0.0, 0.0);
		mv[1] = vec4(0.0, sy, 0.0, 0.0);
		mv[2] = vec4(0.0, 0.0, 1.0, 0.0);
		MODELVIEW_MATRIX = mv;
	}
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	float expand = mix(0.18, 0.96, 1.0 - pow(1.0 - progress, 2.2));
	float thickness = ring_width * mix(1.0, 0.22, progress);
	float dist = abs(r - expand);

	// Crisp hard-edged shockwave ring with subtle tactical blast breaks as it dissipates.
	float break_mask = step(progress * 0.52, abs(sin(ang * 6.0 + 0.4)));
	float ring = (1.0 - smoothstep(thickness - 0.02, thickness + 0.015, dist)) * mix(1.0, break_mask, smoothstep(0.45, 0.95, progress));
	float alpha = ring * (1.0 - smoothstep(0.55, 1.0, progress));

	if (alpha < 0.05) {
		discard;
	}
	vec3 col = mix(core_color.rgb, rim_color.rgb, smoothstep(0.08, 0.65, progress));
	ALBEDO = col;
	ALPHA = alpha;
}
