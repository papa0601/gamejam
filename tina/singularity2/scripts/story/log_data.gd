class_name LogData
extends RefCounted
## 통신 기록과 관제 방송. 줄거리: 본사의 무리한 수확 → 흔들리는 회전축 → 붕괴 → 같은 수확(펜로즈)으로 탈출
## at = 놓인 발판, x = 발판 가운데에서 옆으로(px)

const LOGS: Array[Dictionary] = [
	{"at": "first", "x": 40.0, "who": "자동 관제", "line": "회전축 경고 열두 번째. 확인자 없음."},
	{"at": "third", "x": -40.0, "who": "운전실", "line": "본사가 또 올리래. 지난달에도 마지막이라더니."},
	{"at": "landing", "x": -60.0, "who": "정비반", "line": "계기 고장이 아니야. 블랙홀이 떨고 있어."},
	{"at": "highB", "x": 0.0, "who": "구조선", "line": "빛기둥 옆에서 기다릴게. 끝까지는 못 기다려도, 조금 더."},
	{"at": "blockM", "x": 60.0, "who": "탐사반", "line": "바깥에 옛 탐사선이 떠다녀. 우리보다 먼저 온 사람들이 있었나 봐."},
	{"at": "blockV", "x": 0.0, "who": "연구실", "line": "빼낸 만큼 느려져. 저건 발전기가 아니라 꺼져 가는 불씨야."},
	{"at": "blockI", "x": 0.0, "who": "마지막 근무자", "line": "먼저 나가. 미안."},
	{"at": "skyport", "x": 90.0, "who": "경고 부표", "line": "여기부터는 본사의 신호가 닿지 않는다."},
]

## 관제 방송: 한 판에 한 번씩
const FIRST_HARVEST: Dictionary = {"who": "자동 관제", "line": "승인되지 않은 수확 감지. 회전축이 흔들립니다."}
const CHASE: Dictionary = {"who": "자동 관제", "line": "대피 완료. 남은 인원 없음으로 기록합니다."}
const LAST_HARVEST: Dictionary = {"who": "자동 관제", "line": "수확률 측정 불가. 관제를 종료합니다."}
