extends Node

## 오토로드 EventBus: 도메인 사이 신호의 단일 목록. 상태는 갖지 않는다.
## 규칙(DEV_RULES §3): 신호는 "일어난 사실"만 알린다. 상태를 바꾸려면 담당 시스템의 명령 메서드를 부른다.
## 발신자(owner)가 아닌 봇은 emit하지 않고 구독만 한다. 좌표는 모두 월드 단위, 각도는 라디안(θ=0이 위, 시계 방향 +).
## 연결은 scripts/core/bootstrap.gd(조립자) 한 곳에서 보이게 한다.

# ── 플레이어 (발신: hl-physics-engineer) ───────────────────────────────
## 발판에 착지. platform = 발판 노드(RigidBody2D), mass_class = &"light"/&"medium"/&"heavy", impact_speed = 착지 법선 속도
signal player_landed(platform: Node, mass_class: StringName, impact_speed: float)
## 점프 발사. efficiency = 최종 도약 효율(0.68~1.0), elastic = 0.25s 원터치 탄성 여부, compression_snap = 쉘터 압축 스냅 여부
signal player_jumped(platform: Node, efficiency: float, elastic: bool, compression_snap: bool)
## 발판에서 떨어져 공중이 됨 (중력총 방안 B 모드 전환용)
signal player_airborne
## 매 물리 스텝 고도·각도 (카메라 길이 수축, 레이더, 배경, HUD). r = 블랙홀 중심 거리, theta = 라디안
signal altitude_changed(r: float, theta: float)
## 스파게티화 치수 (셰이더 ↔ 쉘터 판정 1:1, GDD §7-5). 논리 px 정수
signal player_dimensions_changed(height_px: int, width_px: int)
## 쉘터 진입 가능 여부 바뀜 (외곽선 색: 시안/산호)
signal shelter_clearance_changed(can_enter: bool)
## R_EH 아래로 떨어짐 → 게임 오버 (체크포인트 없음: 재시작은 처음부터)
signal player_fell_into_horizon

# ── 펜로즈 도약 (papa 방식, 발신: hl-physics-engineer) ──────────────────
## 잔해를 주움. weight = 1(경량)/1.6(중량)
signal penrose_debris_picked(debris: Node, weight: float)
## 공중에서 잔해를 든 채 에르고스피어 안에 있음. power = 지금 쏘면 나올 세기 0~1, heat = 표시용 0~1
signal penrose_leap_charged(power: float, heat: float)
## 다이빙 슬로우 배율 변경 (1 = 정상). 효과·사운드는 이 값으로 시간 보정
signal penrose_time_scale_changed(scale: float)
## 발사. kind = &"penrose"(에르고스피어 안) / &"push"(밖, 운동량 보존), power 0~1, origin = 월드 좌표
signal penrose_leap_fired(kind: StringName, power: float, origin: Vector2)
## 블랙홀 다이빙 상태(PlayerBody.dive_state_changed를 bootstrap이 중계). dive_charge 0~1 = 응축 정도,
## skim_active = 지평선 임계 접촉 유예 중, skim_left = 남은 유예(실시간 초). 오디오 덕킹·셰이더 연출이 같은 값을 쓴다.
signal dive_state_changed(dive_charge: float, skim_active: bool, skim_left: float)
## 히트스톱 요청(초). 화면 흔들림·링 효과는 render가 구독
signal hitstop_requested(duration: float)
signal camera_shake_requested(strength: float, duration: float)

# ── 중력총 (발신: hl-gravgun-designer) ──────────────────────────────────
## 빔 시작. mode = &"repel"(LMB)/&"attract"(RMB), grounded = 접지(반동 0%) 여부
signal beam_started(target: Node, mode: StringName, grounded: bool)
signal beam_ended(target: Node, reason: StringName) ## reason: &"released"/&"out_of_range"/&"overheat"/&"target_lost"
signal beam_energy_changed(energy: float, max_energy: float, overheated: bool)
signal beam_lock_changed(target: Node) ## 소프트 락온 대상 (null = 없음)
signal platforms_fused(result: Node, a_id: int, b_id: int) ## 경량 2개 강착 합성
## 파괴 가능 발판(미행성체)이 부서짐 (발신: PlatformField._on_platform_shattered)
signal platform_shattered(platform: Node)
## 아이템 획득(잔해 외). item_id = &"gravity_gun" (발신: TutorialFlow.catch_item)
signal item_picked(item_id: StringName)

# ── 카메라 (발신: hl-physics-engineer 카메라) ──────────────────────────
## 실제 보이는 월드 높이(논리 px = 기본 월드 버퍼 270/360/540, 다이빙 중 더 좁아짐) 변경.
## 발신: bootstrap(WorldDisplay 결과). 카메라 zoom은 1 고정.
signal view_height_changed(world_height: float)

# ── 진행·서사 (발신: bootstrap의 명령 메서드) ──────────────────────────
## 엔딩 도달. ending_id = endings.csv 키(&"ending_l2" 등), lagrange_id = "L2"/"L4"/"L5"/"L3"
signal ending_triggered(ending_id: StringName, lagrange_id: String)
## 통신 로그 부표 감청. log_id = communication_logs.csv 키
signal log_buoy_read(log_id: StringName)
## 레이더 L3 해소 (|θ| > l3_reveal_theta_deg)
signal l3_revealed
## 재시작 요청 처리됨 (R). 처음부터 다시 시작 (체크포인트 없음, GDD §1)
signal run_restarted
