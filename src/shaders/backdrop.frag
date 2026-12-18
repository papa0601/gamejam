// 별하늘 배경. 블랙홀 가까이에서는 별이 바깥으로 밀려 보인다(중력렌즈).
precision highp float;

uniform float uTime;
uniform vec2 uResolution;
uniform vec2 uCenter; // 블랙홀 중심(px, 왼쪽 위 기준)
uniform float uRadius; // 블랙홀 반지름(px, 줌 적용 전)
uniform float uZoom;
uniform float uEscapeRadius; // 여기를 넘으면 탈출(px)
uniform float uRotation; // 세상이 돌아간 각도(rad)

varying vec2 outTexCoord;

const float CELL = 64.0; // 이 크기의 칸마다 별이 많아야 하나(px)
const float DENSITY = 0.42; // 칸에 별이 있을 확률
const float PARALLAX = 0.6; // 별이 발판보다 느리게 도는 정도
const float BEND = 0.42; // 블랙홀 둘레에서 휘는 정도

float hash(vec2 p) {
  vec3 q = fract(vec3(p.xyx) * 0.1031);
  q += dot(q, q.yzx + 33.33);
  return fract((q.x + q.y) * q.z);
}

// 픽셀풍의 네모난 별. 가끔 밝은 별은 십자로 빛난다.
vec3 stars(vec2 p) {
  vec2 cell = floor(p / CELL);
  float id = hash(cell);
  if (id > DENSITY) return vec3(0.0);

  float kind = hash(cell + 17.0);
  vec2 spot = (0.15 + 0.7 * vec2(hash(cell + 31.0), hash(cell + 47.0))) * CELL;
  vec2 away = abs(p - cell * CELL - spot);
  float size = kind > 0.9 ? 1.5 : kind > 0.5 ? 1.0 : 0.7;
  float star = 1.0 - smoothstep(size, size + 0.8, max(away.x, away.y));
  if (kind > 0.9) {
    float ray = 1.0 - smoothstep(0.5, 1.3, min(away.x, away.y));
    star += 0.55 * ray * (1.0 - smoothstep(2.0, 7.0, max(away.x, away.y)));
  }
  float twinkle = 0.8 + 0.2 * sin(uTime * (0.6 + 1.6 * kind) + id * 40.0);
  vec3 tint = mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.86, 0.70), step(0.7, hash(cell + 71.0)));
  return tint * star * twinkle * (0.35 + 0.65 * kind);
}

void main() {
  vec2 px = outTexCoord * uResolution;
  vec2 p = (px - vec2(uCenter.x, uResolution.y - uCenter.y)) / (uRadius * uZoom);
  float d = max(length(p), 0.9);
  float bend = 1.0 / (d * d * d);

  float turn = uRotation * PARALLAX;
  vec2 sky = mat2(cos(turn), -sin(turn), sin(turn), cos(turn)) * p;
  sky *= (1.0 - BEND * bend) * uRadius;

  vec3 color = mix(vec3(0.016, 0.018, 0.040), vec3(0.024, 0.032, 0.070), smoothstep(1.2, 3.0, d));
  color += stars(sky);
  color += vec3(0.16, 0.06, 0.02) * exp(-max(d - 1.0, 0.0) * 3.0); // 블랙홀이 번지는 빛

  // 탈출 고리: 얇은 빛의 선과 바깥으로 더 멀리 번지는 빛
  float beyond = d * uRadius - uEscapeRadius;
  color += vec3(0.66, 0.83, 1.0) * 0.30 * exp(-abs(beyond) / (beyond > 0.0 ? 45.0 : 20.0));
  color += 1.0 - smoothstep(1.0, 2.2, abs(beyond * uZoom));

  color += (hash(px) - 0.5) / 255.0;
  gl_FragColor = vec4(color, 1.0);
}
