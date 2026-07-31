shader_type spatial;
// Protruding neon sign slabs on the 3D buildings (env_3d.gd). Same manual
// distance fog as env_building.gdshader, but alpha-scissored for the logo
// cutout and only half-fogged — real neon stays vivid through haze, which is
// exactly what sells the signs as light sources instead of stickers.
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic;
uniform vec4 fog_color : source_color = vec4(0.30, 0.22, 0.42, 1.0);
uniform float fog_start = 1500.0;
uniform float fog_end = 3600.0;

varying float dist;

void vertex() {
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
}

void fragment() {
	vec4 t = texture(tex, UV);
	float f = clamp((dist - fog_start) / (fog_end - fog_start), 0.0, 1.0);
	ALBEDO = mix(t.rgb * 1.25, fog_color.rgb, f * 0.45);
	ALPHA = t.a;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
