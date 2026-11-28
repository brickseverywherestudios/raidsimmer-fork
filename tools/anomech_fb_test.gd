# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of Fulgent Blade on an AnoMech host's rolls. FRU-Sim's real ExawaveController
## plays on the host's clock, and each exaline hit it fires is held against the host's own strip
## hits (where and when), from the packets the host sends; then Akh Morn's targets.
##   godot --headless --path . res://tools/anomech_fb_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seconds=50]
extends Node

const FIRST_CASTS := [40307, 40118]            # Path of Light / Darkness, first (cast)
const REST_HITS := [40308, 40309]             # Path of Light / Darkness, rest: decided as they go out
const AKH_MORN := {40311: "left", 40312: "right"}
const FRU_START_EXALINES := 4.0                # p5_fb_seq: start_exalines
const TIME_TOLERANCE := 0.1
const PLACE_TOLERANCE := 0.15
const PLAYER_SPOT := Vector3(-4, 0, 1) * AnoMechWire.SCALE

var seconds := 50.0
var elapsed := 0.0
var rolls := {}
var host_hits := []      # {at, pos (local), facing}
var fru_hits := []       # {at, pos (local), toward (local)}
var cast_times := []
var akh_morn := {}
var predicted_akh_morn := []
var party := {}
var controller: Node3D
var layout := {}
var exalines_started := false


func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		args[pair[0]] = pair[1] if pair.size() > 1 else ""
	seconds = float(args.get("test-seconds", "50"))
	var code := FileAccess.get_file_as_string(args.get("test-code-file", "")).strip_edges()
	var aoe := Node.new()
	aoe.set_script(_aoe_recorder())
	aoe.add_to_group("ground_aoe_controller")
	aoe.set("on_line", _on_fru_line)
	add_child(aoe)
	controller = load("res://scenes/p5/controllers/exawave_controller.tscn").instantiate()
	add_child(controller)
	for key in AnoMechWire.ROLE_KEYS:
		var stand_in := Node3D.new()
		add_child(stand_in)
		party[key] = stand_in
	AnoMechNet.load_run_scenes = false
	# Off the centre, where Akh Morn's bearing from Pandora has no direction to sort by.
	party["r2"].global_position = PLAYER_SPOT
	AnoMechNet.pose_provider = func(): return {"position": PLAYER_SPOT, "facing": Vector3.RIGHT, "velocity": Vector3.ZERO}
	AnoMechNet.message_received.connect(_on_message)
	AnoMechNet.join(args.get("test-relay", "ws://127.0.0.1:7891"), code, "FRU-Sim FB test", "r2")


# Stands in for FRU-Sim's GroundAoeController: exaline hits arrive as spawn_line.
func _aoe_recorder() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends GroundAoeController\nvar on_line: Callable\n" \
		+ "func spawn_line(position: Vector2, width: float, length: float, target: Vector2, lifetime: float, " \
		+ "color: Color, fail_conditions := [], check_at_end := false) -> LineAoe:\n" \
		+ "\ton_line.call(position, target)\n\treturn null\n"
	script.reload()
	return script


func _on_fru_line(pos: Vector2, tar: Vector2) -> void:
	var from := AnoMechWire.sim_to_local(Vector3(pos.x, 0, pos.y))
	var to := AnoMechWire.sim_to_local(Vector3(tar.x, 0, tar.y))
	fru_hits.append({"at": AnoMechNet.host_clock(), "pos": from, "toward": (to - from).normalized()})


