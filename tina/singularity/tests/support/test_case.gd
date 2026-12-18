extends RefCounted

## 테스트 기반 클래스. tests/<영역>_<이름>_test.gd 파일이 이 스크립트를 extends 하고 run()을 구현한다.
## run()은 await를 써도 된다. tree = 러너의 SceneTree, root = 루트 Window.
## GPU가 필요한 테스트는 requires_gpu()에서 true를 돌려준다(헤드리스에서는 건너뜀).

var tree: SceneTree
var failures := PackedStringArray()
var checks := 0

func requires_gpu() -> bool:
	return false

func run() -> void:
	pass

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures.append(message)

func check_eq(actual: Variant, expected: Variant, message: String) -> void:
	checks += 1
	var numeric := (actual is float or actual is int) and (expected is float or expected is int)
	var ok: bool = is_equal_approx(float(actual), float(expected)) if numeric else (typeof(actual) == typeof(expected) and actual == expected)
	if not ok:
		failures.append("%s: 기대 %s, 실제 %s" % [message, expected, actual])

## 테스트 출력 전용 경로 (DEV_RULES §4: /tmp·Windows 절대 경로 금지)
func output_path(file_name: String) -> String:
	var dir := "user://test_output"
	DirAccess.make_dir_recursive_absolute(dir)
	return dir.path_join(file_name)

## 비교 테스트용 고정 시드 난수 (키트 StarField 무작위 문제 대응)
func seeded_rng(seed_value: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return rng
