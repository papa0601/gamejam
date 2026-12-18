shader_type canvas_item;

uniform float uTime = 0.0;
uniform vec2 uResolution = vec2(960.0, 540.0);
uniform vec2 uCenter = vec2(480.0, 690.0);
uniform float uRadius = 310.0;
uniform float uZoom = 1.0;
uniform float uRotation = 0.0;

const float CELL = 64.0;
const float DENSITY = 0.42;
const float PARALLAX = 0.6;
const float BEND = 0.42;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

vec3 stars(vec2 p) {
	vec2 cell = floor(p / CELL);
	float id = hash(cell);
	if (id > DENSITY) return vec3(0.0);

	float kind = hash(cell + 17.0);
	vec2 spot = (0.15 + 0.7 * vec2(hash(cell + 31.0), hash(cell + 47.0))) * CELL;
	vec2 away = abs(p - cell * CELL - spot);
	float size = kind > 0.9 ? 1.5 : (kind > 0.5 ? 1.0 : 0.7);
	float star = 1.0 - smoothstep(size, size + 0.8, max(away.x, away.y));
	if (kind > 0.9) {
		float ray = 1.0 - smoothstep(0.5, 1.3, min(away.x, away.y));
		star += 0.55 * ray * (1.0 - smoothstep(2.0, 7.0, max(away.x, away.y)));
	}
	float twinkle = 0.8 + 0.2 * sin(uTime * (0.6 + 1.6 * kind) + id * 40.0);
	vec3 tint = mix(vec3(0.62, 0.78, 1.0), vec3(1.0, 0.86, 0.70), step(0.7, hash(cell + 71.0)));
	return tint * star * twinkle * (0.35 + 0.65 * kind);
}

void fragment() {
	vec2 px = vec2(UV.x, 1.0 - UV.y) * uResolution;
	vec2 p = (px - vec2(uCenter.x, uResolution.y - uCenter.y)) / max(uRadius * uZoom, 0.0001);
	float d = max(length(p), 0.9);
	float bend = 1.0 / (d * d * d);

	float turn = uRotation * PARALLAX;
	float c = cos(turn);
	float s = sin(turn);
	vec2 sky = mat2(vec2(c, -s), vec2(s, c)) * p;
	sky *= (1.0 - BEND * bend) * uRadius;

	vec3 color = mix(vec3(0.016, 0.018, 0.040), vec3(0.024, 0.032, 0.070), smoothstep(1.2, 3.0, d));
	color += stars(sky);
	color += vec3(0.16, 0.06, 0.02) * exp(-max(d - 1.0, 0.0) * 3.0);

	color += (hash(px) - 0.5) / 255.0;
	COLOR = vec4(color, 1.0);
}
