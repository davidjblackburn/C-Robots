# ai_rabbit.gd
# Port of rabbit.r - runs around randomly, never fires. Good target.

class_name AIRabbit
extends "res://scripts/base_controller.gd"

const C = preload("res://scripts/crobots_constants.gd")

var dest_x: float = 500.0
var dest_y: float = 500.0
var state: String = "choose"

func think() -> void:
	if not robot or robot.status != C.ACTIVE:
		return

	match state:
		"choose":
			dest_x = float(robot.rnd(1000))
			dest_y = float(robot.rnd(1000))
			state = "go"
			_go()

		"go":
			var dist: float = distance_to(dest_x, dest_y)
			if dist < 50.0:
				robot.drive(robot.get_heading(), 0.0)
				state = "wait_stop"
			else:
				var course: float = _plot_course(dest_x, dest_y)
				robot.drive(course, 25.0)

		"wait_stop":
			if robot.get_speed() < 1.0:
				state = "choose"

func _go() -> void:
	var course: float = _plot_course(dest_x, dest_y)
	robot.drive(course, 25.0)

func _plot_course(xx: float, yy: float) -> float:
	if not robot: return 0.0
	var curx: float = robot.loc_x()
	var cury: float = robot.loc_y()
	var dx: float = curx - xx
	var dy: float = cury - yy
	if abs(dx) < 0.001:
		return 90.0 if yy > cury else 270.0
	# Use godot atan2 for simplicity (more accurate than scaled original)
	var ang: float = rad_to_deg(atan2(dy, dx))
	if ang < 0: ang += 360.0
	return ang

func distance_to(tx: float, ty: float) -> float:
	if not robot: return 99999.0
	var dx: float = robot.loc_x() - tx
	var dy: float = robot.loc_y() - ty
	return sqrt(dx*dx + dy*dy)
