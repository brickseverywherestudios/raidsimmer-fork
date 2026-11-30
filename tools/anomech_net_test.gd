# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Headless check of AnoMechNet against a live AnoMech host. Walks a circle in its seat and exits
## 0 once it has been seated, entered a run and seen the host's seats move.
##   godot --headless --path . res://tools/anomech_net_test.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code=ABC234 [--test-seat=r2] [--test-seconds=40] [--test-stall=6]
## --test-rename=NAME changes the display name to NAME once a run has started.
## --test-stall=S holds the main thread still for S seconds once a run has started, as a cold scene
## load does: the connection should live through it (the socket has its own thread).
extends Node

var seconds := 40.0
var elapsed := 0.0
var stats := {
	"joined": false, "seat": "", "entered": 0, "runs_started": 0, "runs_ended": 0, "kills": [],
	"player_seat_updates": 0, "bot_seat_updates": 0, "types": {},
}
var samples := {}
var last_seen := {}


func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		args[pair[0]] = pair[1] if pair.size() > 1 else ""
	seconds = float(args.get("test-seconds", "40"))
	stall_seconds = float(args.get("test-stall", "0"))
	rename_to = args.get("test-rename", "")
	var code: String = args.get("test-code", "")
	if code == "" and args.has("test-code-file"):
		code = FileAccess.get_file_as_string(args["test-code-file"]).strip_edges()
	AnoMechNet.debug_log = true
	AnoMechNet.load_run_scenes = false
	AnoMechNet.pose_provider = _pose
	AnoMechNet.run_entered.connect(func(): stats["entered"] += 1)
	AnoMechNet.run_started.connect(func(_clock): stats["runs_started"] += 1)
	AnoMechNet.run_ended.connect(func(_inn, _reason): stats["runs_ended"] += 1)
	AnoMechNet.seat_killed.connect(func(key, cause): stats["kills"].append("%s: %s" % [key, cause]))
	AnoMechNet.message_received.connect(func(type, _m): stats["types"][type] = stats["types"].get(type, 0) + 1)
	var seat: String = args.get("test-seat", "r2")
	if args.has("test-arena"):
		_build_arena(seat)
	# Stands in for FRU-Sim's FailList: the host's kills go on it (with --test-kills, a mortal host).
	var script := GDScript.new()
	script.source_code = "extends Node\nvar lines := []\nfunc add_line(text):\n\tlines.append(text)\n"
	script.reload()
	fail_list.set_script(script)
	fail_list.add_to_group("fail_list")
	add_child(fail_list)
	expect_kills = args.has("test-kills")
	# Your own settings, unlike the host's, so following it (and putting them back) shows.
	if SavedVariables.save_data.has("settings"):
		SavedVariables.save_data["settings"]["player_role"] = (AnoMechWire.party_role(seat) + 1) % 8
		SavedVariables.save_data["settings"]["selected_seq"] = 0
		own_before = SavedVariables.save_data["settings"].duplicate()
	AnoMechNet.join(args.get("test-relay", "ws://127.0.0.1:7891"), code, "FRU-Sim test", seat)


var fail_list := Node.new()
var stall_seconds := 0.0
var rename_to := ""
var expect_kills := false
var own_before := {}
var followed := {"role": 0, "seq": 0, "frames": 0}
var judged_in_run := 0
var judged_outside := 0


# --test-arena: FRU-Sim's character layer with stand-ins, so AnoMechPartySync attaches and moves
# them; the player stand-in walks the circle and party sync reports it.
var arena_player: CharacterBody3D
var arena_checks := {"placed": 0, "off": 0}


func _build_arena(seat: String) -> void:
	var stub: GDScript = load("res://tools/anomech_stub_character.gd")
	var layer := Node3D.new()
	layer.add_to_group("characters_layer")
	add_child(layer)
	for key in AnoMechWire.ROLE_KEYS:
		var character: CharacterBody3D = stub.new()
		character.setup(key, key == seat)
		layer.add_child(character)
		if key == seat:
			arena_player = character


func _walk_arena_player() -> void:
	var pose := _pose()
	arena_player.global_position = pose["position"]
	arena_player.velocity = pose["velocity"]
	arena_player.model.look_at(arena_player.global_position + pose["facing"] * 10.0)


func _check_arena() -> void:
	var now := Time.get_ticks_msec()
	for character in get_tree().get_first_node_in_group("characters_layer").get_children():
		var pose: Dictionary = AnoMechNet.seat_poses.get(character.get_role(), {})
		if character == arena_player or pose.is_empty() or now - int(pose["at"]) > 200:
			continue
		var expected: Vector3 = pose["position"]
		var off := Vector2(character.global_position.x - expected.x, character.global_position.z - expected.z).length()
		arena_checks["placed" if off < 0.6 + pose["velocity"].length() * 0.3 else "off"] += 1


