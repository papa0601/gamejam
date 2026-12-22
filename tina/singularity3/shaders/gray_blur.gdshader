shader_type canvas_item;

// 크레딧 화면 배경: 뒤 화면을 회색으로 흐리게 한다. edge_blur처럼 버퍼 px 중심에서 정수 px 간격으로만 읽는다.
uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 uResolution = vec2(960.0, 540.0);
uniform float uSpread = 11.0;
uniform vec3 uTint = vec3(0.50, 0.50, 0.53);
uniform vec3 uFloor = vec3(0.085, 0.088, 0.105);

const int TAPS = 40;
const float GOLDEN_ANGLE = 2.39996;

void fragment() {
	vec2 px = floor(SCREEN_UV * uResolution) + 0.5;
	vec3 sum = vec3(0.0);
	for (int i = 0; i < TAPS; i++) {
		float turn = float(i) * GOLDEN_ANGLE;
		float reach = sqrt(float(i) / float(TAPS)) * uSpread;
		vec2 at = px + floor(vec2(cos(turn), sin(turn)) * reach + 0.5);
		sum += texture(screen_texture, clamp(at / uResolution, 0.0, 1.0)).rgb;
	}
	float gray = dot(sum / float(TAPS), vec3(0.299, 0.587, 0.114));
	COLOR = vec4(uFloor + gray * uTint, 1.0);
}
