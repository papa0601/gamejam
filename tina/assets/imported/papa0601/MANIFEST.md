# papa0601 에셋 사본 목록 (버티컬 슬라이스 1단계)

2026-12-19 / hl-godot-architect 작성. 근거: ROSTER.md "버티컬 슬라이스 결정"(팀원 동의 받음, 복사해서 사용).
원본 `papa0601/`은 고치지 않았다. 이 폴더는 **추가만** 했다(pixel-artist 소유 경로 `tina/assets/`, 하위 `imported/papa0601/`).
Godot 사본: `tina/singularity/assets/imported/papa0601/` (같은 바이트. `tests/data_asset_sync_test.gd`가 SHA-256 일치를 검사한다).
프레임 배치 근거: `papa0601/src/assets.js`, `src/Player.js`, `src/penrose/BoostFx.js`, `src/penrose/Booster.js`, `src/BackgroundDebris.js`, `asset_test_room/*/manifest.json`.
게임에서 쓰는 프레임 표는 `tina/singularity/data/sprite_sheets.csv`, `sprite_animations.csv`에 있다.

## 제외한 것

- `grapple_*.png` (그래플링 훅) — 슬라이스 제외(오너 결정).
- `researcher_walk.png`, `researcher_jump.png` — 오너 변경(2026-12-19): 주인공 그림은 astronaut_v1.2 팩(64×64 프레임)을 hl-pixel-artist가 `tina/assets/character_astronaut/`로 준비한다. 한 번 복사했다가 지웠다.

## 파일 (`sheet/`)

| 파일 | 원본 경로 | 이미지 크기 | 프레임 크기 | 열×행 | 프레임 수 | 프레임 의미 |
|---|---|---|---|---|---|---|
| `platforms.png` | `papa0601/public/assets/platforms.png` (= `asset_test_room/platform_debris/platform_debris_compact.png`) | 192×72 | 96×24 | 2×3 | 6 | 0 walkway(윗면 32px), 1 shield(32), 2 truss(58), 3 harvester(60), 4 corridor(80), 5 bridge(80). 밟는 면 높이 = 프레임 위에서 2px(PIECE_TOP 2/24) |
| `debris.png` | `papa0601/public/assets/debris.png` (= `asset_test_room/throwable_debris/throwable_debris_compact.png`) | 160×108 | 40×36 | 4×3 | 12 | 0~3 경량 잔해(LIGHT, 무게 1), 4~11 중량 잔해(HEAVY, 무게 1.6). 원점 = 칸 가운데(20,18) |
| `background_debris.png` | `papa0601/public/assets/background_debris.png` (= `asset_test_room/background_debris/background_debris_native.png`) | 320×180 | 80×60 | 4×3 | 12 | 배경 시설 조각. 0 회로기판(+flame_small), 2 전선다발(+electric_spark), 4 굽은 배관(+flame_jet) |
| `background_glass_1.png` | `papa0601/public/assets/background_glass_1.png` | 40×38 | 단일 | 1×1 | 1 | 배경 유리 조각 |
| `background_glass_2.png` | `papa0601/public/assets/background_glass_2.png` | 31×30 | 단일 | 1×1 | 1 | 배경 유리 조각 |
| `background_glass_3.png` | `papa0601/public/assets/background_glass_3.png` | 22×22 | 단일 | 1×1 | 1 | 배경 유리 조각 |
| `micro_debris.png` | `papa0601/public/assets/micro_debris.png` (= `asset_test_room/ambient_effects/micro_debris_sheet.png`) | 64×48 | 16×16 | 4×3 | 12 | 배경 부스러기 12종(painted_chip … foil_strip) |
| `penrose_rings.png` | `papa0601/public/assets/penrose_rings.png` (= `asset_test_room/penrose_rings.png`) | 288×96 | 48×48 | 6×2 | 12 | 0~5 모으기(회전 반복, 초당 8+16×heat 프레임), 6~11 터지기(0.055초/프레임) |
| `penrose_particles.png` | `papa0601/public/assets/penrose_particles.png` (= `asset_test_room/penrose_particles.png`) | 96×48 | 16×16 | 6×3 | 18 | 열: 점, 마름모, 십자 빛, 파편, 긴 꼬리, 부스러기 / 행: 주황, 파랑, 보라. 불꽃용 0,1,2,3,5,6,7,8,12,13,15, 꼬리용 3,4,9,10 |
| `flame_small.png` | `papa0601/public/assets/flame_small.png` (= `asset_test_room/ambient_effects/flame_small_sheet.png`) | 96×16 | 12×16 | 8×1 | 8 | 반복 불꽃, 110ms/프레임, 기준점 (6,14) |
| `flame_jet.png` | `papa0601/public/assets/flame_jet.png` (= `asset_test_room/ambient_effects/flame_jet_sheet.png`) | 192×16 | 24×16 | 8×1 | 8 | 오른쪽 분사, 85ms/프레임, 기준점 (1,8) |
| `electric_spark.png` | `papa0601/public/assets/electric_spark.png` (= `asset_test_room/ambient_effects/electric_spark_sheet.png`) | 128×16 | 16×16 | 8×1 | 8 | 간헐 스파크, 75ms/프레임, 기준점 (8,8) |

