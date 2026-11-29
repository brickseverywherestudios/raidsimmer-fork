# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Base of the headless checks of a mechanic on an AnoMech host's rolls: joins the host in a seat,
## stands FRU-Sim's party in (party sync places them, the player stands where `player_spot` says),
## records the casts and effects the host's packets show, and draws what AnoMechActions would.
## A check extends it with on_rolls() and check().
##   godot --headless --path . res://tools/<test>.tscn -- --test-relay=ws://127.0.0.1:7891
##       --test-code-file=<file> [--test-seat=r2] [--test-seconds=70]
extends Node

const TIME_TOLERANCE := 0.15

var seconds := 70.0
var elapsed := 0.0
var seat := "r2"
var rolls := {}
var actions := []          # {kind, id, at, position (sim), facing (sim), targets, animation_target}
var drawn := []            # {id, shape, at (host clock), position, toward}
var forced_moves := []     # {kind, at, position}
var player: Node3D
var failures := []
var checks := 0
var sliding_until := -INF
var pushes := []           # {at, yalms, seconds, from, start, end, landed}: the host's pushes of the player


func _ready() -> void:
	var args := {}
	for arg in OS.get_cmdline_user_args():
		var pair: PackedStringArray = arg.trim_prefix("--").split("=", true, 1)
		args[pair[0]] = pair[1] if pair.size() > 1 else ""
	seconds = float(args.get("test-seconds", str(seconds)))
	seat = args.get("test-seat", seat)
	var code := FileAccess.get_file_as_string(args.get("test-code-file", "")).strip_edges()
	var aoe := Node.new()
	aoe.set_script(_aoe_recorder())
	aoe.add_to_group("ground_aoe_controller")
	add_child(aoe)
	var stub: GDScript = load("res://tools/anomech_stub_character.gd")
	var layer := Node3D.new()
	layer.add_to_group("characters_layer")
	add_child(layer)
	for key in AnoMechWire.ROLE_KEYS:
		var character: CharacterBody3D = stub.new()
		character.setup(key, key == seat)
		layer.add_child(character)
		if key == seat:
			player = character
	AnoMechNet.load_run_scenes = false
	AnoMechNet.message_received.connect(_on_message)
	AnoMechNet.host_action.connect(_on_host_action)
	AnoMechNet.forced_move.connect(func(kind, position):
		forced_moves.append({"kind": kind, "at": AnoMechNet.host_clock(), "position": position})
		sliding_until = AnoMechNet.host_clock() + 3.0)
	AnoMechNet.pushed.connect(_on_pushed)
	AnoMechNet.join(args.get("test-relay", "ws://127.0.0.1:7891"), code, "FRU-Sim test", seat)


# Stands in for FRU-Sim's GroundAoeController; the hits AnoMechActions draws are recorded.
func _aoe_recorder() -> GDScript:
	var script := GDScript.new()
	script.source_code = "extends GroundAoeController\n" \
		+ "func spawn_line(position: Vector2, width: float, length: float, target: Vector2, lifetime: float, " \
		+ "color: Color, fail_conditions := [], check_at_end := false) -> LineAoe:\n\treturn null\n" \
		+ "func spawn_cone(position: Vector2, angle_deg: float, length: float, target: Vector2, lifetime: float, " \
		+ "color: Color, fail_conditions: Array = [], check_at_end : bool = false) -> ConeAoe:\n\treturn null\n" \
		+ "func spawn_circle(position: Vector2, radius: float, lifetime: float, color: Color, " \
		+ "fail_conditions: Array = [], check_at_end : bool = false) -> CircleAoe:\n\treturn null\n"
	script.reload()
	return script


## Draws the host's hits of `shapes` as the sequence would, recording each.
func draw_host_actions(shapes: Dictionary) -> void:
	var drawer := AnoMechActions.attach(self, shapes)
	drawer.drawn.connect(func(id, shape, at, toward):
		drawn.append({"id": id, "shape": shape, "at": AnoMechNet.host_clock(), "position": at, "toward": toward}))


