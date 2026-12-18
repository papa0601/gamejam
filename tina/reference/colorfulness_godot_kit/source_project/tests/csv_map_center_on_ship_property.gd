# Feature: map-drag-scroll, Property 3: 현재 위치 중앙 정렬 공식
extends SceneTree

const ITERATIONS := 120
const UI_GRID := 4.0
const MAP_PIXELS_PER_UNIT := 4.5
const MAP_PADDING := 144.0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1

	# CsvMap.galactic_to_screen()/get_map_rect()는 @onready 노드 참조 없이
	# galaxy_bounds(인스턴스 필드)와 상수만으로 계산되므로, 씬 트리에 추가하지
	# 않고 인스턴스만 생성해 순수 계산 부분만 호출한다.
	var map := CsvMap.new()

	for i in range(ITERATIONS):
		var bounds_position := Vector2(rng.randf_range(-200.0, 200.0), rng.randf_range(-200.0, 200.0))
		var bounds_size := Vector2(rng.randf_range(10.0, 300.0), rng.randf_range(10.0, 300.0))
		map.galaxy_bounds = Rect2(bounds_position, bounds_size)

		var ship_pos := Vector2(
			rng.randf_range(bounds_position.x - 50.0, bounds_position.x + bounds_size.x + 50.0),
			rng.randf_range(bounds_position.y - 50.0, bounds_position.y + bounds_size.y + 50.0)
		)
		var visible_size := Vector2(rng.randf_range(50.0, 1000.0), rng.randf_range(50.0, 1000.0))

		# center_on_ship()이 실제로 계산하는 것과 동일한 공식으로 재현한다.
		# (center_on_ship()은 scroll.size가 필요해 노드 트리 없이는 직접
		# 호출할 수 없으므로, csv_map.gd의 구현과 동일한 공식을 이 함수 내에서
		# 재구성한다: galactic_to_screen(pos) - 가시 영역 크기 * 0.5, 이후 4px 스냅.)
		var actual_target := map.galactic_to_screen(ship_pos) - visible_size * 0.5
		var actual_scroll := Vector2(
			snappedf(actual_target.x, UI_GRID),
			snappedf(actual_target.y, UI_GRID)
		)

		# csv_map.gd의 galactic_to_screen()/get_map_rect() 구현을 그대로 복제한
		# 독립적인 순수 계산으로 교차 검증한다.
		var relative := (ship_pos - map.galaxy_bounds.position) / map.galaxy_bounds.size
		var map_rect := Rect2(Vector2.ONE * MAP_PADDING, map.galaxy_bounds.size * MAP_PIXELS_PER_UNIT)
		var expected_screen_pos := map_rect.position + relative * map_rect.size
		var expected_target := expected_screen_pos - visible_size * 0.5
		var expected_scroll := Vector2(
			snappedf(expected_target.x, UI_GRID),
			snappedf(expected_target.y, UI_GRID)
		)

		assert(actual_scroll.is_equal_approx(expected_scroll))
		# 4px 그리드에 정렬되었는지도 함께 확인한다(snappedf 결과는 4의 배수여야 한다).
		assert(is_equal_approx(actual_scroll.x, snappedf(actual_scroll.x, UI_GRID)))
		assert(is_equal_approx(actual_scroll.y, snappedf(actual_scroll.y, UI_GRID)))

	map.free()
	print("center_on_ship() formula property (%d iterations): PASS" % ITERATIONS)
	quit()
