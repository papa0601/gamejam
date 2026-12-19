shader_type canvas_item;
render_mode unshaded, blend_mix;

// 월드 버퍼의 논리 px에서만 조리개·색을 그린다. HUD는 루트 뷰포트에서 합성된다.
uniform vec2 view_size = vec2(480.0, 270.0);
uniform float strength = 0.0;
uniform float blackout = 0.0;
uniform float recovery = 0.0;
uniform float focus_y = 0.66;

void fragment() {
	vec2 cell = floor(UV * view_size) + 0.5;
	vec2 d = (cell - vec2(0.5, focus_y - 0.04) * view_size) / view_size.y;
	float radius = length(d * vec2(0.8, 1.0));
	float aperture = mix(0.76, 0.06, max(strength * 0.71, blackout));
	float edge = smoothstep(aperture, aperture + 0.30, radius);
	float level = floor(edge * 6.0) / 6.0;
	float shade = max(blackout * 0.92, level * strength * 0.95);
	shade = mix(shade, 1.0, smoothstep(0.92, 1.0, blackout));
	float flare = floor(recovery * recovery * 7.0) / 7.0 * (1.0 - smoothstep(0.04, 0.86, radius));
	vec3 tint = mix(vec3(0.035, 0.013, 0.085), vec3(0.0), blackout);
	COLOR = vec4(mix(tint, vec3(1.0, 0.61, 0.26), flare), clamp(shade + flare * 0.22, 0.0, 1.0));
}
