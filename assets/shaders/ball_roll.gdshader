shader_type canvas_item;
render_mode blend_mix;

// Scrolls the ball's surface texture vertically to fake a forward roll
// (rolling away from the camera). A circular mask keeps the silhouette a
// clean sphere even as the interior texture wraps.
uniform float roll_offset = 0.0;

void fragment() {
	vec2 uv = UV;
	// circular alpha mask (sphere edge), anti-aliased
	float r = length(uv - vec2(0.5));
	float mask = 1.0 - smoothstep(0.46, 0.5, r);
	// scroll the surface downward as roll_offset grows -> forward roll
	vec2 suv = vec2(uv.x, fract(uv.y - roll_offset));
	vec4 col = texture(TEXTURE, suv);
	COLOR = vec4(col.rgb, col.a * mask);
}
