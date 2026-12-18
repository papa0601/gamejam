# Godot Localization 재검토

현재 프로토타입은 한국어 단일 언어이며, CSV의 행성·기억 설명도 한국어 원문이다. UI 문자열의 수가 적고 자원 이름도 게임 데이터와 밀접하므로 이번 구현에서는 Godot의 `TranslationServer`·`.translation` 리소스를 추가하지 않는다. 게임 데이터 CSV는 `Keep File` import 설정으로 유지해 번역 산출물이 만들어지지 않도록 한다.

다국어 지원이 결정되면 다음 단계에서 도입한다.

1. CSV의 표시 이름과 설명을 키(`display_name_key`, `description_key`)로 바꾼다.
2. UI의 고정 문자열을 키로 치환하고 언어별 `.translation` 리소스를 만든다.
3. `MemoryCollectionPanel`의 비용·복원 텍스트를 `tr()` 기반 포맷으로 전환한다.