func _on_message(type: String, m: Dictionary) -> void:
	if AnoMechNet.RUNS.has(type) and rolls.is_empty():
		rolls = m
		on_rolls(m)


func _on_host_action(kind: String, id: int, position: Vector3, facing: Vector3, targets: Array, p: Dictionary) -> void:
	var animation_target := ""
	if p.has("AnimationTarget"):
		animation_target = AnoMechWire.actor_key(int(p["AnimationTarget"]), AnoMechNet.my_seat())
	actions.append({"kind": kind, "id": id, "at": AnoMechNet.host_clock(), "position": position, "facing": facing,
		"targets": targets, "animation_target": animation_target, "cast_time": float(p.get("CastTime", 0.0))})


# The host's knockback or push of the player: the spot stops holding it while party sync slides it
# off, and where it lands is kept.
func _on_pushed(from: Variant, direction: Vector3, distance: float, push_seconds: float) -> void:
	var start := Vector2(player.global_position.x, player.global_position.z)
	var along := start - Vector2(from.x, from.z) if from is Vector3 else Vector2(direction.x, direction.z)
	var push := {"at": AnoMechNet.host_clock(), "yalms": distance / AnoMechWire.SCALE, "seconds": push_seconds,
		"from": from, "start": start, "end": start + along.normalized() * distance, "landed": null}
	pushes.append(push)
	print("[test] pushed at %.2f: %.1f yalms over %.2fs" % [push["at"], push["yalms"], push_seconds])
	sliding_until = AnoMechNet.host_clock() + push_seconds + 0.6
	get_tree().create_timer(push_seconds + 0.3).timeout.connect(func():
		push["landed"] = Vector2(player.global_position.x, player.global_position.z))


## The host's pushes of the player against `wanted` ({at, yalms, what}, in time order): each as far
## and when (TIME_TOLERANCE) it should be, and the player slid all the way, and no further.
func check_pushes(wanted: Array) -> void:
	expect(pushes.size() == wanted.size(), "pushed %d times, wanted %s" % [pushes.size(), wanted.map(func(w): return w["what"])])
	for i in mini(pushes.size(), wanted.size()):
		var p: Dictionary = pushes[i]
		var w: Dictionary = wanted[i]
		expect(absf(p["yalms"] - w["yalms"]) < 0.05, "%s pushed %.2f yalms, wanted %.1f" % [w["what"], p["yalms"], w["yalms"]])
		expect(absf(p["at"] - w["at"]) < TIME_TOLERANCE, "%s pushed at %.2f, wanted %.2f" % [w["what"], p["at"], w["at"]])
	for p in pushes:
		var off: float = INF if p["landed"] == null else p["landed"].distance_to(p["end"]) / AnoMechWire.SCALE
		expect(off < 0.1, "pushed at %.2f: landed %.2f yalms from where it's pushed to" % [p["at"], off])


## The host's Spirit Taker `hits` push the others it hits 40 yalms, 0.88s after its hit (its damage
## delay, from the effect, though it has a cast).
func spirit_taker_pushes(hits: Array, target: String) -> Array:
	var wanted := []
	for a in hits:
		if seat in a["targets"] and seat != target:
			wanted.append({"at": a["at"] + 0.88, "yalms": 40.0, "what": "Spirit Taker"})
	return wanted


## Where the player stands at host clock `t`, in FRU-Sim space.
func player_spot(_t: float) -> Vector3:
	return Vector3(-4, 0, 0) * AnoMechWire.SCALE


func on_rolls(_m: Dictionary) -> void:
	pass


func check() -> void:
	pass


func _process(delta: float) -> void:
	elapsed += delta
	var t := AnoMechNet.host_clock()
	if player != null and not is_nan(t) and t >= sliding_until:
		player.global_position = player_spot(t)
	if elapsed >= seconds:
		set_process(false)
		_finish()


