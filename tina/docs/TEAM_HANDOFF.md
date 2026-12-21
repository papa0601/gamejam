# Horizon Leap 팀원 에이전트 인수인계

작업 전 [GDD](GDD.md), [개발 규칙](DEV_RULES.md), [재사용 색인](REUSE_INDEX.md), [역할과 오너 결정](agents/ROSTER.md), [담당 역할 지시서](agents/roles/)를 읽는다. 기획 기준은 GDD다. ROSTER와 Orca 항목 2에는 오너가 이번 버티컬 슬라이스에 승인한 결정과 완료 범위가 있다. 프로젝트 루트는 [tina/singularity](../singularity/)이며, 저장소 루트에서 `git status --short --branch`와 `git diff --cached --name-status`를 확인한다. 공유 작업공간에서 다른 담당자의 변경을 보존한다. 팀원 프로토타입 `papa0601/`과 Colorfulness 이식 키트는 읽기 전용이다. 커밋·푸시는 오너가 요청한 작업에만 수행하고 한국어로 변경·검증·미확인 사항을 보고한다.

## 실행과 입력

Godot 4.7.2 Stable 콘솔 실행 파일을 사용한다. 아래 PowerShell 명령의 `GODOT_CONSOLE`에는 각자의 설치 경로를 지정한다. 별도 지정이 없으면 PATH의 `godot`을 사용한다. 저장소 루트에서 실행하고, 신규 체크아웃에서는 먼저 아래의 우주인·Mona 로컬 설치를 마친다.

```powershell
$godot = if ($env:GODOT_CONSOLE) { $env:GODOT_CONSOLE } else { 'godot' }
& $godot --headless --path tina/singularity --import
& $godot --path tina/singularity
& $godot --path tina/singularity res://scenes/debug/debug.tscn
& $godot --headless --path tina/singularity --quit-after 90
& $godot --headless --path tina/singularity --script res://tests/run_tests.gd
& $godot --headless --path tina/singularity --script res://tests/run_tests.gd -- --filter=physics_platform
```

- 본 씬은 `res://scenes/main.tscn`이다. A/D로 접선 방향으로 이동·조향한다. 접지에서 Space를 누르면 웅크리고 떼면 점프한다. 줍기 범위에 들어온 잔해를 소지하면 공중 Space로 잔해를 소비해 추진한다. 작용권 안에서는 펜로즈 강화가 적용된다.
- 마우스로 조준하고 LMB 홀드로 밀기, RMB 홀드로 당기기, R로 재시작한다. 시야는 고도와 속도에 따라 자동으로 바뀐다. 착지하면 빔 에너지가 즉시 찬다.
- 디버그 씬은 F2로 위치 순환, PageUp/PageDown으로 반경 조절, `[`/`]`로 각도 조절, F1로 정보 표시, F3으로 월드 정지, L로 로그, F9로 디버그 저장 삭제, F4로 튜토리얼 건너뛰기(튜토리얼 발판을 삼키고 바로 자유 시점), F6으로 BGM DSP 켜기·끄기, F7로 DSP 강함·극한 전환을 지원한다. `1/2/3/4`는 엔딩 명령을 직접 호출한다. **엔딩 위치 판정 재현은** F2와 좌표 조절로 도착 범위에 들어가 확인한다. L2·L4·L5·L3 중심은 r=R_TARGET(데이터 값, 현재 10000; `endings.csv`의 r_offset 0), θ=0°/+60°/−60°/180°이며 도달 경계는 중심에서 거리 140이다. 일반 저장은 `user://save/progress.json`, 디버그 저장은 `user://debug/progress.json`이다. 같은 디버그 씬을 새 프로세스로 열어 엔딩 ID 로드를 확인한다.

GPU를 확인할 때는 창 모드를 사용한다. 테스트별 결과와 캡처를 함께 확인한다. 러너 종료 코드는 0(통과), 1(실패), 2(개별 테스트 300초 초과)다.

```powershell
& $godot --path tina/singularity --script res://tests/run_tests.gd -- --filter=render_
& $godot --path tina/singularity --script res://tests/run_tests.gd -- --filter=ui_
& $godot --path tina/singularity --script res://tests/capture_main_scene.gd
& $godot --path tina/singularity --script res://tests/gravgun_capture.gd
```

캡처는 각각 `user://test_output/main_capture/`, `user://test/gravgun_capture/`에 기록한다. 콘솔 출력에서 로컬 경로를 확인한다. GPU 테스트는 [테스트 안내](../singularity/tests/README.md), 렌더 계약은 [렌더 안내](../singularity/scripts/render/README.md)를 참고한다.

## 유지할 동작

