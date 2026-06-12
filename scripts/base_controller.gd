# base_controller.gd
# Base for robot AIs. Controllers are RefCounted to avoid node overhead.
# They receive a reference to their Robot and implement think().

class_name BaseController
extends RefCounted

var robot = null  # Robot instance (avoid preload cycle with robot.gd)

func set_robot(r) -> void:
	robot = r

func think() -> void:
	# override in subclasses
	pass

# Helper: turn toward a point (in meters)
func turn_toward(tx: float, ty: float, desired_speed: float = 30.0) -> float:
	if not robot: return 0.0
	var dx = tx - robot.x
	var dy = ty - robot.y
	var ang = rad_to_deg(atan2(dy, dx))
	if ang < 0: ang += 360.0
	robot.drive(ang, desired_speed)
	return ang

func distance_to(tx: float, ty: float) -> float:
	if not robot: return 9999.0
	var dx = tx - robot.x
	var dy = ty - robot.y
	return sqrt(dx*dx + dy*dy)

func stop() -> void:
	if robot:
		robot.drive(robot.get_heading(), 0.0)
