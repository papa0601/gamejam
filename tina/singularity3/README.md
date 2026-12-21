# singularity3 — Fly me from the Singularity (작업 기준 프로젝트)

`tina/singularity2`(병합 빌드)를 그대로 복사해 이어서 작업하는 폴더다. **singularity2는 보존본이라 고치지 않는다.**
Godot 4.7.2, gl_compatibility. 구조 설명은 singularity2와 같고(papa 게임플레이 + `scripts/merge/` 연결 코드 + tina 표현 계층), 아래가 달라진 점이다.

## 2026-12-21 변경

### 발판 표현 노드 감축 (2900 → 약 990 노드, 월드 자식 2476 → 약 550)
- `scripts/render/sprite_batch.gd` — **SpriteBatch**: 조각 여러 개를 노드 1개의 `_draw`로 그리는 공용 노드.
  매 프레임 `begin() → add(quad, Transform2D, color) → commit()`. 내부 배열은 프레임마다 재사용한다.
- `AssetsData.frame_quad(key, frame, origin)` — `set_sprite_frame`과 같은 영역을 노드 없이 돌려준다(캐시).
- 발판(`GameScene.PlatformArt`): 발판마다 있던 Holder 노드 639개 → `platform_batch` 1개. PlatformArt는 데이터만 갖는다.
  중력장 흔들림은 `PlatformArt.shake`로 준다(`story/quake.gd`).
- 고철 발판(`gimmicks/junk.gd`): 조각마다 있던 Sprite2D 약 1300개 → `junk.batch` 1개.
- 다음 후보(아직 노드): 에너지 셀(`gimmicks/cells.gd`), 펜로즈 잔해(`penrose/booster.gd`)의 glow·chunk 스프라이트. 같은 방식으로 SpriteBatch에 옮길 수 있다(glow는 가산 블렌드라 별도 배치 노드 + add_material 필요).

### 설정창 (`scripts/ui/settings_menu.gd`, SettingsMenu)
- 여는 곳: 타이틀의 **설정** 버튼, 게임 중 **Esc**. 열려 있는 동안 트리를 일시정지한다.
- 항목: 전체 화면 토글(웹은 브라우저 전체 화면 — 버튼 눌림 중에 요청), 마스터·BGM·SFX 볼륨, 메인 화면(씬 다시 불러 타이틀로), 닫기.
- 정지 구조: `Main.tscn`의 World는 `PROCESS_MODE_ALWAYS`(입력이 SubViewport까지 오게), GameScene은 `PAUSABLE`, SettingsMenu는 `ALWAYS`.
- 타이틀의 "아무 키나 시작"은 `_unhandled_input`으로 옮겼다(설정 버튼 클릭이 시작으로 새지 않게).

### 오디오 볼륨 구조 (`scripts/core/audio_settings.gd`, 오토로드 AudioSettings)
사용자 볼륨 단과 연출(DSP) 단을 나눴다. 사용자 볼륨은 카테고리 버스에만 건다.
```
Master  ← master_volume
├ Music   ← music_volume   ← WorldMix ← BGM(필터·덕킹·암전) / Ambience(드론)
└ Effects ← sfx_volume     ← Sfx(효과음 WAV) / Gravgun / papa SoundSynth 합성음 / 앰비언스 심장 소리
```
- AudioManager는 더 이상 사용자 볼륨을 걸지 않고 연출 버스를 0 dB로 둔다.
- 저장: SaveService.options(`master_volume`, `music_volume`, `sfx_volume`).
- 이전에는 papa 합성음·앰비언스가 Master로 바로 나가 SFX/BGM 볼륨이 닿지 않았다.

## 빌드
- Windows: `gamejam_builds/singularity3/FlyMeFromTheSingularity.exe` (프리셋 "Windows Desktop")
- Web: `gamejam_builds/singularity3_web/index.html` (프리셋 "Web", 스레드 없음 → itch.io 등에서 COOP/COEP 헤더 불필요)

## 테스트 (헤드리스, `--fixed-fps 60 --path tina/singularity3 -s res://tests/<이름>.gd`)
- `settings_menu_test.gd` — 버스 구조·볼륨 반영·저장, 설정창 열고 닫기·정지·메인 화면 복귀, 발판 배치 노드
- `merge_smoke_test.gd`, `chase_trigger_test.gd`, `act2_flow_test.gd`, `reach_test.gd` — 기존 흐름
- `perf_probe.gd` — 노드 수·프레임 시간
- `capture_settings.gd` — 창 모드 캡처(타이틀·설정창 PNG를 user://에 저장, 헤드리스 불가)
