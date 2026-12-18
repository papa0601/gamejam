// 구덩이를 채운 블랙홀. 땅과 발판보다 앞에 그려진다.
// 출력은 premultiplied alpha: rgb는 더해지는 빛, a는 뒤를 가리는 정도.
precision highp float;

uniform float uTime;
uniform vec2 uResolution;
uniform vec2 uCenter; // 블랙홀 중심(px, 왼쪽 위 기준)
uniform float uRadius; // 블랙홀 반지름(px, 줌 적용 전). 이 원이 곧 낙사 판정이다.
uniform float uZoom;
uniform float uErgoRadius; // 에르고스피어 바깥 경계(px)
uniform float uCharge; // 잔해를 들고 블랙홀에 가까워질수록 커진다(0이면 안 든 상태)
uniform float uDanger; // 삼켜지기 직전의 위험 신호(0~1)
uniform float uFlare; // 펜로즈로 튄 순간의 번쩍임(0~1)
uniform float uRotation; // 세상이 돌아간 각도(rad)

varying vec2 outTexCoord;

const float DISK_WIDTH = 26.0; // 강착원반 두께(px)
const float TAU = 6.2831853;

float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

// x축으로 period마다 이어지는 노이즈. 원을 한 바퀴 돌아도 이음매가 없다.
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

void main() {
  vec2 px = outTexCoord * uResolution;
  vec2 p = px - vec2(uCenter.x, uResolution.y - uCenter.y);
  float turn = (atan(p.x, p.y) + uRotation) / TAU; // 위쪽이 0, 시계 방향
  float gap = length(p) / uZoom - uRadius; // 표면까지의 거리(px). 안쪽은 음수.
  float outer = max(gap, 0.0);

  float hole = 1.0 - smoothstep(-1.0, 1.0, gap);
  float outside = 1.0 - hole;
  float approaching = 1.0 - 0.45 * p.x / length(p); // 다가오는 쪽이 더 밝다
  float pulse = 1.0 + 0.06 * sin(uTime * 1.7);

  // 얇은 강착원반: 둘레를 따라 흐르는 결
  float flow = turn + uTime * 0.02;
  float grain =
    0.6 * ringNoise(vec2(flow * 24.0, gap * 0.16), 24.0) +
    0.4 * ringNoise(vec2((flow + uTime * 0.012) * 60.0, gap * 0.42 + 9.0), 60.0);
  float band = outside * exp(-outer / (DISK_WIDTH * 0.45)) * (1.0 - smoothstep(DISK_WIDTH, DISK_WIDTH * 2.0, outer));
  float disk = band * (0.25 + 1.5 * grain * grain) * approaching;
  vec3 diskColor = mix(vec3(1.0, 0.30, 0.07), vec3(1.0, 0.78, 0.48), exp(-outer / 9.0));

  // 안으로 빨려 드는 빛 가닥
  float strands = ringNoise(vec2((turn - outer * 0.0002) * 170.0, outer * 0.018 + uTime * 1.1), 170.0);
  strands = pow(strands, 4.0) * exp(-outer / 42.0) * outside;

  // 표면의 빛 고리, 그리고 주변 지형까지 번지는 빛
  float ring = exp(-pow((gap - 1.5) / 2.0, 2.0)) * approaching;
  float glow = (0.30 * exp(-outer / 34.0) + 0.16 * exp(-outer / 120.0) + 0.05 * exp(-outer / 330.0)) * outside * (1.0 + 1.1 * uFlare);

  // 가장자리 안쪽에 희미하게 남은 빛. 평면이 아니라 빠지는 구멍으로 보이게 한다.
  float inner = hole * exp(gap / 16.0) * (0.10 + 0.35 * grain);

  // 에르고스피어: 펜로즈 부스트를 쓸 수 있는 띠
  float ripple = ringNoise(vec2((turn + uTime * 0.03) * 48.0, gap * 0.05), 48.0);
  float depth = uErgoRadius - uRadius - gap + 5.0 * (ripple - 0.5); // 경계에서 안쪽으로(px)
  float ergo = 0.75 * exp(-abs(depth) / 2.2) + step(0.0, depth) * (0.06 + 0.20 * ripple * ripple) * exp(-depth / 60.0);
  ergo *= outside * (0.55 + 0.75 * uCharge);

  vec3 light = vec3(0.0);
  light += mix(vec3(0.56, 0.42, 1.0), vec3(1.0, 0.62, 0.85), clamp(uCharge - 0.8, 0.0, 1.0)) * ergo;
  light += diskColor * disk * 1.5;
  light += vec3(1.0, 0.50, 0.20) * strands * 0.9;
  light += vec3(1.0, 0.85, 0.65) * ring;
  light += vec3(1.0, 0.36, 0.11) * (glow + inner);
  // 위험 신호: 주인공 바로 아래(화면 위쪽 방향)의 표면이 붉게 번쩍인다
  float under = atan(p.x, p.y) * 4.5;
  float blink = 0.55 + 0.45 * sin(uTime * 38.0);
  light += vec3(1.0, 0.16, 0.10) * uDanger * blink * exp(-under * under) * (3.5 * exp(-abs(gap) / 7.0) + 1.1 * outside * exp(-outer / 45.0));
  // 펜로즈: 튄 자리에서 빛이 표면을 따라 번진다
  float spill = atan(p.x, p.y) * 2.2;
  light += mix(vec3(0.66, 0.48, 1.0), vec3(1.0, 0.86, 0.7), exp(-outer / 24.0)) * uFlare * exp(-spill * spill) * outside * (1.3 * exp(-outer / 30.0) + 0.5 * exp(-outer / 130.0));
  light *= pulse;
  light = 1.0 - exp(-1.4 * light);

  gl_FragColor = vec4(light, clamp(hole + 0.7 * disk + ring, 0.0, 1.0));
}