# A slow circle around the middle, 8 yalms out.
func _pose() -> Dictionary:
	var radius := 8.0 * AnoMechWire.SCALE
	var angle := elapsed * 0.5
	var position := Vector3(cos(angle), 0, sin(angle)) * radius
	var velocity := Vector3(-sin(angle), 0, cos(angle)) * radius * 0.5
	return {"position": position, "facing": velocity.normalized(), "velocity": velocity, "jumping": false}


func _process(delta: float) -> void:
	elapsed += delta
	if rename_to != "" and AnoMechNet.running:
		AnoMechNet.set_display_name(rename_to)
		print("[test] renamed; host shows %s" % AnoMechNet.names.get(AnoMechNet.my_peer_id, "?"))
		rename_to = ""
		get_tree().create_timer(1.0).timeout.connect(func():
			print("[test] a second later the host's lobby shows %s" % AnoMechNet.names.get(AnoMechNet.my_peer_id, "?")))
	if stall_seconds > 0.0 and AnoMechNet.running:
		print("[test] stalling the main thread for %.1fs" % stall_seconds)
		OS.delay_msec(int(stall_seconds * 1000))
		stall_seconds = 0.0
		print("[test] stall over; %s" % AnoMechNet.status_text)
	if arena_player != null:
		_walk_arena_player()
		if AnoMechNet.entered:
			_check_arena()
	stats["joined"] = stats["joined"] or AnoMechNet.is_joined()
	if AnoMechNet.my_seat() != "":
		stats["seat"] = AnoMechNet.my_seat()
	# FRU-Sim's own fail checks are off exactly while the host runs.
	if AnoMechNet.judges_fails():
		judged_in_run += 1 if AnoMechNet.running else 0
		judged_outside += 0 if AnoMechNet.running else 1
	for key in AnoMechNet.seat_poses:
		var pose: Dictionary = AnoMechNet.seat_poses[key]
		if last_seen.get(key, -1) == pose["at"]:
			continue
		last_seen[key] = pose["at"]
		stats["player_seat_updates" if pose["player"] else "bot_seat_updates"] += 1
		if not samples.has(key) or randf() < 0.02:
			samples[key] = "%s %s" % ["player" if pose["player"] else "bot", AnoMechWire.to_world(pose["position"])]
	# Seated, FRU-Sim's settings are the host's: your seat as its role, its mechanic.
	if AnoMechNet.holds_seat() and not own_before.is_empty():
		followed["frames"] += 1
		var settings: Dictionary = SavedVariables.save_data["settings"]
		followed["role"] += 1 if settings["player_role"] == AnoMechWire.party_role(AnoMechNet.my_seat()) else 0
		var s: Dictionary = AnoMechHostSetup.SCENARIOS.get(AnoMechNet.scenario_index, {})
		followed["seq"] += 1 if s.is_empty() or settings["selected_seq"] == s["seq"] else 0
	if elapsed >= seconds:
		_finish()


func _finish() -> void:
	set_process(false)
	AnoMechNet.leave()
	print("[test] stats ", JSON.stringify(stats))
	for key in samples:
		print("[test] seat %s last seen at %s (FFXIV coords)" % [key, samples[key]])
	var ok: bool = stats["joined"] and stats["seat"] != "" and stats["entered"] > 0 and stats["runs_started"] > 0 \
		and stats["player_seat_updates"] > 0 and stats["bot_seat_updates"] > 0
	if arena_player != null:
		var sync := get_node_or_null("AnoMechPartySync")
		print("[test] arena: party sync attached=%s, seats placed %d, off %d" % [sync != null, arena_checks["placed"], arena_checks["off"]])
		ok = ok and sync != null and arena_checks["placed"] > 100 and arena_checks["off"] * 20 < arena_checks["placed"]
	if not own_before.is_empty():
		var back: Dictionary = SavedVariables.save_data["settings"]
		var restored: bool = back["player_role"] == own_before["player_role"] and back["selected_seq"] == own_before["selected_seq"]
		print("[test] followed the host for %d of %d seated frames (role), %d (mechanic); own settings back after leaving: %s" % [followed["role"], followed["frames"], followed["seq"], restored])
		ok = ok and followed["frames"] > 0 and followed["role"] == followed["frames"] and followed["seq"] == followed["frames"] and restored
	print("[test] fail list: %s; FRU-Sim's checks off for %d frames of runs, %d outside" % [fail_list.lines, judged_in_run, judged_outside])
	ok = ok and judged_in_run > 0 and judged_outside == 0
	if expect_kills:
		ok = ok and fail_list.lines.size() == stats["kills"].size() and not fail_list.lines.is_empty()
	print("[test] ", "PASS" if ok else "FAIL")
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)
