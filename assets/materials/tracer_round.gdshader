shader_type spatial;
render_mode unshaded, cull_back;

uniform vec4 core_color : source_color = vec4(1.0, 1.0, 0.96, 1.0);
uniform vec4 outer_color : source_color = vec4(1.0, 0.62, 0.08, 1.0);
uniform vec4 tail_color : source_color = vec4(1.0, 0.28, 0.03, 1.0);

varying float v_along;

void vertex() {
	// Unit-height CylinderMesh runs +0.5 (front tip) to -0.5 (tapered tail).
	v_along = clamp(0.5 - VERTEX.y, 0.0, 1.0);
}

void fragment() {
	// Center reads white-hot; outer sheath & tapered tail stay saturated yellow-orange against gray terrain.
	float facing = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float core_mask = smoothstep(0.34, 0.72, facing) * (1.0 - smoothstep(0.45, 0.90, v_along));
	vec3 sheath = mix(outer_color.rgb, tail_color.rgb, smoothstep(0.32, 0.96, v_along));
	ALBEDO = mix(sheath, core_color.rgb, core_mask);
}
