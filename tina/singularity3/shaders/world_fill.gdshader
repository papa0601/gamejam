shader_type canvas_item;
render_mode unshaded;

// 정수가 아닌 배율로 월드 버퍼를 키울 때 쓴다(FixedWorldDisplay.fill).
// 픽셀 안쪽은 원래 색 그대로, 픽셀 경계에서만 화면 1px 폭으로 섞는다 → 픽셀 굵기가 들쭉날쭉하지 않다.

void fragment() {
	vec2 px = UV / TEXTURE_PIXEL_SIZE;
	vec2 seam = floor(px + 0.5);
	px = seam + clamp((px - seam) / fwidth(px), -0.5, 0.5);
	COLOR = texture(TEXTURE, px * TEXTURE_PIXEL_SIZE);
}
