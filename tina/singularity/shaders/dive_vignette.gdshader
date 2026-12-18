shader_type canvas_item;
render_mode unshaded, blend_mix;

// 다이빙 비네팅. 논리 픽셀 격자(view_size)에서 4단 계단으로 어두워진다(Nearest, 믹셀 없음).
uniform vec2 view_size = vec2(480.0, 270.0);
uniform float strength = 0.0; // 0~1
uniform vec4 tint : source_color = vec4(0.02, 0.01, 0.06, 1.0);

void fragment() {
	vec2 cell = floor(UV * view_size) + 0.5;
	vec2 d = (cell / view_size - 0.5) * vec2(view_size.x / view_size.y, 1.0);
	float edge = length(d) * 1.6 - (1.0 - strength) * 0.9;
	float level = clamp(floor(edge * 4.0) / 4.0, 0.0, 0.75);
	COLOR = vec4(tint.rgb, level * strength);
}
