# crobots_constants.gd
# Ported constants and tables from original Crobots by Tom Poindexter
# See crobots.h, motion.c, intrins.c

class_name CrobotsConstants
extends RefCounted

const MAX_ROBOTS: int = 4
const CODESPACE: int = 1000
const DATASPACE: int = 500

const UPDATE_CYCLES: int = 30
const MOTION_CYCLES: int = 15
const CYCLE_LIMIT: int = 500000

const ROBOT_SPEED: int = 7
const TURN_SPEED: int = 50
const ACCEL: int = 10

const ACTIVE: int = 1
const DEAD: int = 0

const MIS_SPEED: int = 500  # clicks per motion cycle
const MIS_RANGE: int = 700
const MIS_ROBOT: int = 2
const AVAIL: int = 0
const FLYING: int = 1
const EXPLODING: int = 2
const RELOAD: int = 15
const EXP_COUNT: int = 5

const CLICK: int = 10
const MAX_X: int = 1000
const MAX_Y: int = 1000

const DIRECT_HIT: int = 10
const NEAR_HIT: int = 5
const FAR_HIT: int = 3
const COLLISION: int = 2

const DIRECT_RANGE: int = 5
const NEAR_RANGE: int = 20
const FAR_RANGE: int = 40

const RES_LIMIT: int = 10

# Trig table from motion.c , sin/cos * 100000 for 0..90 deg
const TRIG_TBL: Array[int] = [
	0, 1745, 3489, 5233, 6975, 8715, 10452, 12186, 13917, 15643,
	17364, 19080, 20791, 22495, 24192, 25881, 27563, 29237, 30901, 32556,
	34202, 35836, 37460, 39073, 40673, 42261, 43837, 45399, 46947, 48480,
	50000, 51503, 52991, 54463, 55919, 57357, 58778, 60181, 61566, 62932,
	64278, 65605, 66913, 68199, 69465, 70710, 71933, 73135, 74314, 75470,
	76604, 77714, 78801, 79863, 80901, 81915, 82903, 83867, 84804, 85716,
	86602, 87461, 88294, 89100, 89879, 90630, 91354, 92050, 92718, 93358,
	93969, 94551, 95105, 95630, 96126, 96592, 97029, 97437, 97815, 98163,
	98481, 98769, 99027, 99255, 99452, 99619, 99756, 99863, 99939, 99985,
	100000
]

static func lsin(deg: int) -> int:
	deg = deg % 360
	if deg < 0:
		deg = 360 + deg
	if deg < 91:
		return TRIG_TBL[deg]
	if deg < 181:
		return TRIG_TBL[180 - deg]
	if deg < 271:
		return -TRIG_TBL[deg - 180]
	if deg < 361:
		return -TRIG_TBL[360 - deg]
	return 0

static func lcos(deg: int) -> int:
	deg = deg % 360
	if deg < 0:
		deg = 360 + deg
	if deg < 91:
		return TRIG_TBL[90 - deg]
	if deg < 181:
		return -TRIG_TBL[deg - 90]
	if deg < 271:
		return -TRIG_TBL[90 - (deg - 180)]
	if deg < 361:
		return TRIG_TBL[deg - 270]
	return 100000

# Damage table
const EXP_DAM: Array = [
	{"dist": DIRECT_RANGE, "dam": DIRECT_HIT},
	{"dist": NEAR_RANGE, "dam": NEAR_HIT},
	{"dist": FAR_RANGE, "dam": FAR_HIT}
]
