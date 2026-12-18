---
name: sprite-sheet-packer
description: 단일 픽셀 스프라이트와 애니메이션 스프라이트 시트(PNG + JSON)를 일관된 격자와 팔레트로 생성할 때 사용한다.
---

# Pixel Sprite & Sheet Pipeline

1. **기준 단일 스프라이트 확정 (`single/<asset>_idle.png`)**
   - 요청된 격자 크기(기본 `32x32`, 배율 확대 없는 `1x` 원본 해상도)로 대표 단일 스프라이트를 먼저 생성한다.
   - 안티에일리어싱·반투명 블러를 금지하고, 사용한 Hex 팔레트와 캐릭터 발바닥 기준선(`Y` 좌표)을 고정한다.

2. **애니메이션 개별 프레임 생성 (`frames/<anim>_00.png` ...)**
   - 1단계에서 확정한 단일 스프라이트의 체형 비율, 외곽선 색, 팔레트, 기준선을 그대로 유지한 채 동작별 프레임을 개별 PNG로 생성한다.

3. **스프라이트 시트 병합 (`sheet/<asset>_sheet.png`, `sheet/<asset>_sheet.json`)**
   - 아래 명령을 실행해 모든 프레임을 여백 없는 정수 격자 시트와 프레임 좌표 JSON으로 묶는다. (Windows에서는 `python3` 대신 `python`)
   ```bash
   python3 .agents/skills/sprite-sheet-packer/scripts/pack_sheet.py \
     --input-dir frames \
     --output-png sheet/<asset>_sheet.png \
     --output-json sheet/<asset>_sheet.json
   ```
