class_name FixedWorldDisplay
extends WorldDisplay

## [singularity2 연결 코드] 1A: papa 카메라가 줌을 맡으므로 tina 월드 버퍼는 사다리 대신 고정 960×540.
## 정수 배율 확대·가운데 정렬·입력 역변환은 WorldDisplay를 그대로 쓴다.
const FIXED_BUFFER := Vector2i(960, 540)

func _requested_for(_output: Vector2i) -> Vector2i:
	return FIXED_BUFFER
