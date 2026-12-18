# scripts/physics — 담당: hl-physics-engineer

극좌표 물리 루프, 중력·공전·추락, 작용·반작용 점프(경량 4종 보정), 쉘터 판정, 펜로즈 도약(papa 방식) 물리. GDD §3, §4. 원칙 1(발판 = RigidBody2D), 원칙 4(외곽 유입·안쪽 수축, 인위적 리스폰 금지).

## 구현할 것
- 플레이어 물리 몸체: `scenes/player/player.tscn`의 자리 표시(`scripts/core/player_placeholder.gd`)를 교체. **`place_at_polar(r, theta)` 메서드와 `r`, `theta` 속성을 유지**해야 디버그 씬(F2·PageUp/Down·[ ])이 동작한다. 원점 = 발밑 가운데, 그림 프레임 64×64.
- 발판: `data/platforms/platform_*.tres`(PlatformTypeDef)를 읽어 RigidBody2D 생성 → `%Platforms` 아래에 넣는다. 질량·반동은 `GameData.data.mass_classes` / `recoil_shares()`.
- 펜로즈 잔해: `%Pickups` 아래. 공급은 외곽 파편 유입(papa의 4초 제자리 부활 `return_time` 쓰지 않음).
- 고정 타임스텝: `_physics_process` 60Hz(project.godot). 고정 시드 스모크는 `tests/physics_*_test.gd`(러너가 자동 실행, `tests/support/test_case.gd` extends).

## 데이터 (수치 소유)
- `data/gravity_config.tres` (GravityConfig), `data/jump_config.tres` (JumpConfig), `data/penrose_tuning.tres` (PenroseTuning — papa `tuning.js` 값 그대로, **단위가 papa px**: ERGO_RADIUS 450 ≠ R_ERGO 1080. 환산 정해서 값 갱신), `data/mass_balance.csv`(중력총과 공유).
- 좌표 규약: `scripts/core/polar_math.gd` (x = r·sinθ, y = −r·cosθ, θ=0 위).

## 보낼 신호 (`scripts/core/event_bus.gd`)
`player_landed`, `player_jumped`, `player_airborne`, `altitude_changed`(**매 물리 스텝**: 진행 판정·HUD·레이더·카메라가 씀), `player_dimensions_changed`, `shelter_clearance_changed`, `player_fell_into_horizon`, `penrose_debris_picked`, `penrose_leap_charged`, `penrose_time_scale_changed`, `penrose_leap_fired`, `hitstop_requested`, `camera_shake_requested`, `platforms_fused`.
엔딩·로그·L3·지평선 추락 판정은 `scripts/core/progress_tracker.gd`가 `altitude_changed`로 이미 한다(중복 구현 금지).

## 입력
`move_left`(A), `move_right`(D), `jump`(Space: 지상 점프·홀드 웅크림, 공중에서 잔해를 들고 있으면 펜로즈 도약).