## 원본 제작 메타데이터 (`source_manifests/`)

### 슬라이스 발판 매핑과 밟는 면

승인 매핑은 [platform_mapping.json](platform_mapping.json)에 기록했다. 인덱스는 0부터 시작하며 96×24 셀을 왼쪽에서 오른쪽으로, 위에서 아래로 읽는다. 아래 좌표는 논리 픽셀 1:1 배치용이다. x 구간은 시작 열을 포함하고 끝 열을 제외한다. `compact_atlas`의 충돌선과 `PIECE_TOP`을 대조하고, 실제 PNG에서 접촉선의 불투명 픽셀과 한 행 위의 투명을 확인했다.

| 인덱스 | 그림 | 슬라이스 유형 | 셀 안 접촉 (x, y) | 시트 접촉 (x, y) | 폭 |
|---|---|---|---|---|---:|
| 0 | walkway | 미지정 | [32,64), 2 | [32,64), 2 | 32 |
| 1 | shield | `planetesimal` | [32,64), 2 | [128,160), 2 | 32 |
| 2 | truss | `standard_light` | [19,77), 2 | [19,77), 26 | 58 |
| 3 | harvester | `satellite` | [18,78), 2 | [114,174), 26 | 60 |
| 4 | corridor | `standard_medium` | [8,88), 2 | [8,88), 50 | 80 |
| 5 | bridge | `anchor` | [8,88), 2 | [104,184), 50 | 80 |

키 제한 쉘터는 [신규 쉘터 원화](../../shelter/MANIFEST.md)를 사용한다. 펜로즈 줍기 대상은 [신규 경량 잔해](../../penrose_light_debris/MANIFEST.md)를 사용한다.

### 원본 메타데이터 파일

| 파일 | 원본 경로 | 내용 |
|---|---|---|
| `platform_debris.manifest.json` | `papa0601/asset_test_room/platform_debris/manifest.json` | 발판 6조각의 native/compact 크기, 셀 안 충돌 윗면(x_start, x_end, y) |
| `throwable_debris.manifest.json` | `papa0601/asset_test_room/throwable_debris/manifest.json` | 잔해 12개의 이름·크기·원점 |
| `background_debris.manifest.json` | `papa0601/asset_test_room/background_debris/manifest.json` | 배경 조각 12개, 팔레트 |
| `ambient_effects.manifest.json` | `papa0601/asset_test_room/ambient_effects/manifest.json` | 불꽃·스파크 애니 프레임 크기·속도·기준점 |

## pixel-artist에게 넘길 확인 사항

- papa 게임은 이 그림들을 **비정수 배율**로 그린다(발판은 길이에 맞춰 늘림, 효과 `setScale(1.3+1.5×power)`). 원칙 3(믹셀 금지)과 맞지 않으므로 Godot에서는 1:1(정수 배율)로만 쓴다. 다른 크기가 필요하면 새로 그린다.
- 논리 화면 480×270 기준으로 발판(96×24 셀)·배경 조각(80×60)의 상대 크기가 맞는지 스타일 카드에서 정해야 한다(1 월드 단위 = 몇 논리 px인지 미정).
- 원본 고해상도 시트(`*_native.png`, 조각별 PNG)는 `papa0601/asset_test_room/`에 그대로 있다. 필요하면 같은 방식으로 추가 복사한다.
