shader_type spatial;
// Unshaded facade box shader for the 3D environment layer (env_3d.gd).
// Fog is computed here (camera distance) instead of via Environment so it
// behaves identically on desktop and Android GLES — no environment-fog
// support surprises. Vertex COLOR darkens caps/roofs (multiplied in);
// vertex COLOR **alpha** carries a per-building flicker phase (materials are
// shared per facade texture, so per-building data rides on the geometry).
render_mode unshaded, cull_disabled, depth_draw_opaque;

uniform sampler2D tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec4 fog_color : source_color = vec4(0.30, 0.22, 0.42, 1.0);
uniform float fog_start = 1500.0;
uniform float fog_end = 3600.0;
uniform float glow_strength = 0.9;

varying float dist;
varying vec4 vcol;

void vertex() {
	dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	vcol = COLOR;
}

void fragment() {
	vec3 t = texture(tex, UV).rgb;
	vec3 c = t * vcol.rgb;
	// Neon mask: bright AND saturated texels are light sources (signs, lit
	// windows). Baked facade photos read flat because nothing self-illuminates;
	// boosting these texels — and letting them resist fog below — is the cheap
	// mobile-safe stand-in for bloom.
	float mx = max(t.r, max(t.g, t.b));
	float sat = (mx - min(t.r, min(t.g, t.b))) / max(mx, 0.001);
	float mask = smoothstep(0.55, 0.85, mx) * (0.35 + 0.65 * sat);
	// Slow irregular flicker, phase per building via vcol.a (range 0.6..1.0).
	float fl = 0.80 + 0.20 * sin(TIME * 2.3 + vcol.a * 6.2831)
					* sin(TIME * 0.7 + vcol.a * 12.566);
	c += t * mask * glow_strength * fl;
	float f = clamp((dist - fog_start) / (fog_end - fog_start), 0.0, 1.0);
	f *= 1.0 - 0.55 * mask;   // neon punches through the haze
	// Lever 5 (Sign Pass): aerial perspective = saturation dies with distance
	// BEFORE the fog color takes over — fog alone left far walls too vivid.
	// mask-reduced f keeps far signs/windows colored through the grey-out.
	float grey = dot(c, vec3(0.3333));
	// 0.15 base desat at ALL distances: the trim art runs purple-heavy and
	// near walls read monochrome lavender — the inspo's walls are charcoal
	// with color living in the signs. Neon mask texels keep their color.
	float desat = clamp(0.25 + f * 0.55, 0.0, 0.75) * (1.0 - 0.7 * mask);
	c = mix(c, vec3(grey), desat);
	ALBEDO = mix(c, fog_color.rgb, f);
}
