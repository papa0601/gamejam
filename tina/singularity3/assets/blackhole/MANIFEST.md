# 블랙홀 코어 (오너 제공 원본 그대로 사용, 2026-12-19 오너 결정)

- `blackhole_core_sheet.png`: `tina/assets/incoming/2026-12-19/blackhole_core_sheet_2048.png`(16384×4096)에서 잘라낸 4프레임 가로 시트(1013×1013 × 4 = 4052×1013).
  원본은 4096 간격 셀 4개(셀 중심 2048,2048)에 지름 1011 px 구가 있다. 셀마다 (1542,1542)부터 1013×1013을 그대로 잘랐다. 다시 그리거나 재샘플하지 않았다(16384 텍스처·256MB VRAM 회피용 프레임 크롭만).
- 런타임: `scripts/render/black_hole_visual.gd`가 Nearest·Unshaded AnimatedSprite2D, 배율 1로 그린다.
