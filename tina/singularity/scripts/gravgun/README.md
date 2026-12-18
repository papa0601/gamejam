# scripts/gravgun — 담당: hl-gravgun-designer

홀드 빔 중력총 방안 B(원칙 2): 접지 = 반동 0% 지형 편집 / 공중 = 에너지 제한 질량 편향 반동(경량 85:15, 중량 50:50, 고중량·쉘터 10:90). 소프트 락온 + 스티키 유예 0.14s + 테더 래치 1.25x + 궤도 브레이크 + Catch Brake. GDD §5.

## 붙일 곳
- 입력: `beam_repel`(LMB 홀드), `beam_attract`(RMB 홀드). 조준은 마우스 위치(액션 없음). 화면 → 월드 변환은 `%WorldViewport`의 canvas_transform 역변환을 쓴다(WorldView 컨테이너가 입력을 넘겨 줌).
- 대상: `%Platforms` 아래 발판(RigidBody2D)과 그 PlatformTypeDef(`mass_class`). 반동 비율은 `GameData.data.recoil_shares(mass_class)`.
- 접지/공중 판정: `EventBus.player_landed` / `player_airborne` 구독.
- 보낼 신호: `beam_started`, `beam_ended`, `beam_energy_changed`, `beam_lock_changed`, `platforms_fused`(합성 담당이 physics와 정해서 한 쪽만 emit).
- 수치: `data/settings.tres` (BeamSettings, 빔 항목 소유). 질량별 값은 `data/mass_balance.csv`.
- 빔 그림: `tina/assets/vfx/pixel_beam/`(pixel-artist 준비). **라이선스상 공개 저장소 금지** → Godot 사본은 `tina/singularity/assets/vfx/pixel_beam/`에 두고 git에서 무시된다(`.gitignore` 등록됨). 이 경로 밖에 복사하지 말 것.
- 테스트: `tests/gravgun_*_test.gd`.
- 에너지 게이지 UI 연결(키트 `fill_liquid.gdshader`)은 사양이 나오면 godot-architect가 `scripts/ui/`에 붙인다.
