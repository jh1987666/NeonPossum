shader_type canvas_item;

// Full-screen rain overlay (docs/STUDIO_LOOK_PLAYBOOK.md §2).
// Three depth layers of slanted streaks, fully procedural — no texture.
// intensity 0.0 disables it visually (node can stay in the tree).
uniform float intensity : hint_range(0.0, 1.0) = 0.30;
uniform float speed : hint_range(0.2, 4.0) = 1.6;
uniform float slant : hint_range(-0.4, 0.4) = 0.10;
uniform vec4 tint : source_color = vec4(0.72, 0.86, 1.0, 1.0);

float hash11(float n) {
	return fract(sin(n) * 43758.5453123);
}

void fragment() {
	float acc = 0.0;
	for (int i = 0; i < 3; i++) {
		float fi = float(i);
		float cols = 110.0 - fi * 34.0;             // near layers: fewer, thicker drops
		vec2 uv = UV;
		uv.x += uv.y * slant * (1.0 + fi * 0.35);   // wind slant, stronger up close
		uv.y += TIME * speed * (0.55 + fi * 0.45);  // near layers fall faster
		float col = floor(uv.x * cols);
		float seed = hash11(col + fi * 91.7);
		float freq = 1.6 + seed * 2.2;              // drops per column, per screen height
		float cell = floor(uv.y * freq + seed * 9.0);
		float on = step(0.80, hash11(col * 3.1 + cell * 7.7 + fi * 17.0));
		float ph = fract(uv.y * freq + seed * 9.0);
		float streak = smoothstep(0.00, 0.08, ph) * smoothstep(0.30, 0.10, ph);
		float w = fract(uv.x * cols);
		float line = smoothstep(0.40, 0.50, w) * smoothstep(0.60, 0.50, w);
		acc += streak * on * line * (0.45 + fi * 0.28);
	}
	COLOR = vec4(tint.rgb, acc * intensity * 0.6);
}
