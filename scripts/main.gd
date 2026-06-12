# main.gd
# Main UI and battle orchestrator for C-Robots Godot port.

extends Control

# Use load() at runtime to get better error messages if parse fails
var AI_ROOK = load("res://scripts/ai_rook.gd")
var AI_SNIPER = load("res://scripts/ai_sniper.gd")
var AI_RABBIT = load("res://scripts/ai_rabbit.gd")
var AI_COUNTER = load("res://scripts/ai_counter.gd")

@onready var arena: Node2D = $Arena
@onready var start_btn: Button = $UI/Panel/VBox/StartButton
@onready var stop_btn: Button = $UI/Panel/VBox/StopButton
@onready var status_label: Label = $UI/Panel/VBox/StatusLabel
@onready var cycle_label: Label = $UI/Panel/VBox/CycleLabel
@onready var log_rich: RichTextLabel = $UI/Panel/VBox/Log

var robot_names := ["rook.r", "sniper.r", "rabbit.r", "counter.r"]
var ai_classes := [AI_ROOK, AI_SNIPER, AI_RABBIT, AI_COUNTER]

func _ready() -> void:
	start_btn.pressed.connect(_on_start_pressed)
	stop_btn.pressed.connect(_on_stop_pressed)
	if arena.has_signal("battle_ended"):
		arena.battle_ended.connect(_on_battle_ended)

	# Load the classic 4 robots
	_load_classic_robots()

	_log("C-Robots Godot port ready. Click START BATTLE.")
	_log("Robots: " + ", ".join(robot_names))
	status_label.text = "Loaded %d robots. Ready." % arena.robots.size()

func _load_classic_robots() -> void:
	arena.clear_robots()
	for i in range(4):
		var name = robot_names[i]
		var ai_script = ai_classes[i]
		var r = arena.add_robot(name, ai_script)
		# give distinct colors via modulate on body if available
		if r.body:
			var hue = float(i) / 4.0
			r.body.color = Color.from_hsv(hue, 0.7, 0.95)
			if r.body.has_node("Turret"):
				r.body.get_node("Turret").color = r.body.color.darkened(0.3)

func _on_start_pressed() -> void:
	arena.start_battle()
	start_btn.disabled = true
	stop_btn.disabled = false
	status_label.text = "BATTLE IN PROGRESS..."
	_log("Battle started!")

func _on_stop_pressed() -> void:
	arena.stop()
	start_btn.disabled = false
	stop_btn.disabled = true
	status_label.text = "Stopped."
	_log("Battle stopped by user.")

func _on_battle_ended(winner_name: String, cycles: int) -> void:
	start_btn.disabled = false
	stop_btn.disabled = true
	status_label.text = "Battle ended."
	if winner_name == "DRAW":
		_log("[color=yellow]It's a DRAW after %d cycles![/color]" % cycles)
	else:
		_log("[color=green]WINNER: %s after %d cycles![/color]" % [winner_name, cycles])
	# allow restart with same or reshuffle? for now reload same
	# To re-run with same, user can press start again (positions randomized inside)

func _process(_delta: float) -> void:
	if arena:
		cycle_label.text = "Cycles: %d" % arena.cycle_count
		# optional live stats
		if arena.running and (arena.cycle_count % 30 == 0):
			_update_live_stats()

func _update_live_stats() -> void:
	var stats = arena.get_stats()
	var txt := ""
	for s in stats:
		var st = "DEAD" if s.status != 1 else "%d%%" % s.damage
		txt += "%s: %s  " % [s.name, st]
	# could append to log but too spammy; status_label can show summary if wanted
	pass

func _log(msg: String) -> void:
	log_rich.append_text(msg + "\n")
	# keep log reasonable size
	if log_rich.get_parsed_text().length() > 2000:
		log_rich.clear()
		log_rich.append_text("...log trimmed...\n" + msg + "\n")
