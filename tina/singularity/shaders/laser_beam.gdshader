shader_type canvas_item;
render_mode unshaded;

uniform sampler2D sheet : filter_nearest, repeat_disable;
uniform vec2 sheet_size;
uniform vec2 frame_origin;
uniform vec3 original_rgb[9];
uniform vec3 selected_rgb[9];
uniform int distance_px = 57;
uniform int phase;
uniform int frame_index;
uniform int tail_prefix;
varying vec2 local_pixel;

void vertex() {
	local_pixel = VERTEX;
}

int source_column(int x) {
	int d = distance_px;
	if (phase == 2 && frame_index >= 6) {
		return -1;
	}
	if ((phase == 0 && frame_index < 4) || (d == 0 && phase != 2)) {
		return x < 11 ? x + 19 : -1;
	}
	if (phase == 0 && frame_index == 4) {
		if (x >= max(1, d * 50 / 57)) {
			return -1;
		}
		return x < 8 ? x + 19 : 27 + (x - 8) % 29;
	}
	if (phase == 2 && frame_index >= 3) {
		if (x >= d - 20) {
			return x - d + 76;
		}
		if (frame_index == 3) {
			if (x < min(8, d / 2)) {
				return x + 19;
			}
			int middle = d / 2;
			if (d >= 48 && abs(x - middle) < 15) {
				return 41 + x - middle;
			}
		}
		return -1;
	}
	if (d < 28) {
		int seam = clamp(d / 2, d - 20, 8);
		return x < seam ? x + 19 : x - d + 76;
	}
	if (x < 8) {
		return x + 19;
	}
	if (x >= d - 20) {
		return x - d + 76;
	}
	int body = x - 8;
	int full = (d - 28) / 29 * 29;
	int remainder = (d - 28) % 29;
	if (body < full) {
		return 27 + body % 29;
	}
	int part = body - full;
	return part < tail_prefix ? 27 + part : 56 - remainder + part;
}

void fragment() {
	ivec2 p = ivec2(floor(local_pixel));
	int sx = source_column(p.x);
	vec4 pixel = vec4(0.0);
	if (sx >= 0 && sx < 96) {
		pixel = texture(sheet, (frame_origin + vec2(float(sx), float(p.y + 48)) + 0.5) / sheet_size);
		if (pixel.a > 0.0) {
			vec3 bytes = floor(pixel.rgb * 255.0 + 0.5);
			for (int i = 0; i < 9; i++) {
				if (all(equal(bytes, original_rgb[i]))) {
					pixel.rgb = selected_rgb[i];
					break;
				}
			}
		}
	}
	COLOR = pixel;
}
