# Horizon Leap 중력총 laser_beam

## 출처와 로컬 설치

- Pixel Beam VFX Pack, © 2026 [mrgolddevk4](https://mrgolddevk4.itch.io). 오너 제공 파일은 `C:\Users\sorae\Downloads\pixel-beam-vfx-pack-beam-pack.zip`, SHA-256 `2ee1355d159f3231ee2da725d56fce42b69f7fb69199b113d55723e44204d5e1`.
- 이 ZIP의 `LICENSE.txt`는 개인·상업 프로젝트 사용과 프로젝트용 변형을 허용한다. 원본과 변형 에셋 파일의 공개 저장소 업로드·공유·재배포는 금지한다. 선택 크레딧은 `VFX by mrgolddevk4`. 동봉 라이선스의 2026-11-21 이전 CC0 다운로드 예외를 이 사본에 적용할 근거는 확인되지 않았다.
- 작업용 원본 경로는 `tina/assets/vfx/pixel_beam/`, Godot 통합 시 로컬 복사 대상은 `tina/singularity/assets/vfx/pixel_beam/`이다. 루트에서 `git check-ignore -v -- tina/assets/vfx/pixel_beam/ tina/singularity/assets/vfx/pixel_beam/`로 양쪽을 확인한다. `git ls-files -- tina/assets/vfx/pixel_beam/ tina/singularity/assets/vfx/pixel_beam/` 출력은 비어 있어야 한다.
- 로컬 ZIP의 `png/`에서 아래 세 파일을 원래 이름으로 **작업용 원본 경로**에 푼다. Godot용 복사는 import 담당자가 로컬에서 수행한다. 팩의 전체 원샷 시트, GIF, 나머지 빔은 필요 없다.

| ZIP 항목 | 시트 크기 | 타임라인 슬롯 |
| --- | --- | --- |
| `png/laser_beam_start_96x96.png` | 576×192 | 7 |
| `png/laser_beam_loop_96x96.png` | 576×576 | 32 |
| `png/laser_beam_end_96x96.png` | 576×192 | 10, 06–09는 투명 종료 홀드 |

예를 들어 Windows PowerShell에서 저장소 루트 기준으로 아래를 실행하면 ZIP의 세 파일만 선택된다.

```powershell
$beamDirs = @('tina/assets/vfx/pixel_beam/', 'tina/singularity/assets/vfx/pixel_beam/')
git check-ignore -v -- $beamDirs
if (@(git check-ignore -- $beamDirs).Count -ne 2 -or @(git ls-files -- $beamDirs).Count -ne 0) {
    throw 'Both beam directories must be ignored and untracked.'
}
Add-Type -AssemblyName System.IO.Compression.FileSystem
$beamZip = [IO.Compression.ZipFile]::OpenRead('C:\Users\sorae\Downloads\pixel-beam-vfx-pack-beam-pack.zip')
try {
    $beamDir = (New-Item -ItemType Directory -Force -Path $beamDirs[0]).FullName
    foreach ($phase in 'start', 'loop', 'end') {
        $beamFile = "laser_beam_${phase}_96x96.png"
        $entry = $beamZip.GetEntry("png/$beamFile")
        if ($null -eq $entry) { throw "Missing $beamFile" }
        [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $beamDir $beamFile))
    }
} finally {
    $beamZip.Dispose()
}
```

## 프레임 확인

- 96×96, 6열, 행 우선, 0부터 센다. 픽셀 분석으로 README의 좌측 발사·우측 명중을 확인했다. start 00은 x18–20, y47–48의 6px 점이고 01–03 발광은 x10–29에 머문다. 04에서 x69까지 몸통이 뻗고, 05–06에 우단 명중 효과가 나타난다. loop는 발사부와 명중부를 유지하며 end 04–05는 x63–72의 우단 파편만 남는다.
- 24fps는 README 권장값이다. 이 속도에서 start 0.292초, loop 1.333초, end 0.417초(마지막 투명 0.167초). 동봉 미리보기의 40ms 슬롯은 25fps에 해당하며 end의 투명 구간은 160ms 단일 GIF 프레임에 합쳐져 있다. 슬라이스 제안은 PNG의 49개 타임라인 슬롯을 24fps로 사용한다. 시트 격자의 나머지 11개 셀은 행 패딩이다.
- 프레임 전체 RGBA 변경 픽셀과 알파 실루엣 변경 픽셀을 비교했다. start06→loop00은 485/304, loop31→loop00은 476/282, loop31→end00은 473/286이다. loop 내부 인접 프레임 RGBA 변화는 182–545px다. loop00→end00은 46/28로 차이가 더 작고 x56 이전은 일치한다. 순환 경계는 소스 애니메이션의 통상 변화 범위에 있지만 픽셀 단위로 일치하지 않는다. 버튼 해제 시 힘은 즉시 끊고, end00 전환의 팝은 현재 재생 위상별로 GPU에서 확인한다.

## 인력·척력 팔레트

[laser_beam.palette.json](laser_beam.palette.json)은 두 모드에 대해 9개 가시 원본 RGB를 모두 매핑한다. RGB만 바꾸고 입력 알파는 바이트 그대로 둔다. 비슷한 원본 RGB는 같은 음영에 연결해 반투명 가장자리와 본체의 색조가 이어지게 했다. 기본색은 인력(RMB) 보라 `#AC78F6`(HSV 265°), 척력(LMB) 황록 `#91CA35`(83°)로 약 178° 떨어져 있다. 어두운 외곽·주색·하이라이트·코어 순으로 상대 휘도가 증가하며, 주색 휘도는 약 0.289와 0.485다. 접지 십자선 및 통과 게이트 시안(프로토타입 `#22D3EE`, 188°), 공중 괄호의 산호·호박 및 초과 게이트 산호(색상 참고 `#FB7185`, 351° / `#FBBF24`, 43°)와 역할을 구분한다. 발사 방향이 같은 팩이므로 모드 색을 접지·공중 상태와 독립적으로 유지하고, 해당 상태는 기존 커서 형태로 표시한다. 배경 합성·색각 차이에서의 식별성은 플레이테스트가 필요하다.

원본 49셀, 451,584px의 RGB와 알파를 집계했다. 가시 27,364px, 가시 RGBA 조합 10개, 가시 알파 55/70/105/125/255 및 투명 0이다. 양 모드를 메모리에서 전수 검증해 모든 가시 픽셀의 LUT 일치, 투명 RGBA 통과, 모든 알파 바이트 보존을 확인했다. Nearest 원시 텍셀에서 비교하며, 텍스처 샘플이 선형화될 경우 LUT도 같은 색공간으로 맞추거나 sRGB 변환 전 원시 값을 읽어야 한다.

## 정수 길이 배치 제안

원본 좌표는 좌상단 기준, 아래 x 구간은 오른쪽 제외다. 발광점 중앙 x19, 두 중심 행 y47/48을 발사부 기준으로 삼고, x76을 명중부의 임시 정렬점으로 둔다. x76은 벤더가 제공한 피벗값이 아니며 명중부 파동에 맞춘 시안이다.

| 용도 | x 구간 | 배치 |
| --- | --- | --- |
| 발사부 | `[0,27)` | x19를 총구에 고정 |
| 반복 몸통 | `[27,56)` | 29 논리 픽셀 타일, 원본 y·두께 유지 |
| 명중부 | `[56,96)` | x76을 대상 접점에 고정 |

- **공간 이음새 측정.** 49슬롯 전체에서 x55→27의 같은 행을 RGBA 및 알파 실루엣으로 비교했다. start04–06·loop00–31·end00–02의 연속 몸통 38셀 모두에서 중심 행 y46–49가 x27–55 전체에 걸쳐 이어지며, 반복 절단면의 교집합은 프레임당 최소 6px이다. 절단면 3,648개 행 비교에서 총 21개 RGBA 차이와 실루엣 5개 차이(한 프레임 최대 2/1)가 있었다. loop만 보면 15/32 프레임은 절단면 RGBA가 동일하다. 후보 `[30,58)`는 같은 기준 44/14로 차이가 더 컸다. 자연 인접 경계인 x26→27과 x55→56은 각각 32/12, 38/14다.
- **길이 계산.** 논리 픽셀 좌표에서 총구↔대상 거리 `D`를 정수 스냅한다. 발사부 오른쪽 8px, 명중부 왼쪽 20px이므로 `D≥28`이면 몸통 길이 `D−28`을 29px 단위로 바둑판식 배치한다. `D=57`에서는 원본 x 배열을 재현한다. 나머지 `r`은 타일의 앞쪽 `k`열과 뒤쪽 `r−k`열로 맞춰 두 캡에 인접한 소스 열을 최대한 유지한다. `k=0..r`을 훑어, 제거한 중간 구간에서 만나는 좌우 열의 실루엣 차이 합을 먼저, RGBA 차이 합을 다음으로 최소화할 수 있다. 38셀에 대해 r=1–28과 온전한 타일 있음·없음을 검사했을 때 최선의 절단도 프레임당 최대 4 실루엣/8 RGBA 행 차이가 있었다. `D=28`에서 캡 직결(x26→56)의 38셀 합은 53/19다.
- **짧은 거리.** `D<28`이면 양쪽 캡을 정수 중간점에서 각각 잘라 겹침을 없애고, 코어가 끊기면 원본 중앙 열을 필요한 빈 열에 반복한다. `D=0`은 발사점 섬광만 표시한다. 얇은 중간 타일을 잘라 붙이면 두께가 달라 보일 수 있으므로 0, 1, 7, 27, 28, 29, 56, 57, 58px를 화면에서 확인한다. 회전은 논리 버퍼 정수 격자에서 샘플링하며 Scale X를 쓰지 않는다.
- **단계별 예외.** start00–03은 총구 플래시만(< x30), start04는 발사 진척에 맞춰 몸통을 정수 열에서 클리핑하며 명중부는 start05부터 대상에 붙인다. end03은 끊긴 잔광이라 몸통 타일을 반복하면 점선이 복제된다. 총구·대상 고정 잔광과 소수 중간 점만 배치한다. end04–05는 대상 잔광만, 06–09는 비가시 종료 홀드다.

길이·위상 배치는 시안이다. hl-gravgun-designer가 홀드/해제·끝점 규칙을 연결하고, hl-spaghetti-shader가 논리 그리드와 LUT 합성을 검증한 뒤, hl-godot-architect가 로컬 import와 GPU 캡처를 확인한다.
