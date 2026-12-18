shader_type canvas_item;
render_mode unshaded;

uniform sampler2D grid_texture : source_color, filter_nearest, repeat_enable;
uniform vec2 scroll_offset = vec2(0.0);
uniform vec2 viewport_size = vec2(1.0);
uniform float tile_size : hint_range(96.0, 576.0, 16.0) = 288.0;
uniform float grid_opacity : hint_range(0.0, 1.0, 0.01) = 0.24;

void fragment() {
	vec2 pixel = floor(UV * viewport_size + scroll_offset) + 0.5;
	// 테두리 장식을 제외한 네 칸을 반복해 타일 연결부의 여백을 없앱니다.
	vec2 source_pixel = vec2(9.0) + fract(pixel / tile_size) * 120.0;
	COLOR = texture(grid_texture, source_pixel / vec2(139.0));
	COLOR.a *= grid_opacity;
}
