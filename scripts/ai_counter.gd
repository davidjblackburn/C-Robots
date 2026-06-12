# ai_counter.gd
# Translation of counter.r : scan counter-clockwise, fire or chase, run when hit.

class_name AICounter
extends "res://scripts/base_controller.gd"

const C = preload("res://scripts/crobots_constants.gd")

var angle: float = 0.0
var res: float = 1.0
var d: int = 0
var i_counter: int = 0
var state: String = "scan"

func _init() -> void:
	angle = randf() * 360.0
	res = 1.0

func set_robot(r) -> void:
	super.set_robot(r)
	if r:
		d = r.get_damage()
		angle = r.rnd(360)

func think() -> void:
	if not robot or robot.status != C.ACTIVE:
		return

	var range: float = robot.scan(angle, res)

	if range > 0.0:
		if range > 700.0:
			# head toward it briefly
			robot.drive(angle, 50.0)
			i_counter += 1
			if i_counter > 50 or robot.get_speed() < 1.0:
				robot.drive(angle, 0.0)
				i_counter = 0
				angle = fmod(angle - 3.0 + 360.0, 360.0)
			if d != robot.get_damage():
				d = robot.get_damage()
				_run()
		else:
			# fire repeatedly
			var fired: bool = robot.cannon(angle, range)
			if not fired:
				# try again next think
				pass
			if d != robot.get_damage():
				d = robot.get_damage()
				_run()
			angle = fmod(angle - 15.0 + 360.0, 360.0)
	else:
		if d != robot.get_damage():
			d = robot.get_damage()
			_run()
		angle = fmod(angle + res, 360.0)

func _run() -> void:
	# move around center when hit
	var x: float = robot.loc_x()
	var y: float = robot.loc_y()
	var last_dir: int = 0  # simple, alternate horiz/vert-ish
	if last_dir == 0:
		if y > 512:
			robot.drive(270.0, 100.0)
		else:
			robot.drive(90.0, 100.0)
	else:
		if x > 512:
			robot.drive(180.0, 100.0)
		else:
			robot.drive(0.0, 100.0)
	# after short time stop will be handled by next scans; simple version: reduce after some
	# For better fidelity could add timer state but this gives evasion.