## The host's recorded actions with id in `ids`, of `kind`.
func host(ids: Array, kind := "effect") -> Array:
	return actions.filter(func(a): return a["kind"] == kind and a["id"] in ids)


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures.append(what)
		print("[test]   FAIL ", what)


## The host's time `at` against FRU-Sim's `cue`.
func expect_time(at: float, cue: float, what: String) -> void:
	expect(absf(at - cue) < TIME_TOLERANCE, "%s: host %.2f, FRU-Sim %.2f" % [what, at, cue])


## The seat each recorded hit was aimed at.
func holders(hits: Array) -> Array:
	return hits.map(func(a): return a["animation_target"] if a["animation_target"] != "" \
		else (a["targets"][0] if not a["targets"].is_empty() else ""))


func same_set(a: Array, b: Array) -> bool:
	var x := a.duplicate()
	var y := b.duplicate()
	x.sort()
	y.sort()
	return x == y


## `fru` (method -> FRU-Sim's times) retimed on `cues` played from host time `offset`: each cued
## call lands on its cue, the rest keep their time.
func check_timeline(fru: Dictionary, cues: Dictionary, offset := 0.0) -> void:
	var animation := Animation.new()
	var track := animation.add_track(Animation.TYPE_METHOD)
	for method in fru:
		for at in fru[method]:
			animation.track_insert_key(track, at, {"method": StringName(method), "args": []})
	var times := AnoMechTimeline.call_times(AnoMechTimeline.retime(animation, cues, offset))
	for method in fru:
		var want: Array = cues[method].map(func(t): return t - offset) if cues.has(method) else fru[method]
		var got: Array = times.get(method, [])
		var same := got.size() == want.size()
		for i in mini(got.size(), want.size()):
			same = same and absf(got[i] - want[i]) < 0.01
		expect(same, "retimed %s: %s, wanted %s" % [method, got, want])


## The host's hits at `positions` (FRU-Sim space, Vector2): each within `yalms` of one of them.
func expect_at(hits: Array, positions: Array, what: String, yalms := 0.3) -> void:
	for a in hits:
		var at := Vector2(a["position"].x, a["position"].z)
		var best := INF
		for p in positions:
			best = minf(best, at.distance_to(p) / AnoMechWire.SCALE)
		expect(best < yalms, "%s at %s: %.2f yalms from FRU-Sim's nearest" % [what, at, best])


## The seat standing nearest `position` (FRU-Sim space) now.
func nearest_seat(position: Vector3) -> String:
	var best := ""
	for key in AnoMechNet.seat_poses:
		if best == "" or AnoMechNet.seat_poses[key]["position"].distance_to(position) \
				< AnoMechNet.seat_poses[best]["position"].distance_to(position):
			best = key
	if player != null and (best == "" or player.global_position.distance_to(position) \
			< AnoMechNet.seat_poses[best]["position"].distance_to(position)):
		best = seat
	return best


func _finish() -> void:
	AnoMechNet.leave()
	print("[test] rolls ", JSON.stringify(rolls))
	expect(not rolls.is_empty(), "the host's rolls arrived")
	if not rolls.is_empty():
		check()
	var seen := {}
	for a in actions:
		var key := "%s %d" % [a["kind"], a["id"]]
		if not seen.has(key):
			seen[key] = {"n": 0, "at": [], "cast": a["cast_time"]}
		seen[key]["n"] += 1
		if seen[key]["at"].size() < 4:
			seen[key]["at"].append(snappedf(a["at"], 0.01))
	for key in seen:
		print("[test] host %s x%d at %s cast %.2f" % [key, seen[key]["n"], seen[key]["at"], seen[key]["cast"]])
	print("[test] %d checks, %d failed" % [checks, failures.size()])
	print("[test] ", "PASS" if failures.is_empty() else "FAIL")
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if failures.is_empty() else 1)
