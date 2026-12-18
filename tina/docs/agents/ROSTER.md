# Horizon Leap 역할 봇 명부 (ROSTER)

관리: horizon-lead. 실제 존재 여부는 `orca bot list`가 기준이다. 이 표와 다르면 실제 목록이 맞다.
최종 갱신: 2026-12-19

## 명부

| 봇 | 한 줄 역할 | GDD 섹션 | 소유 경로 | 상태 | 날짜 |
|---|---|---|---|---|---|
| horizon-lead | 리더. 역할 봇 설계·명부·작업 배정 | 전체 | `tina/docs/agents/`, `tina/docs/DEV_RULES.md`, `tina/docs/REUSE_INDEX.md` | 생성됨 | 2026-12-18 |
| hl-godot-architect | Godot 프로젝트 뼈대, 표시 설정, 데이터·저장·디버그·테스트 러너, 키트 이식 | §1, §3, §5 입력, §8-1 | `tina/singularity/` 중 project.godot, scenes/, scripts/{core,data,ui}/, data/, addons/, tests/, assets/ | 제안됨 | 2026-12-19 |
| hl-physics-engineer | 극좌표 물리 루프, 중력·공전·추락, 점프 보정, 쉘터 판정, 카메라 | §3, §4 | `tina/singularity/scripts/{physics,camera}/`, `tests/physics_*` | 제안됨 | 2026-12-19 |
| hl-gravgun-designer | 홀드 빔 중력총 방안 B, 락온·래치·브레이크, 에너지 | §5 | `tina/singularity/scripts/gravgun/`, `tests/gravgun_*` | 제안됨 | 2026-12-19 |
| hl-spaghetti-shader | 오프스크린 버퍼, 그리드 스냅 왜곡, 1px 외곽선, 배경·커서 셰이더 | §3 배경, §4, §7 | `tina/singularity/{shaders,scripts/render,scenes/render}/`, `tests/render_*` | 제안됨 | 2026-12-19 |
| hl-pixel-artist | 외곽선 분리형 캐릭터·표정, 플랫폼 6종, 랜드마크 에셋 (pixel-art, sprite-sheet-packer 스킬) | §6, §7, §8-3 | `tina/assets/` | 제안됨 | 2026-12-19 |
| hl-rules-guardian | 읽기 전용 감사. 원칙·수치·DEV_RULES 위반을 파일:라인으로 보고 | §1 | 없음(수정 금지) | 제안됨 | 2026-12-19 |
| hl-playtester | 프로토타입 실행, 수치·체감 보고 | 전체 | 없음(수정 금지) | 제안됨 | 2026-12-19 |
| hl-level-ecologist | 스폰 테이블, 구역 밀도, 희박대·암흑 지대, 소프트락 검증 | §3, §4 밀도, §6 | `tina/singularity/data/spawn_*` | 보류(2차) | 2026-12-19 |
| hl-narrative-director | 세계관, 엔딩 대본, 통신 로그 부표, 레이더 연출 | §2 | `tina/singularity/data/communication_logs.csv` 텍스트 | 보류(2차) | 2026-12-19 |
| hl-audio-ui | 커서·빔 험·현악기 톤, 앰비언스, 레이더·로그 UI, 엔딩 시퀀스 | §5 피드백, §8-4 | 추후 | 보류(2차) | 2026-12-19 |
| hl-engine-porter | (폐기) Unity/Godot 비교 보고 | §8-1 | — | 폐기: 엔진 Godot 4 확정, hl-godot-architect가 대체 | 2026-12-19 |

역할 지시서: `tina/docs/agents/roles/hl-*.md`

### 편성 근거 (기본안 대비 변경)

- **hl-godot-architect 추가, hl-engine-porter 보류:** 오너가 Colorfulness Godot 4.7 이식 키트를 제공(2026-12-19). 비교 보고서보다 프로젝트 뼈대·데이터 파이프라인·검증 러너를 책임질 봇이 먼저 필요하다.
- **hl-spaghetti-shader 1차로 앞당김:** 키트의 성운·별·게이지 셰이더를 바로 재사용할 수 있고, 원칙 3(믹셀 금지)이 모든 에셋 규격의 전제다.
- **hl-pixel-artist 1차 포함:** 오너 지시(2026-12-19). pixel-art, sprite-sheet-packer 스킬을 `.agents/skills/`, `.claude/skills/`에 설치함.

## 작업 라우팅

| 요청 | 담당 |
|---|---|
| 프로젝트 설정, 해상도, 입력 Map, 씬 구조, 저장, 디버그 씬, CSV·Resource 스키마, 테스트 러너, 키트 파일 이식 | hl-godot-architect |
| 중력, 공전, 발판 추락·유입, 점프·반동·보정, 쉘터 판정, 펜로즈 도약 물리, 카메라 | hl-physics-engineer |
| 중력총 동작·수치, 락온, 에너지 게이지 사양, 커서 피드백 사양 | hl-gravgun-designer |
| 캐릭터 왜곡·외곽선, 셰이더, 배경 렌더링, 쉘터 게이트 색 | hl-spaghetti-shader |
| 스프라이트·시트·팔레트·스타일 카드 | hl-pixel-artist |
| "이 변경이 원칙·GDD에 맞나?" | hl-rules-guardian |
| "실제로 해 보면 어떤가?" | hl-playtester |
| 스폰 밀도, 세계관 텍스트, 사운드 | 2차 봇 생성 전까지 horizon-lead가 오너에게 보고 |

