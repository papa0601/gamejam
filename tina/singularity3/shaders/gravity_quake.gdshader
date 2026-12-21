shader_type canvas_item;
render_mode unshaded, blend_disabled;

// 중력장 흔들림. 블랙홀에서 바깥으로 퍼지는 물결이 화면을 반경 방향으로 민다.
uniform sampler2D screen_tex : hint_screen_texture, filter_nearest, repeat_disable;
uniform vec2 view_size = vec2(960.0, 540.0);
uniform vec2 hole = vec2(480.0, 900.0);
uniform float front = 0.0; // 물결 앞머리까지의 거리(px)
uniform float amplitude = 0.0; // 최대 밀기(px)
uniform float wave_number = 0.035;
uniform float tail = 320.0; // 앞머리 뒤로 잦아드는 길이(px)

void fragment() {
	// [singularity2 픽셀] px 중심에서 계산, 미는 양은 정수 px
	vec2 at = floor(UV * view_size) + 0.5;
	vec2 d = at - hole;
	float dist = max(length(d), 1.0);
	float behind = front - dist;
	float envelope = behind > 0.0 ? smoothstep(0.0, 90.0, behind) * exp(-behind / tail) : 0.0;
	vec2 from = at - d / dist * sin(behind * wave_number) * envelope * amplitude;
	vec2 uv = (floor(SCREEN_UV * view_size) + 0.5 + floor(from - at + 0.5)) / view_size;
	vec3 color = texture(screen_tex, clamp(uv, vec2(0.0), vec2(1.0))).rgb;
	float crest = envelope * exp(-behind / 60.0) * amplitude / 14.0;
	COLOR = vec4(color + vec3(0.30, 0.22, 0.45) * crest * 0.35, 1.0);
}
