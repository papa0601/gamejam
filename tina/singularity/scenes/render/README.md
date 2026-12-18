# scenes/render — 담당: hl-spaghetti-shader

캐릭터 오프스크린 버퍼 씬(SubViewport 64×128 등), 배경 씬, 효과 씬 자리. `scenes/main.tscn`의 `%Background`, `%Player`, `%Effects`에 인스턴스한다.
main.tscn 자체는 godot-architect 소유이므로, 인스턴스 추가는 architect에게 요청하거나 런타임에 해당 노드 아래로 add_child 한다. 자세한 것은 `scripts/render/README.md`.
