# 액체 진행 바 편집

## Godot에서 바 선택

`00 scene/main.tscn`을 열고 다음 노드를 선택한다.

- 응집도: `CanvasLayer/Canvas/CohesionBar/ProgressBar`
- 정수 추출: `CanvasLayer/Canvas/CohesionBar/CollectionBar`

두 노드 모두 ProgressBar다. 기존 상태 신호와 진행률 계산은 유지된다.
에디터에서는 게임 진행 코드를 실행하지 않고 Inspector의 **액체 UI 미리보기 → Editor Preview Ratio** 값(0~1)으로 채운다.
실행 중에는 이 미리보기 값을 무시하고 실제 응집도·타이머 진행률을 사용한다.

## 외형 수정

Inspector에서 **CanvasItem → Material**을 펼치고 **Shader Parameters**를 수정한다.
파일시스템에서 다음 Resource를 직접 선택해 수정해도 된다.

- 응집도: `05 components/UI/materials/cohesion_liquid.tres`
- 정수 추출: `05 components/UI/materials/essence_collection_liquid.tres`

| 항목 | 의미 |
|---|---|
| frontFillInnerColour | 액체 중앙 색 |
| frontFillOuterColour | 액체 가장자리 색 |
| backFillColour | 뒤쪽 파도 색 |
| ringColour | 용기 테두리 색 |
| glassColour | 빈 영역의 유리 색과 알파(A). 0은 투명, 1은 불투명이며 액체·테두리·발광에는 영향 없음 |
| fresnelColour | 채워진 영역의 발광 색 |
| glow_energy | 발광 강도, 0이면 끔 |
| glow_range | 용기 바깥 발광 범위, 기본 16px, 4px 단위 |
| light_gradient | 발광 분포 텍스처 |
| animation_speed | 파도 속도, 0이면 정지 |
| wave_amplitude | 파도 높이, 4px 단위 |
| ringWidth | 테두리 두께, 4px 단위 |
| corner_radius | 모서리 둥글기, 4px 단위 |
| fillcolour | 전체 색조 및 불투명도 |

**control_size와 fill_per는 자동 동기화 값이다.** 크기는 노드의 Layout에서, 미리보기는 Editor Preview Ratio에서 수정한다.
픽셀 크기는 셰이더 내부에 4로 고정해 외형 수정으로 격자 규칙이 깨지지 않도록 한다.
발광은 채워진 부분과 그 주변에 색을 합성하는 효과이며 외부 PointLight에 영향을 받지 않는다.
다른 노드를 실제 조명으로 비추지는 않는다. glow_range는 그리기 영역만 확장하고 배치·클릭 영역은 바꾸지 않는다.
부모의 Clip Contents를 켜면 바깥 발광이 잘릴 수 있다.
corner_radius 기본값은 응집도 40px, 정수 추출 24px이다. 최대 유효 반경은 짧은 변의 절반이다.

재질은 두 파일로 분리되어 한쪽 색상을 바꿔도 다른 쪽은 바뀌지 않는다.
Local To Scene은 끈 상태로 유지한다. 에디터에서는 파일 원본을 사용하고, 실행할 때만 스크립트가 복제한다.
이전 재질 사본을 열어둔 에디터는 main 씬을 한 번 닫았다 다시 열어 확인한다.
경로의 UI 대소문자를 정확히 유지한다. 다른 대소문자로 로드하면 원본 수정이 반영되지 않는 별도 참조가 생길 수 있다.
두 재질은 같은 light_gradient Resource를 참조한다. 한쪽의 그라데이션만 수정하려면
먼저 해당 텍스처를 Make Unique 또는 별도 파일로 저장한 후 편집한다.
변경 후 재질 Resource와 main 씬을 저장한다. 실행 중 Remote Inspector 변경은 편집 원본에 저장되지 않는다.

## 위치·크기 수정

Layout의 오프셋을 4의 배수로 수정한다. Scale은 (1,1), Rotation은 0을 유지한다.
현재 응집도는 104×256, 정수 추출은 60×100이며 둘 다 Bottom to Top이다.
Font/Theme의 Fill StyleBox는 비어 있고 Background는 전체 사각형을 그리는 흰색 StyleBoxFlat이다.
이 스타일은 셰이더 그리기 영역이므로 기존 ProgressBar의 fill 스타일로 되돌리지 않는다.
Show Percentage는 끈 상태를 유지한다. 텍스트는 기존 라벨을 이용한다.

에디터 화면을 100% 또는 정수 배율로 확인한다. 임의 축소 미리보기는 픽셀 시인성 판단에 사용하지 않는다.

## 관련 구현과 검증

- `fill_liquid.gdshader`: 픽셀 표현, 파도, 채움 영역과 발광
- `01 script/UI/liquid_progress_bar.gd`: 재질의 크기·진행률 연결 및 에디터 미리보기
- 기존 cohesion_bar/essence_collect_bar: 게임 상태에 따른 진행률 계산

`godot --path . --rendering-method gl_compatibility --script tests/liquid_progress_render.gd`로
0/50/100% 상태, 4px 블록, 독립 재질과 세로 진행을 검증한다.
`godot --headless --path . --editor --script tests/liquid_editor_smoke.gd`로
편집 원본 연결, 파라미터 변경, 크기·미리보기 동기화와 재질 교체를 검증한다.
