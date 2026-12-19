class_name GimmickTuning
extends RefCounted

const CHIP_THRUST: Array[float] = [0.66, 1.0, 1.22]
const CHIP_KICK: Array[float] = [130.0, 45.0, 22.0]
const MERGE_GAP: float = 20.0
const MERGE_RISE: float = 36.0
const MERGE_HINT: float = 320.0

const CELL_GAIN: float = 0.5
const CELL_BACK: float = 5.0
## [singularity2] 몸 중심이 (46-33)/2 올라간 만큼 늘림
const CELL_REACH: float = 48.5

const ORBIT_SPEED: float = 100.0
const ORBIT_FALLOFF: float = 0.8
const ORBIT_WARN: float = 1.1
const ORBIT_GAP: float = 150.0
const ORBIT_RISE: float = 95.0

const JUNK_BACK: float = 2.4
const JUNK_GATHER: float = 0.8

const WAVE_PERIOD: float = 5.0
const WAVE_EASE: float = 0.6
const WAVE_SHIFT: float = 160.0
const WAVE_WARN: float = 1.0
const WAVE_SPEED: float = 520.0

const STRETCH_START: float = 420.0
const STRETCH_EXTRA: float = 0.8
const STRETCH_CURVE: float = 1.35

const SHELTER_TUBE: Array[float] = [-240.0, -60.0]
const SHELTER_ROOM: float = 40.0
const SHELTER_ROOF: float = 62.0
const CROUCH_PACE: float = 0.4
const PRESS_TIME: float = 2.4
const SNAP_REACH: Array[float] = [180.0, 480.0]
