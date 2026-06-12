# ai_sniper.gd
# Translation of sniper.r - corner camper that scans 90deg swaths and fires fast.

class_name AISniper
extends "res://scripts/base_controller.gd"

const C = preload("res://scripts/crobots_constants.gd")

var corner: int = 0
var sc: float = 0.0  # current scan start
var d: int = 0
var closest: float = 9999.0
var dir: float = 0.0
var state: String = "choose_corner"

# corner data
var corners: Array = [
	{"x": 10.0, "y": 10.0, "s": 0.0},   # 0
	{"x": 10.0, "y": 990.0, "s": 270.0}, # 1
	{"x": 990.0, "y": 990.0, "s": 180.0},# 2
	{"x": 990.0, "y": 10.0, "s": 90.0}   # 3
]

func set_robot(r) -> void:
	super.set_robot(r)
	if r:
		d = r.get_damage()
		_new_corner()

func think() -> void:
	if not robot or robot.status != C.ACTIVE:
		return

	if state == "choose_corner" or state == "moving":
		# handled by arrival check in move func, but we drive already
		if distance_to(corners[corner].x, corners[corner].y) < 15.0 and robot.get_speed() < 5.0:
			state = "scanning"
			sc = corners[corner].s
			dir = sc
			closest = 9999.0
		return

	if state == "scanning":
		_scan_sweep()

func _scan_sweep() -> void:
	var rangev: float = robot.scan(dir, 1.0)
	if rangev > 0.0 and rangev <= 700.0:
		closest = rangev
		while rangev > 0.0:
			robot.cannon(dir, rangev)
			rangev = robot.scan(dir, 1.0)
			if d + 15 > robot.get_damage():
				rangev = 0.0
			# limit iterations
			break
		dir -= 10.0
	else:
		dir += 2.0

	if d != robot.get_damage():
		_new_corner()
		d = robot.get_damage()
		dir = sc
		return

	if dir >= sc + 90.0:
		if closest >= 9999.0:
			_new_corner()
			d = robot.get_damage()
			dir = sc
		else:
			dir = sc
		closest = 9999.0

func _new_corner() -> void:
	if not robot: return
	var newc: int = robot.rnd(4)
	if newc == corner:
		corner = (newc + 1) % 4
	else:
		corner = newc

	var c = corners[corner]
	var angle := _plot_course(c.x, c.y)
	robot.drive(angle, 100.0)
	state = "moving"
	# The arrival will be detected in think by position check (non blocking)

func _plot_course(xx: float, yy: float) -> float:
	if not robot: return 0.0
	var curx: float = robot.loc_x()
	var cury: float = robot.loc_y()
	var dx: float = curx - xx
	var dy: float = cury - yy
	if abs(dx) < 0.001:
		return 90.0 if yy > cury else 270.0
	var ang := rad_to_deg(atan2(dy, dx))
	if ang < 0: ang += 360.0
	return ang
