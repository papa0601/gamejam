#pragma phaserTemplate(shaderName)
precision highp float;

// 화면 가장자리만 흐린다. from~to 선분 둘레(주인공과 겨눌 발판)는 또렷하게 남긴다.
uniform sampler2D uMainSampler;
uniform vec2 uResolution;
uniform float uStrength; // 맨 가장자리에서 번지는 폭(px)
uniform float uStart; // 흐려지기 시작하는 곳. 화면 가운데가 0, 옆 끝이 1
uniform vec2 uFrom;
uniform vec2 uTo;
varying vec2 outTexCoord;

const int TAPS = 28;
const float GOLDEN_ANGLE = 2.39996;
const float CLEAR_WIDTH = 110.0; // 선분에서 이만큼까지는 또렷하다(px)
const float CLEAR_FADE = 130.0;

float distanceToSegment(vec2 point, vec2 from, vec2 to) {
  vec2 along = to - from;
  float t = clamp(dot(point - from, along) / max(dot(along, along), 1.0), 0.0, 1.0);
  return length(point - from - along * t);
}

void main() {
  vec2 px = vec2(outTexCoord.x, 1.0 - outTexCoord.y) * uResolution;
  float edge = smoothstep(uStart, 1.15, length(outTexCoord * 2.0 - 1.0));
  float open = smoothstep(CLEAR_WIDTH, CLEAR_WIDTH + CLEAR_FADE, distanceToSegment(px, uFrom, uTo));
  float spread = uStrength * edge * open;

  vec4 sum = texture2D(uMainSampler, outTexCoord);
  for (int i = 1; i < TAPS; i++) {
    float turn = float(i) * GOLDEN_ANGLE;
    float reach = sqrt(float(i) / float(TAPS)) * spread;
    sum += texture2D(uMainSampler, clamp(outTexCoord + vec2(cos(turn), sin(turn)) * reach / uResolution, 0.0, 1.0));
  }
  gl_FragColor = sum / float(TAPS);
}
