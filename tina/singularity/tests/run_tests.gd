extends SceneTree

## 테스트 러너. 사용:
##   <godot_console> --headless --path tina/singularity --script res://tests/run_tests.gd
##   <godot_console> --headless --path tina/singularity --script res://tests/run_tests.gd -- --filter=data_
## res://tests/ 바로 아래의 *_test.gd를 이름순으로 실행한다. 각 파일은 tests/support/test_case.gd를 extends 한다.
## 이름 규칙: core_/data_/ui_ = godot-architect, physics_ = physics-engineer, gravgun_ = gravgun-designer, render_ = spaghetti-shader.
## 종료 코드: 실패 0개면 0, 아니면 1. GPU 테스트는 헤드리스에서 SKIP으로 표시한다.

const TEST_DIR := "res://tests"
const WATCHDOG_SECONDS := 300.0 ## 테스트 하나가 이 시간 안에 끝나지 않으면(스크립트 오류로 멈춤 등) 종료 코드 2로 끝낸다

var _watch_generation := 0
var _current_file := ""

func _initialize() -> void:
	_run.call_deferred()

## 테스트마다 감시 타이머를 새로 건다(전체 시간이 아니라 테스트 하나의 시간 제한).
func _arm_watchdog(file: String) -> void:
	_watch_generation += 1
	_current_file = file
	var generation := _watch_generation
	create_timer(WATCHDOG_SECONDS, true, false, true).timeout.connect(func() -> void:
		if generation != _watch_generation:
			return
		print("FAIL  %s  러너 감시 시간 초과(%d초). 스크립트 오류로 멈췄을 수 있다" % [_current_file, WATCHDOG_SECONDS])
		quit(2))

func _run() -> void:
	await process_frame # 오토로드 준비
	var filter := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--filter="):
			filter = arg.trim_prefix("--filter=")
	var headless := DisplayServer.get_name() == "headless"
	var files := Array(DirAccess.get_files_at(TEST_DIR))
	files.sort()
	var passed := 0
	var failed := 0
	var skipped := 0
	for file in files:
		if not String(file).ends_with("_test.gd") or (not filter.is_empty() and not String(file).contains(filter)):
			continue
		var script := load(TEST_DIR.path_join(file)) as GDScript
		if script == null or not script.can_instantiate():
			print("FAIL  %s  (스크립트를 불러올 수 없음 또는 파싱 오류)" % file)
			failed += 1
			continue
		var case = script.new()
		case.tree = self
		if case.requires_gpu() and headless:
			print("SKIP  %s  (GPU 필요, 헤드리스)" % file)
			skipped += 1
			continue
		var started := Time.get_ticks_msec()
		_arm_watchdog(file)
		await case.run()
		var ms := Time.get_ticks_msec() - started
		if case.failures.is_empty():
			print("PASS  %s  (%d checks, %d ms)" % [file, case.checks, ms])
			passed += 1
		else:
			print("FAIL  %s  (%d/%d checks failed)" % [file, case.failures.size(), case.checks])
			for failure in case.failures:
				print("        - %s" % failure)
			failed += 1
	_watch_generation += 1
	print("결과: PASS %d / FAIL %d / SKIP %d" % [passed, failed, skipped])
	quit(0 if failed == 0 else 1)
