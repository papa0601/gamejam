shader_type canvas_item;
render_mode blend_premul_alpha;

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

const float DISK_WIDTH = 26.0;
const float TWO_PI = 6.2831853;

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

void fragment() {
	vec2 px = vec2(UV.x, 1.0 - UV.y) * uResolution;
	vec2 p = px - vec2(uCenter.x, uResolution.y - uCenter.y);
	float dist = max(length(p), 0.0001);
	float turn = (atan(p.x, p.y) + uRotation) / TWO_PI;
	float gap = dist / max(uZoom, 0.0001) - uRadius;
	float outer = max(gap, 0.0);

	float hole = 1.0 - smoothstep(-1.0, 1.0, gap);
	float outside = 1.0 - hole;
	float approaching = 1.0 - 0.45 * p.x / dist;
	float pulse = 1.0 + 0.06 * sin(uTime * 1.7);

	float flow = turn + uTime * 0.02;
	float grain =
		0.6 * ringNoise(vec2(flow * 24.0, gap * 0.16), 24.0) +
		0.4 * ringNoise(vec2((flow + uTime * 0.012) * 60.0, gap * 0.42 + 9.0), 60.0);
	float band = outside * exp(-outer / (DISK_WIDTH * 0.45)) * (1.0 - smoothstep(DISK_WIDTH, DISK_WIDTH * 2.0, outer));
	float disk = band * (0.25 + 1.5 * grain * grain) * approaching;
	vec3 diskColor = mix(vec3(1.0, 0.30, 0.07), vec3(1.0, 0.78, 0.48), exp(-outer / 9.0));

	float strands = ringNoise(vec2((turn - outer * 0.0002) * 170.0, outer * 0.018 + uTime * 1.1), 170.0);
	strands = pow(strands, 4.0) * exp(-outer / 42.0) * outside;

	float ring = exp(-pow((gap - 1.5) / 2.0, 2.0)) * approaching;
	float glow = (0.30 * exp(-outer / 34.0) + 0.16 * exp(-outer / 120.0) + 0.05 * exp(-outer / 330.0)) * outside * (1.0 + 1.1 * uFlare);

	float inner = hole * exp(gap / 16.0) * (0.10 + 0.35 * grain);

	float ripple = ringNoise(vec2((turn + uTime * 0.03) * 48.0, gap * 0.05), 48.0);
	float depth = uErgoRadius - uRadius - gap + 5.0 * (ripple - 0.5);
	float ergo = 0.75 * exp(-abs(depth) / 2.2) + step(0.0, depth) * (0.06 + 0.20 * ripple * ripple) * exp(-depth / 60.0);
	ergo *= outside * (0.55 + 0.75 * uCharge);

	vec3 light = vec3(0.0);
	light += mix(vec3(0.56, 0.42, 1.0), vec3(1.0, 0.62, 0.85), clamp(uCharge - 0.8, 0.0, 1.0)) * ergo;
	light += diskColor * disk * 1.5;
	light += vec3(1.0, 0.50, 0.20) * strands * 0.9;
	light += vec3(1.0, 0.85, 0.65) * ring;
	light += vec3(1.0, 0.36, 0.11) * (glow + inner);

	float under = atan(p.x, p.y) * 4.5;
	float blink = 0.55 + 0.45 * sin(uTime * 38.0);
	light += vec3(1.0, 0.16, 0.10) * uDanger * blink * exp(-under * under) * (3.5 * exp(-abs(gap) / 7.0) + 1.1 * outside * exp(-outer / 45.0));

	float spill = atan(p.x, p.y) * 2.2;
	light += mix(vec3(0.66, 0.48, 1.0), vec3(1.0, 0.86, 0.7), exp(-outer / 24.0)) * uFlare * exp(-spill * spill) * outside * (1.3 * exp(-outer / 30.0) + 0.5 * exp(-outer / 130.0));
	light *= pulse;
	light = 1.0 - exp(-1.4 * light);

	COLOR = vec4(light, clamp(hole + 0.7 * disk + ring, 0.0, 1.0));
}
