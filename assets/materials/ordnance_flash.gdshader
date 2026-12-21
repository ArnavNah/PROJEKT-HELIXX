shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform vec4 rim_color : source_color = vec4(1.0, 0.45, 0.08, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float spikes = 4.0;
uniform float spin = 0.0;

void vertex() {
	// Camera-facing billboard preserving scale and per-instance Z spin.
	float sx = length(MODEL_MATRIX[0].xyz);
	float sy = length(MODEL_MATRIX[1].xyz);
	float c = cos(spin);
	float s = sin(spin);
	mat4 mv = VIEW_MATRIX * MODEL_MATRIX;
	mv[0] = vec4(c * sx, s * sx, 0.0, 0.0);
	mv[1] = vec4(-s * sy, c * sy, 0.0, 0.0);
	mv[2] = vec4(0.0, 0.0, 1.0, 0.0);
	MODELVIEW_MATRIX = mv;
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float ang = atan(p.y, p.x);

	// Razor-sharp ordnance starburst + secondary diagonal military flares.
	float primary = pow(abs(cos(ang * spikes * 0.5)), 7.0);
	float secondary = pow(abs(cos((ang + 0.785398) * spikes * 0.5)), 12.0) * 0.55;
	float star_radius = mix(0.32, 1.0, max(primary, secondary));

	// Snap full bright core early, then hollow & sharpen into fiery spikes.
	float outer_edge = star_radius * (1.0 - progress * 0.42);
	float core_edge = mix(0.46, 0.08, progress) * (0.65 + 0.35 * primary);

	float outer_mask = 1.0 - smoothstep(outer_edge - 0.03, outer_edge + 0.01, r);
	float core_mask = 1.0 - smoothstep(core_edge - 0.03, core_edge + 0.01, r);
	float alpha = outer_mask * (1.0 - smoothstep(0.62, 1.0, progress));

	if (alpha < 0.05) {
		discard;
	}
	vec3 col = mix(rim_color.rgb, core_color.rgb, core_mask);
	// Early frame white-hot overflash for snappy impact readability.
	col = mix(col, core_color.rgb, (1.0 - smoothstep(0.0, 0.28, progress)) * 0.65);
	ALBEDO = col;
	ALPHA = alpha;
}
