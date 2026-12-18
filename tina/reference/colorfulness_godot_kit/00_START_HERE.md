# Colorfulness → 블랙홀 극좌표 등반 게임 이식 키트

2026-12-18 / 원본 Godot 4.7 프로젝트를 기준으로 만든 자료 묶음.

## 구성

- `01_ASSET_INDEX.md` — 가져올 파일, 의존성, 수정 범위
- `02_MIGRATION_GUIDE.md` — 신규 Godot 프로젝트의 그래픽·물리·데이터 연결 순서
- `03_VALIDATION_PIPELINE.md` — 기존 테스트 실행 방법, 이식 후 검사 항목, 기존 테스트의 문제점
- `04_DEVELOPMENT_RULES.md` — 신규 프로젝트 AGENTS.md 작성에 사용할 픽셀·데이터·검증 규칙 초안
- `05_GAME_BRIEF.txt` — 사용자 제공 신규 게임 기획 원문
- `06_SOURCE_MANIFEST.csv` — 원본 파일 경로, 크기, SHA-256, 용도
- `source_project/` — 기존 Colorfulness 소스 스냅샷. Godot 씬과 렌더링 테스트의 참조를 추적하고 재현할 수 있도록 기존 프로젝트 경로와 종속 파일을 보존했다.

원본 Git 커밋은 `bd17bbe0157a09cf9fdb6561ce60a8a8e868f013`이다. 추적 파일만 수집했으며 작업 중 생성된 캐시, 사용자 저장 파일, 임시 파일과 .git 이력은 제외했다.

새 프로젝트에는 01_ASSET_INDEX의 우선순위 높은 파일부터 선택적으로 복사한다. `source_project/project.godot` 전체에는 Colorfulness 전용 입력·플러그인·씬 설정이 있으므로 필요한 설정만 가져온다. 별도의 신규 게임용 실행 프로젝트는 아직 작성하지 않았다. 첨부 기획에 언급된 HTML 프로토타입 두 파일의 실제 본문은 제공되지 않아 포함하지 않았다.

이 묶음은 정적 분석 결과를 담은 이식 자료다. Godot 실행 및 GPU 검증은 완료되지 않았으며, 기존 검증 코드의 불일치 사항은 03 문서에 기록했다.