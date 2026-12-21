shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_nearest;
uniform vec2 uResolution = vec2(960.0, 540.0);
uniform float uStrength = 0.0;
uniform float uStart = 0.55;
uniform vec2 uFrom = vec2(0.0, 0.0);
uniform vec2 uTo = vec2(0.0, 0.0);

const int TAPS = 28;
const float GOLDEN_ANGLE = 2.39996;
const float CLEAR_WIDTH = 110.0;
const float CLEAR_FADE = 130.0;

float distanceToSegment(vec2 point, vec2 from_p, vec2 to_p) {
	vec2 along = to_p - from_p;
	float t = clamp(dot(point - from_p, along) / max(dot(along, along), 1.0), 0.0, 1.0);
	return length(point - from_p - along * t);
}

void fragment() {
	// [singularity2 픽셀] 버퍼 px 중심에서만 계산하고 표본도 정수 px 오프셋으로 읽는다(nearest)
	vec2 px = floor(SCREEN_UV * uResolution) + 0.5;
	vec2 uv = px / uResolution;
	float edge = smoothstep(uStart, 1.15, length(uv * 2.0 - 1.0));
	float open = smoothstep(CLEAR_WIDTH, CLEAR_WIDTH + CLEAR_FADE, distanceToSegment(px, uFrom, uTo));
	float spread = uStrength * edge * open;

	vec4 sum = texture(screen_texture, uv);
	for (int i = 1; i < TAPS; i++) {
		float turn = float(i) * GOLDEN_ANGLE;
		float reach = sqrt(float(i) / float(TAPS)) * spread;
		sum += texture(screen_texture, clamp(uv + floor(vec2(cos(turn), sin(turn)) * reach + 0.5) / uResolution, 0.0, 1.0));
	}
	COLOR = sum / float(TAPS);
}
