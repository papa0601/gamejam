shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;

// [singularity2] papa blackhole.gdshader에서 에르고 경계·위험 점멸·펜로즈 섬광만 떼어 tina 방식으로 그린다.
// 블랙홀 본체·원반은 tina BlackHoleVisual이 그린다. 이 셰이더는 그 위에 더하기(알파 0 premul)로 얹는다.
// tina 규칙(dive_vignette/nebula): 월드 버퍼 논리 px 중심에서만 계산(floor + 0.5), 밝기는 계단으로 끊는다.
// 유니폼 이름은 papa와 같아서 game_scene._update_shaders()가 그대로 구동한다.

uniform float uTime = 0.0;
uniform vec2 uResolution = vec2(960.0, 540.0);
uniform vec2 uCenter = vec2(480.0, 690.0);
uniform float uRadius = 310.0;
uniform float uZoom = 1.0;
uniform float uErgoRadius = 450.0;
uniform float uCharge = 0.0;
uniform float uDanger = 0.0;
uniform float uFlare = 0.0;
uniform float uRotation = 0.0;

const float TWO_PI = 6.2831853;
const float LEVELS = 6.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float ringNoise(vec2 p, float period) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float x0 = mod(i.x, period);
	float x1 = mod(i.x + 1.0, period);
	return mix(
		mix(hash(vec2(x0, i.y)), hash(vec2(x1, i.y)), f.x),
		mix(hash(vec2(x0, i.y + 1.0)), hash(vec2(x1, i.y + 1.0)), f.x),
		f.y
	);
}

float steps(float v) {
	return floor(clamp(v, 0.0, 1.0) * LEVELS + 0.5) / LEVELS;
}

void fragment() {
	vec2 cell = floor(vec2(UV.x, 1.0 - UV.y) * uResolution) + 0.5;
	vec2 p = cell - vec2(uCenter.x, uResolution.y - uCenter.y);
	float dist = max(length(p), 0.0001);
	float z = max(uZoom, 0.0001);
	float gap = dist / z - uRadius;
	float outer = max(gap, 0.0);
	float outside = step(0.0, gap);
	float turn = (atan(p.x, p.y) + uRotation) / TWO_PI;
	// 화면 px 단위 간격(1px 선 판정용)
	float gap_px = gap * z;

	// 에르고 경계: 화면 2px 실선 + 안쪽 계단 안개(4px 셀로 끊은 잔물결)
	float ripple = ringNoise(vec2((floor(turn * 192.0) / 4.0 + uTime * 1.44), gap * 0.05), 48.0);
	float depth_px = (uErgoRadius - uRadius) * z - gap_px + 5.0 * z * (ripple - 0.5);
	float edge = 1.0 - step(1.0, abs(depth_px));
	float haze = step(0.0, depth_px) * steps((0.06 + 0.20 * ripple * ripple) * exp(-depth_px / (60.0 * z)) * 3.0) / 3.0;
	float ergo = (0.75 * edge + haze) * outside * (0.55 + 0.75 * uCharge);

	vec3 light = mix(vec3(0.56, 0.42, 1.0), vec3(1.0, 0.62, 0.85), clamp(uCharge - 0.8, 0.0, 1.0)) * ergo;

	// 위험: 블랙홀 아래쪽 가장자리 붉은 점멸(papa 38Hz 그대로)
	float under = atan(p.x, p.y) * 4.5;
	float blink = step(0.0, sin(uTime * 38.0));
	float rim = 1.0 - step(2.0, abs(gap_px));
	light += vec3(1.0, 0.16, 0.10) * uDanger * blink * exp(-under * under) * (2.5 * rim + 1.1 * outside * steps(exp(-outer / 45.0)));

	// 펜로즈 섬광 번짐
	float spill = atan(p.x, p.y) * 2.2;
	light += mix(vec3(0.66, 0.48, 1.0), vec3(1.0, 0.86, 0.7), steps(exp(-outer / 24.0))) * uFlare * exp(-spill * spill) * outside * steps(1.3 * exp(-outer / 30.0) + 0.5 * exp(-outer / 130.0));

	light = 1.0 - exp(-1.4 * light);
	COLOR = vec4(floor(light * 16.0) / 16.0, 0.0);
}
