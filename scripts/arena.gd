# arena.gd
# The battlefield manager. Handles robot placement, simulation stepping,
# cross damage for missiles, collisions between robots, visuals sync.
# Port of main play loop, rand_pos, move_*, display concepts.

class_name Arena
extends Node2D

const C = preload("res://scripts/crobots_constants.gd")
const Robot = preload("res://scripts/robot.gd")
const RobotScene = preload("res://scenes/Robot.tscn")  # we'll create

@export var arena_size: Vector2 = Vector2(800, 800)  # pixels for 1000x1000m
@export var px_per_meter: float = 0.8  # px per meter (do not name 'scale' - conflicts with Node2D)

var robots: Array[Robot] = []
var cycle_count: int = 0
var running: bool = false
var winner: Robot = null

# Visual missiles: map from some id to Line2D or sprite node
var _missile_viz: Dictionary = {}  # key: weakref or string id -> Node2D (the viz)
var _viz_container: Node2D = null

# For drawing grid etc
var _bg_color := Color(0.08, 0.09, 0.12)
var _grid_color := Color(0.2, 0.22, 0.28, 0.7)
var _wall_color := Color(0.6, 0.3, 0.2)

signal battle_ended(winner_name: String, cycles: int)

func _ready() -> void:
	# set our size for input etc, but we draw manually
	_viz_container = Node2D.new()
	_viz_container.name = "MissileViz"
	add_child(_viz_container)
	# connect to robots if any already (but usually after)
	for r in get_children():
		if r is Robot:
			if not r.fired.is_connected(_on_robot_fired):
				r.fired.connect(_on_robot_fired)


func _draw() -> void:
	# Draw arena background and grid (sim coords y 0 bottom)
	var rect := Rect2(Vector2.ZERO, arena_size)
	draw_rect(rect, _bg_color, true)
	# grid every 100m
	for i in range(0, 1001, 100):
		var px = _sim_to_screen_x(float(i))
		var py_bottom = _sim_to_screen_y(0.0)
		var py_top = _sim_to_screen_y(1000.0)
		draw_line(Vector2(px, py_bottom), Vector2(px, py_top), _grid_color, 1.0)
		var py = _sim_to_screen_y(float(i))
		var px_left = _sim_to_screen_x(0.0)
		var px_right = _sim_to_screen_x(1000.0)
		draw_line(Vector2(px_left, py), Vector2(px_right, py), _grid_color, 1.0)
	# border
	draw_rect(rect, _wall_color, false, 3.0)

func _sim_to_screen_x(sx: float) -> float:
	return sx * px_per_meter

func _sim_to_screen_y(sy: float) -> float:
	# flip y: sim y=0 at bottom of arena rect
	return arena_size.y - (sy * px_per_meter)

func sim_to_screen(pos: Vector2) -> Vector2:
	return Vector2(_sim_to_screen_x(pos.x), _sim_to_screen_y(pos.y))

func screen_to_sim(spos: Vector2) -> Vector2:
	var sx = spos.x / px_per_meter
	var sy = (arena_size.y - spos.y) / px_per_meter
	return Vector2(sx, sy)

func clear_robots() -> void:
	for r in robots:
		if is_instance_valid(r):
			r.queue_free()
	robots.clear()
	cycle_count = 0
	running = false
	winner = null
	for k in _missile_viz:
		if is_instance_valid(_missile_viz[k].node):
			_missile_viz[k].node.queue_free()
	_missile_viz.clear()
	if _viz_container:
		for c in _viz_container.get_children():
			c.queue_free()
	queue_redraw()

