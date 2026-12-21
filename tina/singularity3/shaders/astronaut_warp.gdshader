shader_type canvas_item;
render_mode unshaded;

const vec2 CANVAS = vec2(64.0, 128.0);
uniform vec4 source_rect;
uniform vec2 endpoints;
uniform vec2 face_origin;
uniform vec2 face_size;
uniform vec3 head;
uniform sampler2D body_buffer : filter_nearest, repeat_disable;
uniform sampler2D visor : filter_nearest, repeat_disable;
uniform float face_scale = 1.0;
uniform float body_width = 16.0;
uniform float body_height = 24.0;
uniform float u_stretch = 1.0;
uniform float u_bend = 0.0;
uniform vec4 outline_color : source_color = vec4(0.133, 0.827, 0.933, 1.0);
uniform float tension = 0.0;
// 펜로즈 상승 잔상(dive_fx/astronaut_visual). 본체는 기본값(섞지 않음, 불투명 그대로).
uniform vec4 ghost_tint : source_color = vec4(1.0);
uniform float ghost_mix = 0.0;
uniform float ghost_alpha = 1.0;

vec4 warped(vec2 p) {
	if (p.x < 0.0 || p.x >= CANVAS.x || p.y < 1.0 || p.y >= CANVAS.y - 1.0) {
		return vec4(0.0);
	}
	float bottom = CANVAS.y - 1.5;
	float y = bottom - p.y;
	if (y < 0.0 || y >= body_height) {
		return vec4(0.0);
	}
	vec2 face = (p - face_origin) / face_scale;
	if (all(greaterThanEqual(face, vec2(0.0))) && all(lessThan(face, face_size))) {
		vec4 protected_pixel = texture(visor, (floor(face) + 0.5) / face_size);
		if (protected_pixel.a > 0.0) {
			return protected_pixel;
		}
	}
	float h = y / max(body_height - 1.0, 1.0);
	float curve = 1.0 + min(0.8, max(0.0, u_stretch - 1.0) * 0.7);
	float from_foot = pow(h, curve);
	float source_row = from_foot * (source_rect.w - 1.0);
	float width = max(6.0, body_width * mix(0.78, 1.0, h));
	if (head.x > 0.0) {
		float below_head = body_height - head.y;
		float source_below_head = source_rect.w - head.x;
		if (y >= below_head) {
			float head_y = (y - below_head) / max(head.y - 1.0, 1.0);
			source_row = source_below_head + head_y * (head.x - 1.0);
			width = max(width, head.z);
		} else {
			float torso_y = y / max(below_head - 1.0, 1.0);
			source_row = pow(torso_y, curve) * (source_below_head - 1.0);
		}
	}
	float pivot = 32.0 + floor(u_bend * h * h + 0.5);
	float sx = floor((p.x - pivot) * source_rect.z / width + 32.0) + 0.5;
	float sy = source_rect.y + source_rect.w - 0.5 - floor(source_row + 0.5);
	if (h == 1.0 || h == 0.0) {
		// Retain contact and crown rows even when narrow inverse sampling skips
		// every opaque pixel in a one-texel-wide feature.
		float anchor = (h == 1.0 ? endpoints.x : endpoints.y) + 0.5;
		float destination = pivot + (anchor - 32.0) * width / source_rect.z;
		if (floor(destination) == floor(p.x)) {
			sx = anchor;
		}
	}
	if (sx < source_rect.x || sx >= source_rect.x + source_rect.z) {
		return vec4(0.0);
	}
	return texture(body_buffer, vec2(sx, sy) / CANVAS);
}

void fragment() {
	vec2 p = floor(UV * CANVAS) + 0.5;
	vec4 fill = warped(p);
	if (fill.a == 0.0) {
		float edge = max(
			max(warped(p + vec2(1.0, 0.0)).a, warped(p - vec2(1.0, 0.0)).a),
			max(warped(p + vec2(0.0, 1.0)).a, warped(p - vec2(0.0, 1.0)).a)
		);
		if (edge > 0.0) {
			float checker = mod(floor(p.x) + floor(p.y), 2.0);
			fill = vec4(outline_color.rgb * (1.0 - checker * tension * 0.32), 1.0);
		}
	}
	fill.rgb = mix(fill.rgb, ghost_tint.rgb, ghost_mix);
	fill.a *= ghost_alpha;
	COLOR = fill;
}
