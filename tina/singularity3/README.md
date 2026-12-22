# singularity3 — Fly me from the Singularity (작업 기준 프로젝트)

`tina/singularity2`(병합 빌드)를 그대로 복사해 이어서 작업하는 폴더다. **singularity2는 보존본이라 고치지 않는다.**
Godot 4.7.2, gl_compatibility. 구조 설명은 singularity2와 같고(papa 게임플레이 + `scripts/merge/` 연결 코드 + tina 표현 계층), 아래가 달라진 점이다.

## 2026-12-22 변경

### 남은 개체 노드 병합 (약 1020 → 262 노드)
- 에너지 셀, 펜로즈 잔해, 기록·쉼터·2막 빛무리, 쉼터 터널 조각, 배경 잔해를 SpriteBatch로 옮겼다. 가산 블렌드 빛은 별도 배치(`*GlowBatch`)다.
- **화면 밖 조각은 SpriteBatch가 버린다.** 노드를 합치면 엔진의 노드별 컬링이 사라져, 12-21 병합은 드로우콜이 오히려 늘어 있었다. 새 배치를 만들 때는 계산 전에 `sees()`로 먼저 거른다.
- 일부러 노드로 남긴 것: 출구·실험실 빛, 부스트 잔상, 라벨, Graphics2D(수가 적거나 합치면 그리는 순서가 바뀐다).
- 프레임 시간 중앙값 / 드로우콜(`tests/render_bench.gd`, 개발 PC, 2회):

| 장면 | singularity2 | 12-21 | 12-22 |
|---|---|---|---|
| 타이틀 | 8.7–9.1ms / 157 | 7.8–9.0ms / 159 | 7.3–7.5ms / 145 |
| 비행 | 13.1ms / 126–128 | 12.2–12.5ms / 186–187 | 9.9ms / 66–67 |
| 2막 | 16.8–17.3ms / 147 | 16.2–16.3ms / 227 | 14.6–14.9ms / 152 |

### 픽셀 UI (`scripts/ui/pixel_ui.gd`, PixelUi)
- 버튼·슬라이더·표시등·창 틀을 발판과 같은 재질로 코드에서 그린다. 색은 발판·쉼터 그림에서 뽑은 저채도 색, 주황은 표시등·게이지에만.
- 새 버튼은 `PixelUi.dress_button`, 슬라이더는 `dress_slider`(폭은 8의 배수), 창은 `PixelUi.Hatch`를 쓴다.

### 크레딧 화면 (`scripts/ui/credits_screen.gd`)
- 타이틀의 **크레딧** 버튼(설정 아래)으로 연다. 타이틀 장면을 `gray_blur` 셰이더로 회색으로 흐리게 하고 왼쪽에 이름을 적는다. **메인 화면** 버튼이나 Esc로 돌아간다.

### 웹 빌드 수정
- **화면 채우기**(`FixedWorldDisplay.fill`, 웹만): 브라우저 창에 꽉 차게 비정수 배율로 키우고, `world_fill` 셰이더로 픽셀 굵기를 고르게 한다. 정수 배율이 맞으면 전과 같다. 16:9가 아닌 창의 양옆(위아래) 여백은 남는다.
- **소리**: 웹 기본 재생 방식(Sample)은 실행 중에 만든 버스·효과를 지원하지 않아 무음이었다. `audio/general/default_playback_type.web=0`(Stream)을 유지할 것.
- **소리 끊김**: 스레드 없는 웹 빌드는 게임과 같은 스레드에서 소리를 섞어, 프레임이 버퍼보다 길면 소리가 빈다. `audio/driver/output_latency.web=100`(실제 약 85ms)을 유지하고, 0.9초 이상인 합성음은 `SoundSynth.LONG_TONES`에 넣어 로딩 때 미리 만든다.
- **블랙홀 유입 파티클**은 CPUParticles2D다. GPU 파티클은 웹 첫 실행에서 셰이더 컴파일로 약 4~5초를 더 쓴다.

## 2026-12-21 변경

### 발판 표현 노드 감축 (2900 → 약 990 노드, 월드 자식 2476 → 약 550)
- `scripts/render/sprite_batch.gd` — **SpriteBatch**: 조각 여러 개를 노드 1개의 `_draw`로 그리는 공용 노드.
  매 프레임 `begin() → add(quad, Transform2D, color) → commit()`. 내부 배열은 프레임마다 재사용한다.