func add_robot(name: String, controller_script, start_x: float = -1, start_y: float = -1) -> Robot:
	var r: Robot = null
	if ResourceLoader.exists("res://scenes/Robot.tscn"):
		var packed = load("res://scenes/Robot.tscn")
		if packed:
			r = packed.instantiate()
	if not (r is Robot):
		# fallback: create node + attach the robot script
		r = Node2D.new()
		r.set_script(Robot)
		add_child(r)
		# re-apply class if needed
	else:
		add_child(r)
	if r == null:
		r = Node2D.new()
		r.set_script(Robot)
		add_child(r)

	if start_x < 0 or start_y < 0:
		# will be set by randomize later
		start_x = randf() * 900 + 50
		start_y = randf() * 900 + 50

	r.setup(name, start_x, start_y, randf()*360.0)

	var ctrl = controller_script.new()
	r.set_controller(ctrl)

	# connect signals
	if not r.died.is_connected(_on_robot_died):
		r.died.connect(_on_robot_died)
	if not r.fired.is_connected(_on_robot_fired):
		r.fired.connect(_on_robot_fired)

	robots.append(r)

	# position node in 2d space
	r.global_position = sim_to_screen(Vector2(r.x, r.y))

	# hook body if the scene has it (Robot.tscn will provide)
	if r.has_node("Body"):
		r.body = r.get_node("Body")
	if r.has_node("Info/Label"):
		r.label = r.get_node("Info/Label")
	elif r.has_node("Label"):
		r.label = r.get_node("Label")
	if r.has_node("Info/DamageBar"):
		r.damage_bar = r.get_node("Info/DamageBar")
	elif r.has_node("DamageBar"):
		r.damage_bar = r.get_node("DamageBar")

	return r

func randomize_positions() -> void:
	# Port of rand_pos: place in 4 quadrants somewhat randomly
	var positions := [
		Vector2(100 + randf()*300, 100 + randf()*300),
		Vector2(600 + randf()*300, 100 + randf()*300),
		Vector2(100 + randf()*300, 600 + randf()*300),
		Vector2(600 + randf()*300, 600 + randf()*300)
	]
	positions.shuffle()
	for i in range(min(robots.size(), 4)):
		var p = positions[i]
		var rob = robots[i]
		rob.x = p.x
		rob.y = p.y
		rob.org_x = p.x
		rob.org_y = p.y
		rob.global_position = sim_to_screen(p)
		rob.heading = randf() * 360.0
		rob.d_heading = rob.heading

func start_battle() -> void:
	if robots.size() < 2:
		push_warning("Need at least 2 robots")
		return
	randomize_positions()
	running = true
	cycle_count = 0
	winner = null
	for r in robots:
		if r.status == C.DEAD:
			r.status = C.ACTIVE
			r.damage = 0
	print("Battle started with %d robots" % robots.size())

func _process(delta: float) -> void:
	if not running:
		return

	# Update all robot nodes (they self update controller + their motion in their _process)
	# But we do global steps here: missile damage cross, robot-robot collisions, position sync, win check

	_sync_all_positions()

	# Robot-robot collisions (ported simplified)
	_do_robot_collisions()

	# Missile damage application (all active missiles vs all robots)
	_do_missile_damage()

	_update_missile_viz()

	# count active
	var active := 0
	var last_active: Robot = null
	for r in robots:
		if r.status == C.ACTIVE:
			active += 1
			last_active = r
		# update node pos every frame for smooth
		r.global_position = sim_to_screen(Vector2(r.x, r.y))

	cycle_count += 1

	if active <= 1:
		running = false
		if active == 1 and last_active:
			winner = last_active
			emit_signal("battle_ended", winner.robot_name, cycle_count)
			print("Winner: %s after %d cycles" % [winner.robot_name, cycle_count])
		else:
			emit_signal("battle_ended", "DRAW", cycle_count)
			print("It's a draw after %d cycles" % cycle_count)

func _sync_all_positions() -> void:
	for r in robots:
		r.global_position = sim_to_screen(Vector2(r.x, r.y))

func _do_robot_collisions() -> void:
	for i in range(robots.size()):
		var a := robots[i]
		if a.status != C.ACTIVE: continue
		for j in range(i+1, robots.size()):
			var b := robots[j]
			if b.status != C.ACTIVE: continue
			var dx := a.x - b.x
			var dy := a.y - b.y
			if abs(dx) < 1.0 and abs(dy) < 1.0:  # ~1 meter = collision (original < CLICK=10 units ~1m)
				a.speed = 0.0
				a.d_speed = 0.0
				a.damage += C.COLLISION
				b.speed = 0.0
				b.d_speed = 0.0
				b.damage += C.COLLISION
				if a.damage >= 100:
					a.status = C.DEAD
					a.emit_signal("died", a)
				if b.damage >= 100:
					b.status = C.DEAD
					b.emit_signal("died", b)

