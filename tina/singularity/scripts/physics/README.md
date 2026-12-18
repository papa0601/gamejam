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

## 구현 현황 (2026-12-19, 버티컬 슬라이스 2단계)
| 파일 | 내용 |
|---|---|
| `player_body.gd` (PlayerBody, extends PlayerPlaceholder) | 플레이어 물리. 시각(우주인 SpriteFrames, set_visual_state)은 상속으로 재사용. 치수 API·중력총용 질의 |
| `orbit_platform.gd` (OrbitPlatform, RigidBody2D) | 발판 강체. 극좌표 궤도 적분, 중력총 힘 API, 그림 잠정 대응표 |
| `platform_field.gd` (PlatformField) | 생태계: 초기 채우기, 외곽 유입, 추락·제거, 강착 합성, 잔해 공급 |
| `penrose_rules.gd` / `penrose_debris.gd` / `penrose_preview.gd` | 펜로즈(papa 방식) 규칙·잔해·궤적 점선. papa→GDD 환산 s = r_ergo / ergo_radius |
| `orbital_physics.gd` | 순수 계산(중력·케플러·효율·탄성·speed_to_reach) |
| `sim_clock.gd` | 다이빙 슬로우·히트스톱 시뮬레이션 시간 |
| `physics_defaults.gd` | 아직 데이터 스키마에 없는 HTML 상수(architect에게 이전 요청) |

`player.tscn`은 `PlayerBody`를 사용한다. bootstrap이 `PlatformField`를 조립한 뒤 플레이어를 배치한다.

## 월드 스케일(2단계 후속, 2026-12-19)
- `world_scale.gd`(`WorldScale`) 한 곳에서 GDD 데이터 → 런타임 논리 px 환산. k = `DEFAULT_PX_PER_UNIT` 0.625.
- 반경 척도(×k): 반경·궤도 길이·속도·가속도·사거리. 캐릭터 척도: 플레이어 16×25 px 고정, 쉘터 H 13~25 px(그림), 잔해 hover 21 / pickup 24 / 반경 8 px.
- `PhysicsDefaults`: `*_GDD` 상수가 원본, 같은 이름의 static var가 px(`rescale(k)`).
- 경계: `EventBus.altitude_changed`, `PlayerBody.r`, `place_at_polar`의 r은 GDD 고도 단위(받는 쪽이 모두 GDD 데이터와 비교). 위치·속도·치수는 px.
- 쉘터: `OrbitPlatform`이 `ShelterAssembly`에 동일한 폭과 개구부 높이를 전달한다. 바닥과 지붕 두께는 14px이며 타일 위치에서 충돌 경계를 정한다.
- 접지 빔 접촉: 기존 경량 강착을 먼저 검사하고, 남은 겹침은 빔 대상 발판을 분리한다. 지지 발판에는 반동을 전달하지 않는다.
