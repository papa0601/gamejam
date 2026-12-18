# 검증 파이프라인

## 원본 검증 구조

원본에는 32개 *_smoke.gd, 11개 *_render.gd, 2개 *_property.gd 및 추가 테스트가 있다. 각각 설정/동작 검증, GPU 이미지 검사, 입력 속성 검증의 예제로 사용한다.

source_project 폴더에서 Godot 실행 파일이 PATH에 있을 때 다음 명령을 사용한다. 원본을 먼저 한 번 import해야 UID와 전역 클래스가 등록된다. 원본 프로젝트를 실행하기 전 별도 테스트용 프로젝트명/사용자 데이터 위치를 사용하는 것이 안전하다. 여러 테스트는 `user://`에 임시 파일을 만들며 기존 저장을 공유할 수 있기 때문이다.

```powershell
Set-Location source_project
godot --headless --path . --editor --quit
godot --headless --path . --script res://tests/ui_pixel_scale_smoke.gd
godot --headless --path . --script res://tests/csv_editor_tool_smoke.gd
godot --headless --path . --script res://tests/dialogue_csv_smoke.gd
godot --headless --path . --script res://tests/debug_playtest_smoke.gd
godot --path . --script res://tests/planet_pixels_render.gd
godot --path . --script res://tests/lighting_layers_render.gd
godot --path . --rendering-method gl_compatibility --script res://tests/liquid_progress_render.gd
```

원본 AGENTS.md의 최소 검증은 에디터 헤드리스 import와 약 8초 런타임 스모크다. GPU 테스트는 실제 렌더링 환경이 필요하다. Headless 명령이 성공해도 GPU 결과 검사까지 통과한 것으로 판단하지 않는다.

## 원본에 남은 확인 사항

- `tests/background_pixels_render.gd`는 8px 블록 검사이고 현재 원본 실제 grid는 4px다. 이식 버전에서 grid를 인자로 받고 4px 또는 논리 1px에 맞춰 검사한다.
- 같은 테스트는 `main.get_node("Canvas")`를 사용하지만 현재 UI 경로는 `CanvasLayer/Canvas`다. 다른 메인 씬 의존 테스트도 실제 트리와 경로를 대조한다.
- 같은 테스트는 `/tmp/colorfulness-wide-planet.png`에 저장한다. Windows 파일 경로 대신 테스트 전용 `user://` 경로를 쓴다.
- StarField는 기본 무작위 별 생성이다. 비교용 테스트는 고정 시드나 명시적 fixture를 사용한다.
- 기본 Theme에 연결된 Mona10x12의 import 설정은 AA 및 서브픽셀 해제 상태다. 다른 Mona 파일의 import 설정은 다를 수 있어 폰트 선택 시 각 import를 점검한다.
- 원본 Git 추적 파일에서 통합 CI workflow는 확인되지 않았다. 개별 테스트를 신규 프로젝트에서 공통 실행 스크립트나 CI 단계에 연결한다.

## GPU 검증 구현 패턴

1. SubViewport에 시험할 장면만 인스턴스화한다.
2. 크기와 텍스처 필터를 명시한다. 상태와 시드를 고정하고 프로세스 업데이트를 통제한다.
3. `RenderingServer.frame_post_draw`까지 기다린 뒤 `viewport.get_texture().get_image()`로 이미지 획득.
4. 정수 확대 결과를 논리 픽셀별 블록으로 순회하고 블록의 색상/알파 일치를 검사한다.
5. 외곽선은 변형된 알파 마스크의 상하좌우 이웃을 독립 계산해 기대 마스크와 비교한다. 얼굴·코어 위치와 셸터 통과 높이도 비교한다.
6. 실패한 프레임과 파라미터, 좌표를 출력하고 PNG를 전용 출력 경로에 남긴다.

## 새 게임 검증 매트릭스

| 그룹 | 필수 검사 |
|---|---|
| 픽셀 화면 | 480×270 논리 화면/1920×1080 4배 후보, 정수 확대, 2560×1440 비정수 화면 처리, 카메라 0/45/90/180°, Z 줌 |
| 배경 | 고도/각도 변화, 화면 확장, L3 조도, 별 항적의 픽셀 경계·반복 경계 |
| 스파게티화 | 기본/최대 신장/최대 압축, 수평 휨, 최소 폭, 외곽선 정확히 1 논리 px, 얼굴 좌표 |
| 물리 일치 | 논리 가시 높이 = 쉘터 충돌 높이, 접지와 공중 전환, 발판 질량별 반동과 도약 하한, 0.25초 탄성 |
| 빔 | 락온 유예, 래치 사거리, 에너지 소모/회복, 공중 Catch Brake, 합성 |
| 생태계 | 외곽 유입, 내부 추락, 희박대 스폰 차단, 상층 최소 발판 공급, 장시간 실행 후 발판 수 |
| 데이터 | CSV 파싱, 고유 ID, 수치 범위, 덮어쓰기 및 참조 오류, 고정 시드 재현 |
| UI·광원 | 월드 빔/광원 on/off 시 HUD 픽셀 동일, 레이더 L3 글리치 해소, 한글 획·글자 잘림 |
| 디버그·진행 | 별도 테스트 저장 경로, 목표 구역 이동 및 엔딩 분기, 정상 도메인 명령 경로 |

물리 검증은 고정 시간 간격과 동일한 입력/시드로 실행하고, 정성적 게임 느낌은 실제 창의 플레이테스트로 확인한다.

이번 ZIP 생성에서는 파일 무결성 및 자료 구성 검사를 수행했다. Godot 엔진 및 GPU 테스트의 실행 결과는 포함하지 않는다.