func _on_message(type: String, m: Dictionary) -> void:
	var now := AnoMechNet.host_clock()
	if type == AnoMechFulgentBlade.MESSAGE:
		rolls = m
		layout = AnoMechFulgentBlade.apply(controller, rolls)
		_start_exalines()
	if type != "packets":
		return
	for p in m.get("Packets", []):
		var id := int(p.get("ActionId", 0))
		var pos := Vector3(float(p.get("X", 0)), 0, float(p.get("Z", 0))) - AnoMechWire.ARENA_CENTER
		match p.get("k", ""):
			"cast":
				if id in FIRST_CASTS:
					cast_times.append(float(p["CastTime"]))
					host_hits.append({"at": now + float(p["CastTime"]), "pos": pos, "facing": float(p["Rotation"])})
			"effect":
				if id in REST_HITS:
					host_hits.append({"at": now, "pos": pos, "facing": float(p["Rotation"])})
				elif AKH_MORN.has(id) and p.get("Targets") is Array and not p["Targets"].is_empty():
					var actor := int(p["Targets"][0]["Target"])
					akh_morn[AKH_MORN[id]] = AnoMechNet.my_seat() if actor == AnoMechWire.FIRST_SEAT_ACTOR + 8 \
						else AnoMechWire.role_key(actor - AnoMechWire.FIRST_SEAT_ACTOR)


# As p5_fb_seq would, on its timeline started at the offset.
func _start_exalines() -> void:
	await AnoMechNet.until_host_clock(AnoMechFulgentBlade.offset() + FRU_START_EXALINES)
	controller.start_exawaves()
	exalines_started = true


func _process(delta: float) -> void:
	elapsed += delta
	for key in party:
		if AnoMechNet.seat_poses.has(key):
			party[key].global_position = AnoMechNet.seat_poses[key]["position"]
	if predicted_akh_morn.is_empty() and not rolls.is_empty() \
			and AnoMechNet.host_clock() >= AnoMechFulgentBlade.ANOMECH_AKH_MORN_PICK:
		predicted_akh_morn = AnoMechFulgentBlade.akh_morn_targets(party, rolls)
	if elapsed >= seconds:
		set_process(false)
		_finish()


func _finish() -> void:
	AnoMechNet.leave()
	var ok := not rolls.is_empty() and exalines_started
	print("[test] rolls ", JSON.stringify(rolls))
	print("[test] layout ", layout)
	print("[test] first cast times ", cast_times)
	# Every host strip hit should have one of FRU-Sim's at the same time, on the same strip.
	var worst_time := 0.0
	var worst_place := 0.0
	var unmatched := 0
	for h in host_hits:
		var best := {}
		for f in fru_hits:
			if absf(f["at"] - h["at"]) > 0.6:
				continue
			# Both draw a strip from its back edge one step the way it rolls: the host's helper
			# faces that way. Same strip: same back edge along that way, running parallel.
			var rolls_toward := Vector3(sin(h["facing"]), 0, cos(h["facing"]))
			if absf(rolls_toward.dot(f["toward"])) < 0.99:
				continue
			var off := absf((h["pos"] - f["pos"]).dot(rolls_toward))
			var dt := absf(f["at"] - h["at"])
			if best.is_empty() or off + dt < best["off"] + best["dt"]:
				best = {"off": off, "dt": dt}
		if best.is_empty():
			unmatched += 1
			print("[test]   no FRU-Sim hit for host hit at %.2f %s facing %.2f" % [h["at"], h["pos"], h["facing"]])
			continue
		if best["dt"] > 0.1 or best["off"] > 0.2:
			print("[test]   host hit at %.2f %s: FRU-Sim %.3fs, %.2f yalms off" % [h["at"], h["pos"], best["dt"], best["off"]])
		worst_place = maxf(worst_place, best["off"])
		worst_time = maxf(worst_time, best["dt"])
	print("[test] strip hits: host %d, FRU-Sim %d, unmatched %d, worst %.3fs apart, worst %.2f yalms off its line" \
		% [host_hits.size(), fru_hits.size(), unmatched, worst_time, worst_place])
	ok = ok and host_hits.size() >= 30 and unmatched == 0 and worst_time < TIME_TOLERANCE and worst_place < PLACE_TOLERANCE
	print("[test] Akh Morn: host %s, predicted %s" % [akh_morn, predicted_akh_morn])
	ok = ok and akh_morn.size() == 2 and predicted_akh_morn == [akh_morn.get("left"), akh_morn.get("right")]
	print("[test] ", "PASS" if ok else "FAIL")
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)
