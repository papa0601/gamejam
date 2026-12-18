// 시설 내벽 배경. 블랙홀 둘레에서 벽이 휘어 보인다(중력렌즈).
precision highp float;

uniform float uTime;
uniform vec2 uResolution;
uniform vec2 uCenter; // 블랙홀 중심(px, 왼쪽 위 기준)
uniform float uRadius; // 블랙홀 반지름(px, 줌 적용 전)
uniform float uZoom;
uniform float uEscapeRadius; // 여기를 넘으면 탈출(px)
uniform float uRotation; // 세상이 돌아간 각도(rad)

varying vec2 outTexCoord;

const float BEND = 0.42; // 벽이 안쪽으로 휘는 정도
const float TWIST = 0.35; // 블랙홀 회전에 벽이 비틀려 보이는 정도
const float PANELS = 36.0;
const float PILLARS = 12.0;
const float TAU = 6.2831853;

float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

// 중심이 0인 선. width는 px.
float line(float x, float width) {
  return 1.0 - smoothstep(width * 0.5, width * 0.5 + 1.2, abs(x));
}

// 블랙홀을 둥글게 감싼 벽. turn = 바퀴 수, r = 중심에서의 거리(px)
vec3 wall(float turn, float r) {
  vec2 grid = vec2(turn * PANELS, r / 60.0);
  vec2 cell = vec2(mod(floor(grid.x), PANELS), floor(grid.y));
  vec2 inCell = 0.5 - abs(fract(grid) - 0.5);
  vec2 toEdge = inCell * vec2(TAU * r / PANELS, 60.0);

  vec3 color = vec3(0.030, 0.038, 0.072) * (0.8 + 0.45 * hash(cell));
  color += vec3(0.030, 0.042, 0.075) * max(line(toEdge.x, 2.0), line(toEdge.y, 2.0));

  // 바큇살처럼 뻗은 기둥과 그 위의 조명 띠
  float spoke = turn * PILLARS + 0.5;
  float column = (fract(spoke) - 0.5) * TAU * r / PILLARS;
  color = mix(color, vec3(0.018, 0.022, 0.045), 1.0 - smoothstep(17.0, 19.0, abs(column)));
  color += vec3(0.040, 0.055, 0.095) * line(abs(column) - 18.0, 1.5);
  float lampRow = floor(r / 90.0);
  float lampY = r - (lampRow + 0.5) * 90.0;
  float id = hash(vec2(mod(floor(spoke), PILLARS), lampRow));
  float flicker = id > 0.6 ? 0.6 + 0.4 * step(0.25, hash(vec2(id * 90.0, floor(uTime * 7.0)))) : 1.0;
  float lamp = line(column, 3.0) * (1.0 - smoothstep(16.0, 18.0, abs(lampY)));
  float lampGlow = exp(-length(vec2(column, max(abs(lampY) - 16.0, 0.0))) / 14.0);
  color += vec3(0.30, 0.52, 0.85) * flicker * (0.55 * lamp + 0.09 * lampGlow);
  return color;
}

void main() {
  vec2 px = outTexCoord * uResolution;
  vec2 p = (px - vec2(uCenter.x, uResolution.y - uCenter.y)) / (uRadius * uZoom);
  float d = max(length(p), 0.9);
  float bend = 1.0 / (d * d * d);

  // 벽은 조금 느리게 돌아서 발판보다 뒤에 있어 보인다.
  float angle = atan(p.x, p.y) + uRotation * 0.85 + TWIST * bend;
  vec3 color = wall(angle / TAU, d * (1.0 - BEND * bend) * uRadius);
  color += vec3(0.05, 0.09, 0.16) * smoothstep(1.7, 2.9, d); // 바깥에서 스며드는 빛

  float nearby = exp(-max(d - 1.0, 0.0) * 2.2);
  color *= 1.0 + vec3(3.6, 1.5, 0.5) * nearby; // 블랙홀 빛을 받은 벽

  // 탈출 고리: 얇은 빛의 선과 바깥으로 더 멀리 번지는 빛
  float beyond = d * uRadius - uEscapeRadius;
  color += vec3(0.66, 0.83, 1.0) * 0.36 * exp(-abs(beyond) / (beyond > 0.0 ? 45.0 : 20.0));
  color += line(beyond * uZoom, 2.0);

  color += (hash(px) - 0.5) / 255.0;
  gl_FragColor = vec4(color, 1.0);
}