- `AssetsData.frame_quad(key, frame, origin)` — `set_sprite_frame`과 같은 영역을 노드 없이 돌려준다(캐시).
- 발판(`GameScene.PlatformArt`): 발판마다 있던 Holder 노드 639개 → `platform_batch` 1개. PlatformArt는 데이터만 갖는다.
  중력장 흔들림은 `PlatformArt.shake`로 준다(`story/quake.gd`).
- 고철 발판(`gimmicks/junk.gd`): 조각마다 있던 Sprite2D 약 1300개 → `junk.batch` 1개.

### 설정창 (`scripts/ui/settings_menu.gd`, SettingsMenu)
- 여는 곳: 타이틀의 **설정** 버튼, 게임 중 **Esc**. 열려 있는 동안 트리를 일시정지한다.
- 항목: 언어(한국어 / English — 누르면 바로 바뀐다), 전체 화면 토글(웹은 브라우저 전체 화면 — 버튼 눌림 중에 요청), 마스터·BGM·SFX 볼륨, 메인 화면(씬 다시 불러 타이틀로), 닫기.
- 정지 구조: `Main.tscn`의 World는 `PROCESS_MODE_ALWAYS`(입력이 SubViewport까지 오게), GameScene은 `PAUSABLE`, SettingsMenu는 `ALWAYS`.
- 타이틀의 "아무 키나 시작"은 `_unhandled_input`으로 옮겼다(설정 버튼 클릭이 시작으로 새지 않게).

### 언어 (`scripts/core/lang.gd`, `scripts/core/language_settings.gd`, `data/i18n/en.json`)
- 코드에 적은 한국어 문구가 곧 번역 키다. 영어는 `data/i18n/en.json`에 `"한국어": "English"`로 적는다. **문구를 고치거나 더하면 en.json도 함께 고친다**(`language_test.gd`가 빠진 것과 남은 것을 잡는다).
- Label·Button에 그대로 넣는 문구는 Godot이 자동으로 번역한다. 값을 끼우는 문장은 `Lang.f("%s 확보", [이름])`, 한 글자씩 찍거나 잘라 쓰는 문구는 `Lang.t(문구)`를 쓴다.
- 영어는 글자 수가 많아 타자 효과와 표시 시간을 `Lang.letter_pace()`로 맞춘다.
- 저장: SaveService.options `language`. 고른 적이 없으면 시스템(웹은 브라우저) 언어가 한국어일 때 한국어, 아니면 영어.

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
- **배포할 때**: 두 프리셋을 내보낸 뒤 `python tools/package_release.py <gamejam_builds>`. 크레딧·글꼴 라이선스(`tools/release/`)를 넣고 `singularity3_windows.zip`, `singularity3_web_upload.zip`(itch.io), `fly-me-from-the-singularity/`(Vercel: 그 폴더에서 `npx vercel --prod`)를 만든다(아래 web_offline 포함).
- **Web으로 내보낼 때마다** `python tools/web_offline.py <웹 빌드 폴더>`를 실행한다. `index.html`을 더블클릭(`file://`)하면 브라우저가 fetch를 막아 "Failed to fetch"가 나는데, 이 후처리를 거치면 그대로 실행된다.
  - `index.offline.js`는 더블클릭 실행용이라 서버 업로드에는 필요 없다. 업로드는 함께 만들어지는 `singularity3_web_upload.zip`을 쓴다.

## 테스트 (헤드리스, `--fixed-fps 60 --path tina/singularity3 -s res://tests/<이름>.gd`)
- `settings_menu_test.gd` — 버스 구조·볼륨 반영·저장, 설정창 열고 닫기·정지·메인 화면 복귀, 발판 배치 노드
- `language_test.gd` — 영어 번역 누락·남는 항목·글꼴, 설정에서 바꾸기와 저장, 2막 문구가 틀에 들어가는지
- `merge_smoke_test.gd`, `chase_trigger_test.gd`, `act2_flow_test.gd`, `reach_test.gd` — 기존 흐름
- `node_census.gd` — 소유자별 노드 수
- `render_bench.gd` — 실제 렌더링 프레임 시간·드로우콜(헤드리스 불가)
- `perf_probe.gd` — 노드 수·프레임 시간
- `capture_settings.gd` — 창 모드 캡처(타이틀·설정창 PNG를 user://에 저장, 헤드리스 불가). 영어 화면은 `capture_english.gd`
