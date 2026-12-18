class_name PixelGridCheck
extends RefCounted

## GPU 캡처 이미지가 grid×grid 블록마다 한 색인지 검사한다.
## 키트 background_pixels_render.gd의 고정 8px 검사를 고친 것: grid를 인자로 받는다(이 프로젝트 = 출력 배율, 기본 4).
## 반환: 어긋난 첫 좌표들(최대 max_reports개). 빈 배열이면 통과.

static func find_off_grid(image: Image, grid: int, origin := Vector2i.ZERO, max_reports := 8) -> Array[Vector2i]:
	var bad: Array[Vector2i] = []
	for y in range(origin.y, image.get_height(), grid):
		for x in range(origin.x, image.get_width(), grid):
			var expected := image.get_pixel(x, y)
			for dy in mini(grid, image.get_height() - y):
				for dx in mini(grid, image.get_width() - x):
					if not image.get_pixel(x + dx, y + dy).is_equal_approx(expected):
						bad.append(Vector2i(x + dx, y + dy))
						if bad.size() >= max_reports:
							return bad
						break
	return bad
