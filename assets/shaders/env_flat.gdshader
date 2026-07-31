shader_type spatial;
render_mode unshaded, cull_disabled;

// Flat vertex-color geometry (streetlight poles, catenary cables): dark
// silhouettes that grey out into the haze on the same fog ramp as the
// buildings, instead of staying ink-black at depth.
uniform vec4 fog_color : source_color = vec4(0.30, 0.22, 0.42, 1.0);
uniform float fog_start = 2600.0;
uniform float fog_end = 9500.0;

void fragment() {
	float f = clamp((length(VERTEX) - fog_start) / (fog_end - fog_start), 0.0, 1.0);
	ALBEDO = mix(COLOR.rgb, fog_color.rgb, f);
}
