# robot.gd
# Godot port of Crobots robot + motion + intrinsics logic.
# Original by Tom Poindexter 1985, GPLv2. Ported/adapted for Godot.

class_name Robot
extends Node2D

const C = preload("res://scripts/crobots_constants.gd")

# Robot state (ported from struct robot)
var status: int = C.ACTIVE
var robot_name: String = "robot"
var x: float = 0.0  # meters (was clicks/10 or adjusted; we use meters 0-1000)
var y: float = 0.0
var speed: float = 0.0  # 0-100
var d_speed: float = 0.0
var accel: float = 0.0
var heading: float = 0.0  # 0=east ... 90=north (CCW)
var d_heading: float = 0.0
var damage: int = 0
var scan_dir: float = 0.0
var reload: int = 0
var range_traveled: float = 0.0  # for current heading
var org_x: float = 0.0
var org_y: float = 0.0

# For controller
var controller: RefCounted = null

# Missiles owned by this robot (up to MIS_ROBOT)
var missiles: Array = []  # each {stat, beg_x, beg_y, cur_x, cur_y, head, rang, curr_dist, count}

# Visual refs (set by arena)
var body: Node2D = null
var label: Label = null
var damage_bar: ProgressBar = null

# Sim params - tuned for visual pace in Godot (original used integer motion cycles)
var _motion_accum: float = 0.0
var MOTION_RATE: float = 1.0 / 20.0  # ~20 motion updates per sec
var RELOAD_TICKS: int = 15  # tuned

signal died(robot: Robot)
signal fired(robot: Robot, missile_data: Dictionary)

func _ready() -> void:
	# init missiles
	missiles.clear()
	for i in range(C.MIS_ROBOT):
		missiles.append({
			"stat": C.AVAIL,
			"beg_x": 0.0, "beg_y": 0.0,
			"cur_x": 0.0, "cur_y": 0.0,
			"head": 0, "rang": 0,
			"curr_dist": 0.0, "count": 0
		})

func setup(name: String, start_x: float, start_y: float, start_heading: float = 0.0) -> void:
	robot_name = name
	x = clamp(start_x, 0, C.MAX_X)
	y = clamp(start_y, 0, C.MAX_Y)
	heading = fmod(start_heading, 360.0)
	if heading < 0: heading += 360.0
	d_heading = heading
	speed = 0.0
	d_speed = 0.0
	accel = 0.0
	damage = 0
	reload = 0
	range_traveled = 0.0
	org_x = x
	org_y = y
	status = C.ACTIVE
	# reset missiles
	for m in missiles:
		m.stat = C.AVAIL

func set_controller(ctrl: RefCounted) -> void:
	controller = ctrl
	if controller and controller.has_method("set_robot"):
		controller.set_robot(self)

func _process(delta: float) -> void:
	if status != C.ACTIVE:
		return

	# Run controller "think" frequently (like one instr per frame, but full decision here)
	if controller and controller.has_method("think"):
		controller.think()

	# Motion update at fixed rate (like original MOTION_CYCLES)
	_motion_accum += delta
	while _motion_accum >= MOTION_RATE:
		_motion_accum -= MOTION_RATE
		_do_motion_update()

	_update_missiles()

	# Sync visuals if present
	_sync_visuals()

func _do_motion_update() -> void:
	if status != C.ACTIVE:
		return

	# check dead
	if damage >= 100:
		damage = 100
		status = C.DEAD
		emit_signal("died", self)
		return

	# reload
	if reload > 0:
		reload -= 1

	# speed update w/ accel lag (ported logic)
	if speed != d_speed:
		if speed > d_speed:
			accel -= C.ACCEL
			if accel < d_speed:
				speed = d_speed
				accel = d_speed
			else:
				speed = accel
		else:
			accel += C.ACCEL
			if accel > d_speed:
				speed = d_speed
				accel = d_speed
			else:
				speed = accel

	# heading: if speed low enough, snap; else force stop
	if heading != d_heading:
		if speed <= C.TURN_SPEED:
			heading = d_heading
			range_traveled = 0.0
			org_x = x
			org_y = y
		else:
			d_speed = 0.0

	# movement
	if speed > 0.0:
		range_traveled += (speed / float(C.CLICK)) * float(C.ROBOT_SPEED)
		var dist_clicks = range_traveled / float(C.CLICK)
		# use float trig for simplicity and accuracy
		var rad = deg_to_rad(heading)
		x = org_x + cos(rad) * dist_clicks
		y = org_y + sin(rad) * dist_clicks

		# collision with other robots (check via parent/arena? for now self contained, arena will help)
		# Note: full robot-robot collision handled in arena after all moves for simplicity

		# wall collision
		var collided = false
		if x < 0:
			x = 0
			collided = true
		elif x > C.MAX_X:
			x = C.MAX_X
			collided = true
		if y < 0:
			y = 0
			collided = true
		elif y > C.MAX_Y:
			y = C.MAX_Y
			collided = true
		if collided:
			speed = 0.0
			d_speed = 0.0
			damage += C.COLLISION
			if damage >= 100:
				damage = 100
				status = C.DEAD
				emit_signal("died", self)

func _update_missiles() -> void:
	for m in missiles:
		if m.stat == C.FLYING:
			m.curr_dist += float(C.MIS_SPEED) / float(C.CLICK)   # convert clicks motion to meters ~50m per tick
			if m.curr_dist > m.rang:
				m.curr_dist = m.rang

			var rad = deg_to_rad(m.head)
			m.cur_x = m.beg_x + cos(rad) * m.curr_dist
			m.cur_y = m.beg_y + sin(rad) * m.curr_dist

			# walls
			var hit_wall = false
			if m.cur_x < 0 or m.cur_x > C.MAX_X or m.cur_y < 0 or m.cur_y > C.MAX_Y:
				hit_wall = true

			if m.curr_dist >= m.rang or hit_wall:
				m.stat = C.EXPLODING
				m.count = C.EXP_COUNT
				# apply damage immediately (ported from move_miss)
				_apply_explosion_damage(m.cur_x, m.cur_y)

		elif m.stat == C.EXPLODING:
			m.count -= 1
			if m.count <= 0:
				m.stat = C.AVAIL

