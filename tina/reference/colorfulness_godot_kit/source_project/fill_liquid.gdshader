shader_type canvas_item;
render_mode unshaded;

// 액체의 앞면·뒷면과 유리 테두리 색상입니다.
uniform vec3 backFillColour : source_color = vec3(0.25, 0.55, 0.75);
uniform vec3 frontFillInnerColour : source_color = vec3(0.35, 1.0, 1.0);
uniform vec3 frontFillOuterColour : source_color = vec3(0.0, 0.35, 1.0);
uniform vec3 ringColour : source_color = vec3(0.12, 0.23, 0.32);
uniform vec3 fresnelColour : source_color = vec3(0.0, 0.88, 1.0);
uniform vec4 fillcolour : source_color = vec4(1.0);
uniform vec4 glassColour : source_color = vec4(0.035, 0.065, 0.11, 1.0);

// 화면의 실제 크기로 양 축을 각각 양자화해 항상 4px 블록으로 표시합니다.
uniform vec2 control_size = vec2(104.0, 256.0);
const float pixel_size = 4.0;
uniform float ringWidth : hint_range(4.0, 12.0, 4.0) = 4.0;
uniform float corner_radius : hint_range(0.0, 128.0, 4.0) = 32.0;
uniform float fill_per : hint_range(0.0, 1.0) = 0.0;
uniform float animation_speed : hint_range(0.0, 4.0, 0.1) = 1.0;
uniform float wave_amplitude : hint_range(0.0, 16.0, 4.0) = 4.0;
uniform sampler2D light_gradient : filter_nearest, repeat_disable;
uniform float glow_energy : hint_range(0.0, 2.0) = 0.4;
// 바의 배치 크기는 유지하고 주변 발광을 그릴 영역만 확장합니다.
uniform float glow_range : hint_range(0.0, 64.0, 4.0) = 16.0;

void vertex() {
	VERTEX += (UV * 2.0 - 1.0) * glow_range;
}

// 둥근 액체 용기의 경계를 픽셀 좌표에서 계산합니다.
float container_distance(vec2 p, vec2 half_size, float radius) {
	vec2 q = abs(p) - half_size + vec2(radius);
	return length(max(q, vec2(0.0))) + min(max(q.x, q.y), 0.0) - radius;
}

void fragment() {
	vec2 dimensions = max(control_size, vec2(pixel_size * 4.0));
	vec2 pixel = (floor((UV * (dimensions + vec2(glow_range * 2.0)) - vec2(glow_range)) / pixel_size) + vec2(0.5)) * pixel_size;
	vec2 centered = pixel - dimensions * 0.5;
	float radius = min(min(dimensions.x, dimensions.y) * 0.5, corner_radius);
	float outer = 1.0 - step(0.0, container_distance(centered, dimensions * 0.5, radius));
	float inner = 1.0 - step(0.0, container_distance(centered, dimensions * 0.5 - vec2(ringWidth), max(radius - ringWidth, 0.0)));
	float ring = outer - inner;

	// 진행률은 아래에서 위로 증가합니다. 0과 1에서는 파도를 꺼 정확히 비우고 채웁니다.
	float progress = clamp(fill_per, 0.0, 1.0);
	float phase = TIME * animation_speed;
	float wave_strength = sin(progress * PI);
	float wave_x = pixel.x / dimensions.x * PI * 2.0;
	float front_wave = sin(wave_x + phase * 2.0) * wave_amplitude * wave_strength;
	float back_wave = sin(wave_x - phase * 2.0 + PI) * wave_amplitude * wave_strength;
	float level = dimensions.y - ringWidth - progress * (dimensions.y - 2.0 * ringWidth);
	float front = step(level + front_wave, pixel.y) * inner;
	float back = step(level + back_wave, pixel.y) * inner * (1.0 - front);
	if (progress <= 0.0) {
		front = 0.0;
		back = 0.0;
	} else if (progress >= 1.0) {
		front = inner;
		back = 0.0;
	}
	float liquid = front + back;

	// 내부 광택과 별도로 채워진 높이 주변에만 외부 발광을 표시합니다.
	vec2 glow_uv = vec2(pixel.x / dimensions.x,
		(pixel.y - level) / max(dimensions.y - level, pixel_size));
	float glow = texture(light_gradient, clamp(glow_uv, vec2(0.0), vec2(1.0))).r;
	float edge = pow(clamp(abs(centered.x) / max(dimensions.x * 0.5, 1.0), 0.0, 1.0), 3.0);
	vec3 front_color = mix(frontFillInnerColour, frontFillOuterColour, edge);
	vec3 rgb = ring * ringColour + inner * (1.0 - liquid) * glassColour.rgb;
	rgb += (front * front_color + back * backFillColour) * fillcolour.rgb;
	rgb += liquid * glow * glow_energy * fresnelColour;
	float shell_distance = max(container_distance(centered, dimensions * 0.5, radius), 0.0);
	float above_liquid = max(level - pixel.y, 0.0);
	float distance_to_liquid = length(vec2(shell_distance, above_liquid));
	float halo_uv = clamp(distance_to_liquid / max(glow_range, pixel_size), 0.0, 1.0);
	float halo = texture(light_gradient, vec2(0.5 + halo_uv * 0.25, 0.5)).r;
	halo *= (1.0 - step(glow_range, distance_to_liquid)) * step(0.0001, progress);
	float halo_alpha = clamp(halo * glow_energy * 0.22, 0.0, 0.7) * (1.0 - outer);
	// 유리의 알파는 빈 내부에만 적용하고 액체·테두리·주변 발광은 유지합니다.
	float surface_alpha = ring + liquid + inner * (1.0 - liquid) * glassColour.a;
	COLOR = vec4(mix(fresnelColour, rgb, outer), (surface_alpha + halo_alpha) * fillcolour.a);
}
