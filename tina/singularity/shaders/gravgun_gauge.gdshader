shader_type canvas_item;
render_mode unshaded, blend_mix;

// 커서 원형 에너지 게이지 (GDD §9-4, GravgunGaugeSpec). 값은 GravityGun.gauge_state()만 읽는다.
// 사각형 한 변 = gauge_size 논리 px, 커서 픽셀 중심 = 가운데 픽셀. 논리 픽셀마다 한 색(Nearest, 믹셀 없음).
uniform float u_ratio = 1.0;
uniform vec4 u_color : source_color = vec4(0.133, 0.827, 0.933, 1.0);
uniform vec4 u_track : source_color = vec4(0.58, 0.64, 0.72, 0.35);
uniform vec4 u_outline : source_color = vec4(0.03, 0.04, 0.09, 0.85);
uniform vec4 u_overheat_color : source_color = vec4(0.984, 0.443, 0.522, 1.0);
uniform vec4 u_flash_color : source_color = vec4(0.973, 0.98, 0.988, 1.0);
uniform bool u_warn = false;
uniform bool u_warn_on = false;
uniform bool u_overheat = false;
uniform float u_flash = 0.0;
uniform bool u_flash_hold = false;
uniform float u_inner_radius = 10.0;
uniform float u_thickness = 2.0;
uniform float gauge_size = 31.0;

bool in_ring(vec2 o) {
	float d = length(o);
	return d >= u_inner_radius && d < u_inner_radius + u_thickness;
}

bool is_outline(vec2 o) {
	if (in_ring(o)) return false;
	return in_ring(o + vec2(1.0, 0.0)) || in_ring(o - vec2(1.0, 0.0)) || in_ring(o + vec2(0.0, 1.0)) || in_ring(o - vec2(0.0, 1.0));
}

void fragment() {
	vec2 cell = floor(UV * gauge_size);
	vec2 o = cell - vec2(floor(gauge_size * 0.5));
	vec4 c = vec4(0.0);
	if (in_ring(o)) {
		float angle = mod(atan(o.x, -o.y), 6.28318530718);
		bool lit = u_ratio >= 1.0 || angle < clamp(u_ratio, 0.0, 1.0) * 6.28318530718;
		if (u_flash_hold) {
			c = u_flash_color;
		} else if (lit) {
			c = (u_warn && !u_warn_on) ? u_track : u_color;
		} else if (u_overheat && mod(floor(cell.x * 0.5) + floor(cell.y * 0.5), 2.0) > 0.5) {
			c = vec4(u_overheat_color.rgb, 0.35);
		} else {
			c = u_track;
		}
	} else if (is_outline(o)) {
		c = u_outline;
	} else if (!u_flash_hold && u_flash > 0.0 && length(o) > u_inner_radius) { // 회복 고리: 바깥 외곽선 1 px 밖
		bool next_to_outline = is_outline(o + vec2(1.0, 0.0)) || is_outline(o - vec2(1.0, 0.0)) || is_outline(o + vec2(0.0, 1.0)) || is_outline(o - vec2(0.0, 1.0));
		if (next_to_outline) c = vec4(u_flash_color.rgb, u_flash);
	}
	COLOR = c;
}