func _apply_explosion_damage(mx: float, my: float) -> void:
	# This is called per missile; arena will call on all robots for proper cross damage.
	# For encapsulation, if arena sets a 'arena' ref we can notify, else local only for self.
	# Simpler: the Arena will handle full damage pass after missile updates.
	# So here we just mark. Damage applied by arena's global step.
	pass

func apply_explosion(mx: float, my: float) -> void:
	# Called by arena for every exploding missile on every robot
	if status != C.ACTIVE:
		return
	var dx = (x - mx)
	var dy = (y - my)
	var d = sqrt(dx*dx + dy*dy)
	for ed in C.EXP_DAM:
		if d < ed.dist:
			damage += ed.dam
			break
	if damage >= 100:
		damage = 100
		status = C.DEAD
		emit_signal("died", self)

# --- Intrinsics ported / API for controllers ---

func scan(degree: float, resolution: float) -> float:
	# returns distance in meters to closest robot in scan cone, or 0
	if status != C.ACTIVE:
		return 0.0
	degree = fmod(abs(degree), 360.0)
	resolution = clamp(resolution, 0.0, float(C.RES_LIMIT))

	scan_dir = degree

	var close_dist := 0.0
	var parent = get_parent()
	if not parent:
		return 0.0

	for other in parent.get_children():
		if other == self or not other is Robot or other.status != C.ACTIVE:
			continue
		var dx = x - other.x
		var dy = y - other.y
		var dist = sqrt(dx*dx + dy*dy)
		if dist == 0.0:
			continue

		# angle to other (0 east, 90 north)
		var ang_to = rad_to_deg(atan2(dy, dx))
		if ang_to < 0:
			ang_to += 360.0

		# check within resolution (handle 0/360 wrap like original)
		var in_cone = false
		if degree > resolution and degree < 360.0 - resolution:
			if ang_to >= degree - resolution and ang_to <= degree + resolution:
				in_cone = true
		else:
			var dd = degree + 180.0 if degree <= 180.0 else degree - 180.0
			var d1 = 180.0 + ang_to - resolution
			var d2 = 180.0 + ang_to + resolution
			# simplified wrap check
			var norm_ang = fmod(ang_to + 360.0, 360.0)
			if abs(fmod(norm_ang - degree + 360.0, 360.0) - 180.0) <= resolution + 5:  # generous for wrap
				in_cone = true
			else:
				if (degree <= resolution and (norm_ang >= 360.0 - resolution or norm_ang <= degree + resolution)) or \
				   (degree >= 360.0 - resolution and (norm_ang <= resolution or norm_ang >= degree - resolution)):
					in_cone = true

		if in_cone:
			if close_dist == 0.0 or dist < close_dist:
				close_dist = dist
	return close_dist

func cannon(degree: float, distance: float) -> bool:
	if status != C.ACTIVE:
		return false
	degree = fmod(abs(degree), 360.0)
	distance = clamp(distance, 0.0, float(C.MIS_RANGE))

	if reload > 0:
		return false

	for m in missiles:
		if m.stat == C.AVAIL:
			reload = RELOAD_TICKS
			m.stat = C.FLYING
			m.beg_x = x
			m.beg_y = y
			m.cur_x = x
			m.cur_y = y
			m.head = degree
			m.rang = distance
			m.curr_dist = 0.0
			m.count = C.EXP_COUNT
			emit_signal("fired", self, m)  # live dict ref
			return true
	return false

func drive(degree: float, spd: float) -> void:
	if status != C.ACTIVE:
		return
	d_heading = fmod(abs(degree), 360.0)
	d_speed = clamp(spd, 0.0, 100.0)

func get_damage() -> int:
	return damage

func get_speed() -> float:
	return speed

func loc_x() -> float:
	return x

func loc_y() -> float:
	return y

func get_heading() -> float:
	return heading

func get_scan() -> float:
	return scan_dir

# rand like original (0 to limit-1 ?)
func rnd(limit: int) -> int:
	if limit <= 0: return 0
	return randi() % limit

func _sync_visuals() -> void:
	if body:
		# Convert sim (x left->right, y bottom->top) to Godot node space (set by parent scale or pos)
		# The Arena will position us; here we can set local if using sub coords.
		# For now assume parent (Arena) places us based on our x,y
		body.rotation = deg_to_rad(90.0 - heading)  # rough: 0 heading east -> 0 rot? adjust as needed
		# better: Godot rot 0 = right, positive CCW. heading 0 east good for rot=0, heading+ CCW so rot = -heading? Wait.
		# heading 0 east -> rot 0
		# heading 90 north -> in screen (y down? ), depends on how Arena maps.
		# We'll let Arena handle global_position, and here set rotation relative to mapping.
		body.rotation = deg_to_rad(-heading)  # try; arena may flip y so adjust

	if label:
		label.text = "%s\n%d%%" % [robot_name, damage]
	if damage_bar:
		damage_bar.value = damage
		damage_bar.modulate = Color(1, 1- (damage/100.0), 1-damage/200.0)
	if has_node("Info"):
		# keep info upright and offset below
		var info = get_node("Info")
		info.rotation = 0.0
		# dynamic vertical offset based on body size etc already in tscn

