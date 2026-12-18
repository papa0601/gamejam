# 펜로즈 줍기용 경량 잔해

papa0601 `debris.png`의 경량 0–3번에서 밝은 세라믹 장갑, 어두운 청회색 철골, 구리색 파손면과 주황색 노출부를 참고했다. 세 형상은 각각 20×20 픽셀 격자에 직접 그렸다.

| 변형 | 시트 인덱스 | 불투명 영역 | 구별 단서 |
|---|---:|---|---|
| `bracket` | 0 | 17×15 | 청회색 꺾인 지지대와 열린 안쪽 |
| `ceramic_shard` | 1 | 17×14 | 밝고 비스듬한 장갑 파편과 부서진 열점 |
| `coupler` | 2 | 17×16 | 노출된 구리 접점과 두 갈래 연결부 |

[대표 단일 PNG](single/penrose_light_debris.png)는 세라믹 파편이다. `source/*.txt`는 직접 그린 픽셀 원본, `frames/*.png`는 셀별 PNG다. 변형을 정적으로 선택해 [시트 PNG](sheet/penrose_light_debris_sheet.png)의 [시트 JSON](sheet/penrose_light_debris_sheet.json) 좌표로 추출한다.

픽업 중심과 렌더 피벗은 모든 20×20 셀에서 `(10,10)`이다. 픽업의 월드 좌표에서 각 축으로 10 논리 px를 빼면 스프라이트 좌상단이다. 중심은 이미지 내부 공백에 놓일 수 있다. [penrose_light_debris.json](penrose_light_debris.json)에 시트 사각형과 불투명 영역을 기록했다. 1:1 정수 픽셀에 Nearest와 밉맵 끔을 적용한다. 픽업 판정 반경과 외곽 유입 규칙은 물리가 담당한다.
