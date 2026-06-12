# ai_rook.gd
# Port/translation of rook.r from original Crobots.
# "scans the battlefield like a rook... move horizontally only"

class_name AIRook
extends "res://scripts/base_controller.gd"

const C = preload("res://scripts/crobots_constants.gd")

var course: float = 0.0
var boundary: float = 995.0
var d: int = 0
var state: String = "init"

func think() -> void:
	if not robot or robot.status != C.ACTIVE:
		return

	match state:
		"init":
			# move to center of board
			var cy = 500.0
			if robot.loc_y() < cy:
				robot.drive(90.0, 70.0)
				if abs(robot.loc_y() - cy) < 20.0 and robot.get_speed() > 0.0:
					pass  # still moving
				else:
					if abs(robot.loc_y() - cy) < 30.0:
						robot.drive(0, 0)
						state = "patrol"
			else:
				robot.drive(270.0, 70.0)
				if abs(robot.loc_y() - cy) < 20.0 and robot.get_speed() > 0.0:
					pass
				else:
					if abs(robot.loc_y() - cy) < 30.0:
						robot.drive(0, 0)
						state = "patrol"
			d = robot.get_damage()
			course = 0.0
			boundary = 995.0
			robot.drive(course, 30.0)
			state = "patrol"

		"patrol":
			# look cardinal directions
			_look(0.0)
			_look(90.0)
			_look(180.0)
			_look(270.0)

			# boundary check
			if course == 0.0:
				if robot.loc_x() > boundary or robot.get_speed() <= 1.0:
					_change()
			else:
				if robot.loc_x() < boundary or robot.get_speed() <= 1.0:
					_change()

func _look(deg: float) -> void:
	var range: float = robot.scan(deg, 2.0)
	while range > 0.0 and range <= 700.0:
		robot.drive(course, 0.0)
		robot.cannon(deg, range)
		if d + 20 != robot.get_damage():
			d = robot.get_damage()
			_change()
			break
		# re-scan to simulate while
		range = robot.scan(deg, 2.0)
		# safety: don't loop forever in one think
		break

func _change() -> void:
	if course == 0.0:
		boundary = 5.0
		course = 180.0
	else:
		boundary = 995.0
		course = 0.0
	robot.drive(course, 30.0)
