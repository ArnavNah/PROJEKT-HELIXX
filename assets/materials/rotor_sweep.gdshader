shader_type spatial;
render_mode unshaded, cull_disabled;

uniform float blade_count = 4.0;
uniform float sweep_fraction : hint_range(0.01, 1.0) = 0.5;
uniform float tip_start : hint_range(0.0, 1.0) = 0.944;

void fragment() {
	// The plane shares the rotor's pivot. Local +X points along the first blade.
	vec2 point = UV * 2.0 - 1.0;
	float radius = length(point);
	float phase = fract(atan(point.y, point.x) * blade_count / TAU);
	float trail = 1.0 - smoothstep(0.0, sweep_fraction, phase);
	float rim = 1.0 - smoothstep(0.98, 1.0, radius);
	float tip = smoothstep(tip_start - 0.015, tip_start, radius);
	ALBEDO = mix(vec3(0.025, 0.04, 0.05), vec3(0.64, 0.46, 0.22), tip);
	ALPHA = rim * (0.06 + 0.28 * trail) * smoothstep(0.06, 0.18, radius);
}