func _do_missile_damage() -> void:
	for shooter in robots:
		for m in shooter.missiles:
			if m.stat == C.EXPLODING or m.stat == C.FLYING and m.curr_dist >= m.rang:  # also catch just reached
				# apply to ALL robots
				for target in robots:
					if target.status == C.ACTIVE:
						target.apply_explosion(m.cur_x, m.cur_y)
				# after applying, if was flying and range reached, set to avail? but update_missiles handles
				if m.stat == C.FLYING and m.curr_dist >= m.rang:
					m.stat = C.EXPLODING
					m.count = C.EXP_COUNT

func _on_robot_died(r: Robot) -> void:
	print("%s has been destroyed (damage 100)" % r.robot_name)

func _on_robot_fired(r: Robot, mdata: Dictionary) -> void:
	_spawn_missile_viz(r, mdata)

func _spawn_missile_viz(shooter: Robot, mdata: Dictionary) -> void:
	if not _viz_container:
		return
	var viz := Line2D.new()
	viz.width = 2.0
	viz.default_color = shooter.body.color if shooter.body else Color(1, 0.8, 0.2)
	viz.add_point(Vector2.ZERO)
	viz.add_point(Vector2.ZERO)
	_viz_container.add_child(viz)
	# store ref by using the missile dict itself? but since value copy, use a key
	var key := "%s_%d_%d" % [shooter.robot_name, shooter.missiles.find(mdata) if mdata in shooter.missiles else randi(), Time.get_ticks_msec()]
	_missile_viz[key] = {"node": viz, "owner": shooter, "data_ref": mdata}  # data_ref is the dict in shooter

func _update_missile_viz() -> void:
	var to_remove := []
	for key in _missile_viz.keys():
		var entry = _missile_viz[key]
		var viz: Line2D = entry.node
		var shooter: Robot = entry.owner
		var m: Dictionary = entry.data_ref
		if not is_instance_valid(viz) or not is_instance_valid(shooter) or m.stat == C.AVAIL or m.stat == C.EXPLODING:
			if is_instance_valid(viz):
				# explode effect simple
				_spawn_explosion_viz(m.cur_x if "cur_x" in m else shooter.x, m.cur_y if "cur_y" in m else shooter.y, shooter.body.color if shooter.body else Color.ORANGE)
				viz.queue_free()
			to_remove.append(key)
			continue
		# update line from start to cur (in screen coords)
		var p0 := sim_to_screen(Vector2(m.beg_x, m.beg_y))
		var p1 := sim_to_screen(Vector2(m.cur_x, m.cur_y))
		viz.clear_points()
		viz.add_point(to_local(p0))  # since viz in arena local
		viz.add_point(to_local(p1))
	# cleanup
	for k in to_remove:
		_missile_viz.erase(k)

func _spawn_explosion_viz(sx: float, sy: float, col: Color) -> void:
	if not _viz_container: return
	var exp := ColorRect.new()
	exp.size = Vector2(12,12)
	exp.color = col
	exp.position = sim_to_screen(Vector2(sx,sy)) - exp.size/2
	_viz_container.add_child(exp)
	# simple fade out tween or manual
	var tw = create_tween()
	tw.tween_property(exp, "modulate:a", 0.0, 0.4)
	tw.tween_callback(exp.queue_free)

func get_stats() -> Array:
	var res := []
	for r in robots:
		res.append({
			"name": r.robot_name,
			"damage": r.damage,
			"speed": r.speed,
			"heading": r.heading,
			"x": r.x,
			"y": r.y,
			"status": r.status
		})
	return res

func stop() -> void:
	running = false