## 인수인계 순서

1. 기반: hl-godot-architect (프로젝트 뼈대·데이터 스키마·키트 이식)
2. 코어: hl-physics-engineer → hl-gravgun-designer
3. 렌더링·에셋: hl-pixel-artist(스타일 카드·베이스 바디) ↔ hl-spaghetti-shader(버퍼·외곽선)
4. 검증: hl-playtester → hl-rules-guardian (큰 변경 끝날 때마다 교차 감사)

## 미해결 결정 사항

- ~~엔진~~ → **Godot 4로 확정**(오너 결정, 2026-12-19).
- ~~Godot 실행 파일~~ → `C:\Users\sorae\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe` (4.7.2 stable, 헤드리스·로그용 콘솔판). GUI판은 같은 폴더의 `Godot_v4.7.2-stable_win64.exe` (오너 제공, 2026-12-19).
- **논리 해상도와 월드 단위:** 480×270 ×4 후보. 1 월드 단위 = 몇 논리 px인지 미정(architect·physics·pixel-artist 합의 필요).
- `pixel_spaghettification_lab.html`(셰이더 검증 데모)이 저장소에 없음.
- Mona 폰트 사용권 미확인(배포 전 확인).
- ~~키트·스킬 커밋 여부~~ → 커밋함(오너 결정, 2026-12-19, `main`).

## 버티컬 슬라이스 결정 (오너, 2026-12-19)

- 프로젝트 위치는 `tina/singularity/`.
- papa0601의 펜로즈 도약 코드와 그림은 팀원 동의를 받았으므로 `tina/assets/`, `tina/singularity/`로 **복사해서** 쓴다. papa0601 자체는 고치지 않는다.
- 펜로즈 도약 조작은 **papa 방식(잔해 줍기 + 공중 Space)**. GDD §5의 질량추 E/Shift 투하와 다르며, 오너가 이 슬라이스에 한해 정했다. 다 쓴 잔해를 4초 뒤 제자리에 되살리는 방식 대신 외곽 파편 유입으로 잔해를 공급한다(원칙 4).
- 엔딩은 4개 모두(L2·L4·L5·L3).
- 고도가 낮을수록 시야가 좁아지는 길이 수축 카메라를 넣는다. 원칙 3(믹셀 금지)을 지키는 줌 방식은 spaghetti-shader가 검증한다.
- papa의 그래플링 훅은 넣지 않는다(중력총과 역할 중복).
- 주인공 그림은 오너가 준 우주인 팩(`astronaut_v1.2`, Njuk.Wedang, 상업·잼 사용 허용)을 쓴다. papa 연구원 그림은 쓰지 않는다.
- 중력총 빔은 pixel-beam 팩의 laser_beam을 인력(RMB)·척력(LMB) 두 팔레트로 **런타임 팔레트 스왑**해 쓴다. 이 팩은 공개 저장소 업로드·재배포 금지라서(저장소가 공개) 원본·변형 PNG 모두 git에서 제외하고 로컬 zip에서 풀어 쓴다.

## 2026-12-19 2차 개정 (GDD §9) 배정

오너 지시: 팀원 Godot 4.8 버전의 튜토리얼, 블랙홀 다이빙, 펜로즈 부스터·아이템 반영. R_TARGET 10000, 공전 1.5배, 밀도 45~50%, 발판 간 충돌 제거(경량 합성 유지), 커서 원형 게이지, BGM + 중력총 합성음 2종만 사용.

| 봇 | 맡은 일 |
|---|---|
| hl-physics-engineer | 펜로즈 부스터 교체, DiveTime·Skim Grace(sim/raw 분리), 공전·밀도·충돌·R_TARGET, 튜토리얼 발판 삼키기 API |
| hl-godot-architect | 튜토리얼 이식·자유 시점 전환, 입력 Map(E/Shift 제거), AudioManager·BGM DSP·펜로즈 암전, BGM git 제외 |
| hl-gravgun-designer | 커서 원형 게이지 사양, 중력총 합성 효과음 2종 |
| hl-spaghetti-shader | 게이지 픽셀 셰이더, 블랙홀 4레이어, 다이빙·임팩트 VFX |
| hl-pixel-artist | 블랙홀 코어 8프레임 재픽셀화, 계단형 광원 텍스처, 부스터 잔해 |
| 이후 | hl-playtester → hl-rules-guardian |

- 오디오 전담 봇(hl-audio-ui)은 만들지 않았다. 사운드 범위가 BGM 1곡과 중력총 합성음 2종으로 줄어, architect와 gravgun이 나눠 맡는다.
- BGM(`tina/assets/incoming/2026-12-19/`)은 오너 지시로 저장소에 올린다(2026-12-19).
