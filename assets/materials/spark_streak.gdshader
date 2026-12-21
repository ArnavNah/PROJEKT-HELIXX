shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never;

uniform sampler2D glow : source_color;

void vertex() {
	// Keep the long axis aligned with velocity while facing the camera.
	vec3 along = MODELVIEW_MATRIX[1].xyz;
	vec2 side = vec2(along.y, -along.x);
	float scale = length(along);
	side = length(side) > 0.0001 ? normalize(side) : vec2(1.0, 0.0);
	MODELVIEW_MATRIX[0] = vec4(side * scale, 0.0, 0.0);
}

void fragment() {
	float light = texture(glow, UV).a;
	ALBEDO = COLOR.rgb * 1.6;
	ALPHA = light * COLOR.a;
}
