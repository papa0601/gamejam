# scripts/gravgun — 담당: hl-gravgun-designer

홀드 빔 중력총 방안 B(원칙 2): 접지 = 반동 0% 지형 편집 / 공중 = 에너지 제한 질량 편향 반동(경량 85:15, 중량 50:50, 고중량·쉘터 10:90). 소프트 락온 + 스티키 유예 0.14s + 테더 래치 1.25x + 궤도 브레이크 + Catch Brake. GDD §5.

## 붙일 곳
- 입력: `beam_repel`(LMB 홀드), `beam_attract`(RMB 홀드). 조준은 마우스 위치(액션 없음). 화면 → 월드 변환은 `%WorldViewport`의 canvas_transform 역변환을 쓴다(WorldView 컨테이너가 입력을 넘겨 줌).
- 대상: `%Platforms` 아래 발판(RigidBody2D)과 그 PlatformTypeDef(`mass_class`). 반동 비율은 `GameData.data.recoil_shares(mass_class)`.
- 접지/공중 판정: `PlayerBody.grounded_platform()`으로 실제 지지를 확인하고 `EventBus.player_landed`에서 즉시 완충한다. 코요테 유예는 점프에 적용한다.
- 보낼 신호: `beam_started`, `beam_ended`, `beam_energy_changed`, `beam_lock_changed`. `platforms_fused`는 물리에서 발신하고 중력총은 래치 이전에 사용한다.
- 수치: `data/settings.tres` (BeamSettings, 빔 항목 소유). 질량별 값은 `data/mass_balance.csv`.
- 빔 그림: `tina/assets/vfx/pixel_beam/`(pixel-artist 준비). **라이선스상 공개 저장소 금지** → Godot 사본은 `tina/singularity/assets/vfx/pixel_beam/`에 두고 git에서 무시된다(`.gitignore` 등록됨). 이 경로 밖에 복사하지 말 것.
- 테스트: `tests/gravgun_*_test.gd`.
- HUD의 에너지 게이지는 `beam_energy_changed`를 구독하고 잔량과 과열 상태를 표시한다.

## 구현 (슬라이스 3단계, 2026-12-19)
- `gravity_gun.gd` (`GravityGun`, Node2D): 락온·래치·빔 물리·에너지·신호. `simulate(dt, {repel, attract, aim})`가 한 스텝(테스트는 `auto_input = false`).
  - bootstrap이 `%Effects` 아래에 만들고 `setup(player, platform_field, world_display)`를 호출한다. 마우스는 `%World`(WorldDisplay)의 `screen_to_world(root_to_screen(root 마우스))`.
  - process_physics_priority −5: PlatformField(−10) 뒤, PlayerBody(0) 앞. dt는 `SimClock.step`(히트스톱·다이빙 슬로우 반영).
  - 단위: `WorldScale.px_data()`가 `BeamSettings` 거리·가속을 논리 px로 한 번 환산한다. 경량 1.35x는 `OrbitPlatform.get_beam_range_multiplier()`, 반동 몫은 `get_recoil_shares()`.
  - 버튼을 떼면 그 스텝에 힘이 끝나고(`_release`), 빔 그림은 `release()`로 잔광(END)만 재생한다.
- `beam_targeting.gd` (`BeamTargeting`): 사거리, 원뿔 소프트 락온 점수, 합성 짝, 0.4s 고스트 호(순수 함수).
- `gravgun_reticle.gd`: 커서(월드 버퍼 CanvasLayer, 정수 1px). 접지 시안 십자선 / 공중 산호 괄호(공중 빔 중 호박) + 원형 에너지 아크.
- `gravgun_overlay.gd`: 락온·래치 고리, 고스트 호(플레이어 기준 상대 궤적), 합성 자석 링, 빔 PNG가 없을 때 1px 대체 선.
- 테스트: `tests/gravgun_beam_test.gd`(헤드리스). 캡처: `tests/gravgun_capture.gd`(GUI, `user://test/gravgun_capture/`).
