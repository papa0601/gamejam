# 우주선·모듈 스킨 작성법

## 구성과 좌표

- 카탈로그: `03 data/skins/catalog.tres`. 키에 정의 Resource의 경로를 등록한다.
- 선체: `ShipSkinDefinition`. texture, origin, 네 모듈 ID의 module_mounts, landing_anchor를 지정한다.
- 모듈: `ModuleSkinDefinition`. texture, region, attachment_anchor와 필요시 light를 지정한다.
- 광원: `ModuleLightDefinition`. 모듈 영역 내부의 center, color, energy, texture, texture_scale, height를 지정한다.
- 키는 저장 호환성을 위해 배포 후 유지한다. 선체와 네 모듈의 기본 키는 모두 유효해야 한다.
- CanvasTexture에 diffuse_texture와 normal_texture를 함께 지정한다. 시트 영역은 같은 좌표로 적용된다.
- 원본 1픽셀=화면 4픽셀. 스케일 선택 API는 제공하지 않는다. 정수 원본 좌표를 사용하며 에셋은 픽셀 정렬되어 있다고 가정한다.

선체는 origin을 기준으로 그린다. 모듈 루트는 module_mounts - origin에 놓이고,
이미지는 루트에서 -attachment_anchor에 놓인다. 따라서 이미지 크기가 달라도 접촉점은 장착점과 일치한다.
스킨 리소스의 이미지 자체 크기는 자유롭지만, 새 스킨 제작 시 시각적으로 받침대가 상판 안에 들어오는지 확인한다.

광원 위치는 center - attachment_anchor다. center의 기본값은 (32,32)이다.
texture_scale은 기존 main 씬의 화면 범위와 동일한 단위이며 모듈 내부에서 4로 나누어 부모 배율을 보정한다.
height는 기존 값 32를 유지한다. 기본 집광 렌즈는 파랑/에너지 1/범위 12,
응집 모듈은 노랑/에너지 3/범위 20이다. 다른 두 모듈의 light는 비어 있다.

## 새 스킨 추가

1. 기존 default 정의를 복제하고 고유 skin_id를 지정한다.
2. 선체는 네 장착점과 착륙 기준점, 모듈은 module_id·시트 영역·접촉점을 작성한다.
3. 카탈로그 entries에 키와 경로를 등록한다. 이미지/정의는 첫 조회 때 로드되고 이후 캐시된다.
4. 선택 API로 조합을 확인한다. 공유 Resource의 속성을 런타임에 직접 변경하지 않는다.

## 선택 API

조립자가 소유한 SkinSelectionState에 명령을 전달한다.

```gdscript
skin_selection.set_ship_skin(&"ship.default")
skin_selection.set_module_skin(&"collector_lens", &"module.collector_lens.default")
```

명령은 성공 여부를 bool로 반환한다. 잘못된 키나 다른 모듈 종류는 선택을 바꾸지 않는다.
미구매 모듈의 스킨도 미리 선택할 수 있지만 레벨 1 전까지 이미지와 광원은 숨겨진다.
skin_changed는 표시 갱신, 착륙 기준 갱신, 자동 저장 요청에 조립자가 연결한다.

저장은 schema_version=2에서도 skin_selection 필드를 유지한다.
ship과 modules의 키만 기록하며, 필드가 없거나 유효하지 않은 항목은 기본 키로 복원한다.
비용·보유 효과·NPC 해금은 외형 정의에 넣지 않는다. 향후 `skin_offers.csv`, `SkinInventoryState`, `SkinExchangeSystem`, `SkinEffectSystem`으로 분리하며 세부 계약은 `SKIN_ECONOMY_PLAN.md`를 따른다. 선택은 외형만 바꾸고, 경제 효과는 장착 여부와 무관한 보유 효과로 계산한다.

## 검증

### 선체별 엔진 효과

`ShipSkinDefinition.engine_effect`에 `EngineEffectDefinition`을 지정한다.
frames에는 ignition(단발), fire(반복), extinguish(단발)가 모두 필요하다.
mount는 선체 원본 좌표에서 애니메이션 중심을 놓을 위치다. 기본값 (-11,73)은
현재 선체에서 화면 (404,688)에 해당하며 기존 (404,690)을 4px 격자로 맞춘 것이다.
lights는 불기둥별 ModuleLightDefinition 목록이다. center는 프레임 좌상단 기준의 정수 좌표다.
기본 세 광원의 중심은 (48,14), (48,32), (48,50)이며 새 engine_light_gradient.tres를 공유한다.

`05 components/spaceship/fire.tscn`은 기존 Spaceship/Fire 경로에 인스턴스화한다.
광원 자식은 스킨 정의에서 생성하며 같은 효과를 사용하는 스킨 변경에는 재생을 초기화하지 않는다.
조립자가 Spaceship.travel_state_changed를 연결한다. 출발 시 ignition 완료 후 fire로 넘어가고,
정지 시 extinguish 완료 후 재생과 광원을 끈다. 소화 중 재출발하면 ignition을 다시 시작한다.
스킨 효과가 바뀌는 경우 항해 중에는 새 fire를 재생하며, 정지 상태에서는 꺼진 상태를 유지한다.
engine_effect가 비어 있는 스킨은 불꽃과 광원을 표시하지 않는다. 효과 상태는 저장하지 않는다.

- `godot --headless --path . --script tests/spaceship_fire_smoke.gd`
- `godot --path . --rendering-method gl_compatibility --script tests/spaceship_fire_render.gd`

렌더 결과는 .godot/fire_idle.png, fire_ignition.png, fire_cruise.png,
fire_extinguish.png, fire_stopped.png로 생성한다.

### 기존 스킨·모듈 회귀 검사

- `godot --headless --path . --script tests/skin_system_smoke.gd`
- `godot --headless --path . --script tests/current_planet_smoke.gd`
- `godot --path . --rendering-method gl_compatibility --script tests/spaceship_modules_render.gd`

렌더 테스트 결과는 .godot/spaceship-modules-preview.png, .godot/skins-unlit.png에서 비교한다.
선택 UI와 스킨 구매/소유권 기능은 현재 구현에 포함되지 않았다. 기본 외형을 복제해 판매 항목으로 만들지 않으며 실제 스킨 에셋과 교환 목록이 준비된 뒤 `SKIN_ECONOMY_PLAN.md` 순서로 구현한다.