1. 스파게티화는 플레이어 전용이다. 발판은 강체다.
2. 중력총 방안 B를 유지한다. 접지는 반동 0% 지형 편집이다. 공중은 에너지 제한과 질량별 발판 대 플레이어 반동 85:15, 50:50, 10:90을 적용한다. 빔 모드는 실제 지지를 기준으로 전환하며 코요테 점프 유예와 독립이다.
3. 믹셀을 금지한다. Nearest, 저해상도 버퍼, 그리드 스냅과 후처리 1 논리 px 외곽선을 유지한다. 물리 쉘터 판정 높이를 최종 캐릭터 표시 높이와 맞춘다.
4. 생태계는 외곽 유입과 내부 추락으로 유지한다. 잔해를 제자리에서 되살리지 않는다.

오너는 Godot, 4종 엔딩, 펜로즈 줍기 후 공중 Space, 저고도 시야 수축, 팀원 펜로즈 코드와 발판 그림의 승인 사본 사용을 정했다. 이번 슬라이스에는 GDD의 E/Shift 투하, papa 그래플링 훅과 연구원 그림을 적용하지 않는다. 리더가 확정한 런타임 환산은 0.625 논리 px/GDD 단위다. 60Hz 물리와 240×135 / 480×270 / 960×540 월드 버퍼 및 별도 HUD를 사용한다. 카메라 자체 줌은 1이다.

## 검증 기준선과 다음 작업

Orca 항목 2 **Godot 버티컬 슬라이스: 두 프로토타입 통합**의 최종 플레이테스트 보고서와 재감사 결과를 기준으로 한다. 완료 기준은 본 씬 실행과 정상 이동·도약·발판 상호작용·중력총·재시작이며, 네 엔딩 트리거와 저장 검증에 디버그 위치 진입을 인정했다.

- **플레이 가능 통과.** 실제 Windows 키·마우스로 펜로즈, 점프 반동, 접지·공중 홀드 빔, 강착, 착지 HUD 완충, Z 줌을 관찰했다. 수정본에서 실제 R 재시작 3회와 지지 이탈 직후 공중 빔을 확인했다.
- **초기 빌드 정상 출발 L4.** 위치 이동 없이 r=2782.34, θ=+60.38°에서 L4가 발동했다. **수정본 디버그 위치 검증**에서는 L2·L4·L5·L3 모두 본 씬 위치 트리거와 HUD 표시를 확인했고 새 프로세스에서 네 엔딩 ID가 각각 한 번 로드됐다.
- 최종 작업 트리의 본 씬 90프레임, R 9검사, GPU 캡처 2건이 통과했다. 전체 헤드리스는 **18 통과 / 1 실패 / GPU 전용 4 제외**다. `physics_platform_test.gd`에서 132검사 중 하나가 실패했다. 시드 47, r=2600, θ=0의 상층 앵커에서 첫 공급 발판은 생성됐으나 일반 완충 점프로 착지하지 못했다. 기본 플레이 시드는 `20261219`다.
- 특수 시작 배치는 두 고중량 앵커 사이에 중량 발판을 처음부터 겹쳐 놓는다. 초기 중첩 약 18.02px가 분리 후에도 남았다. 정상 입력으로 같은 상태에 진입하는 경로는 미확인이다.
- 정상 출발 L2·L5·L3 완주, L3 암흑대 전체 횡단, 다른 시드의 장시간 소프트락은 미확인이다. r=2600 고정 관측창의 최장 공백은 10.38초였다.

**첫 과제는 시드 47 착지 재현과 상층 공급 조정이다.** physics-engineer는 실제 충전·체공 시간과 지지 발판의 상대 공전을 확인한 뒤 같은 착지 검사를 다시 돌린다. 희박대 차단과 발판 수 340 상한을 유지한다. 특수 중첩과 실플레이 진입 가능성을 확인한 뒤 playtester가 정상 엔딩 경로와 장시간 소프트락을 기록하고 rules-guardian이 GDD 경계를 재검토한다.

| 담당 | 소유 경로 및 인계 |
|---|---|
| godot-architect | `project.godot`, 메인·디버그 씬, `scripts/{core,data,ui}/`, `data/`, `assets/` import, 테스트 러너 |
| physics-engineer | `scripts/{physics,camera}/`, `tests/physics_*` 및 쉘터 충돌·상층 공급 |
| gravgun-designer | `scripts/gravgun/`, `tests/gravgun_*` 및 빔 조작 사양 |
| spaghetti-shader | `{shaders,scripts/render,scenes/render}/`, `tests/render_*` 및 쉘터 외곽선·캐릭터 높이 GPU 대조 |
| pixel-artist | `tina/assets/` 원화·좌표·시트. Godot 설치와 동기화는 architect와 협의 |
| playtester / rules-guardian | 읽기·실행·감사·보고. 변경은 해당 소유자에 인계 |

표의 게임 경로는 `tina/singularity/` 기준이다. 생태계 전담, 내러티브, 오디오는 ROSTER의 보류 상태와 리더 배정을 확인한다.

## 에셋 출처와 로컬 설치

