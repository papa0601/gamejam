class_name PolarMath
extends RefCounted

## 극좌표 ↔ 월드 좌표. 프로토타입 HTML과 같은 규약: x = r·sinθ, y = -r·cosθ (θ=0이 화면 위, 시계 방향 +, Godot y 아래 +).
## 좌표계 정의 (DEV_RULES §2):
##   1) 물리 연속 좌표 = 월드 단위 Vector2 (블랙홀 중심 원점). 물리는 이 값만 쓴다.
##   2) 극좌표 상태 (r, θ) = 이 파일의 변환으로 얻는다.
##   3) 논리 픽셀 좌표 = WorldViewport(기본 480×270) 안의 정수 px. 카메라(회전·길이 수축 줌)가 1)→3)을 만든다.
##   4) 최종 출력 = 논리 px × 정수 배율(1920×1080에서 4배). project.godot의 canvas_items + integer.
## 1 월드 단위 = 몇 논리 px인지는 미정(ROSTER 미해결 결정).

static func to_world(r: float, theta: float) -> Vector2:
	return Vector2(r * sin(theta), -r * cos(theta))

static func to_polar(position: Vector2) -> Vector2:
	return Vector2(position.length(), atan2(position.x, -position.y))

static func wrap_angle(angle: float) -> float:
	return wrapf(angle, -PI, PI)

## 바깥쪽(+r) 단위 벡터
static func radial_unit(position: Vector2) -> Vector2:
	return position.normalized() if position.length_squared() > 0.0 else Vector2.UP

## 순행(θ 증가) 방향 단위 벡터
static func tangent_unit(position: Vector2) -> Vector2:
	var r := radial_unit(position)
	return Vector2(-r.y, r.x)
