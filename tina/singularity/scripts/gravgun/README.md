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

## 2차 개정 (GDD §9-4·§9-6, 2026-12-19)

### 커서 원형 게이지 (`gravgun_gauge_spec.gd`, 픽셀 구현 = hl-spaghetti-shader)
HUD의 막대 게이지(%BeamEnergyBar·%BeamEnergyLabel)를 대체한다. 막대 제거는 hl-godot-architect 몫.
- **상태 출처:** `GravityGun.gauge_state()` → `{ratio, palette, color, warn_on, flash, flash_hold}`. 셰이더는 이 값만 읽는다.
- **크기:** HUD 논리 px(480×270 기준, 줌 등급과 무관하게 화면에서 같은 크기). 커서 픽셀 중심에서 거리 d가 10 ≤ d < 12인 링(안쪽 반경 10, 두께 2). 링 안·밖 경계에 1 논리 px 외곽선 (OUTLINE, 어두운 남색 85%). Nearest, 정수 격자 스냅, 믹셀 금지(원칙 3). 십자선(3~7 px)·괄호(최대 8 px)는 링 안쪽에 그대로 둔다.
- **채움:** 12시에서 시계 방향. 픽셀 각도 < ratio × 360°면 켬(`is_lit`). ratio = energy / energy_max를 **보간 없이** 그대로 쓴다(게이지 = 실제 에너지).
- **색:** 접지 시안 `#22d3ee`(빔 중에도 시안) / 공중 산호 `#fb7185` / 공중 빔 소모 중 호박 `#fbbf24` / 빈 구간 회청 35% 알파.
- **경고:** 공중이고 ratio < 0.25면 palette = WARN `#f43f5e`. 켜진 구간을 6 Hz로 WARN ↔ 빈 구간 색 깜빡임(`warn_on`, raw 시간). 접지에서는 경고하지 않는다(즉시 회복 중).
- **과열:** palette = OVERHEAT. 켜진 구간 산호, 빈 구간은 2×2 체커보드(빈 구간 색 / 산호 35%).
- **착지 즉시 회복:** 에너지는 그 스텝에 가득. 표시만 0.18초: 처음 0.06초(`flash_hold`)는 링 전체 흰색 `#f8fafc`, 이후 링 바깥 1 px에 흰 고리(알파 = `flash`, 1 → 0). 이미 가득이면 생략.
- **셰이더 uniform 제안:** `u_ratio`, `u_color`, `u_track`, `u_warn_on`, `u_overheat`, `u_flash`, `u_flash_hold`, `u_inner_radius`(10), `u_thickness`(2). 링 크기는 `GravgunGaugeSpec` 상수를 그대로 넘긴다.
- **현재 상태:** 커서 아크는 아직 `scripts/render/gravgun_pixel_draw.gd`의 월드 버퍼 반경 9 링(모드 색)이다. 셰이더 구현이 들어오면 이 사양으로 교체한다.

### 효과음 (`gravgun_audio.gd`, `GravgunAudio`)
- 소리는 이것 하나: 단일 루프 신스(AudioStreamGenerator 22050 Hz). 톱니파 + 한 옥타브 아래 사인 → 2극 로우패스. 기준 92 Hz, 컷오프 900 Hz.
- 밀기(LMB): 피치 1.20x, 컷오프 2400 Hz / 당기기(RMB): 피치 0.85x, 컷오프 520 Hz. 모드 전환은 0.05초 글라이드. 공중 빔은 잔량에 따라 컷오프 × 0.6~1.0.
- 공중 잔량 < 25%: LFO 9 Hz(트레몰로 깊이 0.55, 비브라토 ±3%).
- 상태: IDLE → PLAYING(어택 0.03초) → RELEASING(0.12초) → IDLE(stop). 빔이 끝나면(`is_beaming()` false) 감쇠, 다시 잡으면 이어서 재생.
- GravityGun 자식 노드. raw delta(`_process`)로만 움직인다(§9-3). 버스 `Gravgun`(AudioManager가 생성, 없으면 Master). BGM 덕킹은 AudioManager가 `beam_started`/`beam_ended`를 구독해 처리한다.
- 테스트: `tests/gravgun_feedback_test.gd`.