- 발판·배경·펜로즈 효과는 팀원 동의를 받은 [papa 사본](../assets/imported/papa0601/MANIFEST.md)과 매핑을 사용한다. 새 [쉘터](../assets/shelter/MANIFEST.md)·[경량 잔해](../assets/penrose_light_debris/MANIFEST.md)는 팀 제작 원고·PNG·JSON과 Godot 사본을 둔다. [스타일 카드](../assets/STYLE.md), `data/credits.csv`, `data/sprite_sheets.csv`를 함께 본다.
- 우주인 팩 v1.2의 동봉 안내에는 개인·상업·잼 사용 허용이 기록돼 있다. [우주인 매니페스트](../assets/character_astronaut/MANIFEST.md)와 크레딧을 보존한다. 공개 저장소 재배포 근거를 확인할 수 없어 팩 사본, PNG와 픽셀 원고, 전용 차징·착지, 마스크·레이어, 대응 PNG import 파일을 공개본에서 제외한다. 파일명·좌표를 담은 JSON은 설치와 검증에 쓴다. 공개 체크아웃에서 해당 PNG가 없으면 현재 데이터 검사가 누락을 보고하며 우주인 시각 검증을 재현할 수 없다.
- [Mona10x12](../singularity/assets/fonts/README.md)는 Colorfulness 이식 키트의 바이트 동일 사본이다. 현 기록에는 재배포 권한이 없어 키트의 Mona TTF 전종과 게임 사본을 공개본에서 제외한다. 테마가 폰트를 직접 참조하므로 정확한 UI 재현 전에 파일을 로컬에 설치한다. 키트의 Pixel Planet Generator는 동봉 MIT 라이선스와 출처를 유지한다.
- 픽셀 제작 도구와 동봉 라이선스는 유지한다. pixel-art 스킬의 Eastward 스타일 자료는 동봉 MIT의 적용 대상에서 제외되므로 공개본에서 뺐다. 필요한 팀원은 해당 권한이 있는 스킬 원본을 로컬에서 사용한다.
- 위 두 에셋은 오너가 이미 보유한 권한 있는 팀 작업 사본에서 **동일 상대 경로**로 로컬 복사한다. `tina/assets/character_astronaut/`의 `source/`, `frames/`, `single/`, `sheet/`, `masks/`, `layers/`와 `tina/singularity/assets/imported/character_astronaut/`의 다섯 시트·마스크·레이어를 복원한다. 팩 ZIP만 있으면 매니페스트의 SHA-256과 64×64 셀·행 우선 순서를 확인해 대기·이동·점프 시트를 재팩할 수 있다. 전용 차징·착지와 마스크·레이어는 팀 작업 사본을 사용한다. Mona는 권한 있는 키트의 `source_project/04 font/01 Main/Mona10x12.ttf`를 `tina/singularity/assets/fonts/Mona10x12.ttf`에 복사한다. 해당 폰트와 시트가 준비되면 `--import`, `--filter=data_asset_sync`, `--filter=core_main_scene`를 실행한다. Godot이 프로젝트 설정대로 import 메타데이터를 생성한다.
- [Pixel Beam VFX Pack 설치 기록](../assets/vfx/laser_beam.MANIFEST.md)을 따라 개인이 사용 권한을 가진 ZIP의 `png/laser_beam_{start,loop,end}_96x96.png` 세 개를 `tina/assets/vfx/pixel_beam/`에 푼다. Godot 사본은 아래처럼 설치하고 다시 import한다. 팩의 원본·변형 PNG, ZIP, 로컬 import 사본은 공개 업로드와 재배포에서 제외한다. 팔레트 JSON과 렌더 코드는 팀의 통합 자료다.

```powershell
$beamSource = 'tina/assets/vfx/pixel_beam'
$beamTarget = 'tina/singularity/assets/vfx/pixel_beam'
git check-ignore -v -- "$beamSource/" "$beamTarget/"
New-Item -ItemType Directory -Force -Path $beamTarget | Out-Null
foreach ($phase in 'start', 'loop', 'end') {
    Copy-Item -LiteralPath "$beamSource/laser_beam_${phase}_96x96.png" -Destination $beamTarget
}
Copy-Item -LiteralPath 'tina/assets/vfx/laser_beam.palette.json' -Destination $beamTarget
& $godot --headless --path tina/singularity --import
```

빔 파일이 없으면 애니메이션 빔만 생략된다. 락온 중에는 정수 픽셀 직선(인력 시안, 척력 산호)이 보이며 락 링·고스트 호·커서와 물리·에너지는 그대로 동작한다. 팩을 넣으면 런타임에서 인력 보라·척력 황록으로 팔레트를 바꾼다. 두 상태는 GPU `render_slice`와 `render_gravgun`으로 비교한다.

공유 커밋에는 게임 코드, 데이터, 씬, 테스트 소스, 승인 에셋과 제작 메타데이터를 넣는다. 로컬 사용권 확인 대상, `.godot/`, 내보낸 빌드, 임시 프로브, 로그·캡처·저장 파일, 비밀은 제외한다.
