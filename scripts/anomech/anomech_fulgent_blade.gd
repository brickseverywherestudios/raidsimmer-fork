# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Fulgent Blade on an AnoMech host's rolls: its exaline layout, timing and Akh Morn targets,
## from FruP5FulgentBladeState and FruP5FulgentBladeScenario in AnoMech.
class_name AnoMechFulgentBlade
extends RefCounted

const MESSAGE := "fruP5FulgentBladeAiReplayState"
const SCENE := "res://scenes/p5/p5_main.tscn"
const P5_SEQUENCE := 0

const GROUPS := 3
const POCKET_DISTANCE := 7.0
# Per group: the corner its two seams cross at, off the pocket, and its cardinal seam's yaw.
const CORNERS := [Vector3(4.2, 0, 10), Vector3(10, 0, -4.2), Vector3(-4.2, 0, -10)]
const CARDINAL_YAWS := [PI, 3.0 * PI / 2.0, 0.0]

# FRU-Sim's ExawaveController: where it may stand, how it may turn, and its exalines.
const FRU_POSITIONS := [Vector3(0, 0, 17), Vector3(0, 0, -17), Vector3(17, 0, 0), Vector3(-17, 0, 0)]
const FRU_ROTATIONS_DEG := [0.0, 90.0, 180.0, 270.0]
const FRU_EXALINE_STARTS := [6.2, 10.2, 14.2]   # p5_fb_seq start_exalines (4.0) + exaline cues
const FRU_STEP := 11.855                          # WaveController.WAVE_WIDTH: one roll
const ANOMECH_STEP := 5.0
const HITS := 8                                  # AnoMech's MaxHitCount; FRU-Sim's animation has 7
const EXALINE := "exaline"
const WAVE_HIT_LENGTH := 1.6

# AnoMech's run clock (FruP5FulgentBladeScenario): each group's strips start with a cast, then
# roll as instant hits. These are when the host decides who each hits; its damage shows a little
# later (TimingSpec.DamageDelay), but whoever stands there then is hit.
const ANOMECH_STRIP_STARTS := [11.55, 15.6, 19.55]
const ANOMECH_FIRST_CAST := 6.7
const ANOMECH_ROLL_START := 18.6
const ANOMECH_GROUP_STEP := 4.0
const ANOMECH_HIT_STEP := 2.05
const ANOMECH_AKH_MORN_PICK := 34.05
const ANOMECH_AKH_MORN_HIT := 34.45


# ---- AnoMech's layout --------------------------------------------------------

## Per group, its two seams as {foot, light}: the seam's point nearest the centre and the way its
## light strip rolls, both in FFXIV scenario-local space.
static func anomech_seams(m: Dictionary) -> Array:
	var position_index := int(m["PositionIndex"])
	var rotation := int(m["RotationIndex"]) * PI / 2.0
	var mirrored: bool = m["Mirrored"]
	var dark_inward: Array = m["CardinalDarkInward"]
	var pocket: Vector3 = [Vector3(0, 0, POCKET_DISTANCE), Vector3(0, 0, -POCKET_DISTANCE),
		Vector3(POCKET_DISTANCE, 0, 0), Vector3(-POCKET_DISTANCE, 0, 0)][position_index]
	var groups := []
	for group in GROUPS:
		var seams := []
		for seam in 2:
			var position := _place(pocket + _yaw_rotate(CORNERS[group], rotation), mirrored)
			var normal: float = rotation + CARDINAL_YAWS[group] + (0.0 if seam == 0 else 5.0 * PI / 4.0)
			if mirrored:
				normal = -normal
			var forward := Vector3(sin(normal), 0, cos(normal))
			var distance := position.dot(forward)
			var inward: bool = bool(dark_inward[group]) == (seam == 0)
			var light := -forward if (distance < 0.0) == inward else forward
			seams.append({"foot": light * position.dot(light), "light": light})
		groups.append(seams)
	return groups


# System.Numerics' Quaternion.CreateFromAxisAngle(UnitY, a) applied to v.
static func _yaw_rotate(v: Vector3, a: float) -> Vector3:
	return Vector3(v.x * cos(a) + v.z * sin(a), v.y, -v.x * sin(a) + v.z * cos(a))


static func _place(v: Vector3, mirrored: bool) -> Vector3:
	return Vector3(-v.x, v.y, v.z) if mirrored else v


# ---- FRU-Sim's layout ----------------------------------------------------------

## The exalines in firing order: east first goes E, N, W.
static func fru_exalines(controller, east_first: bool) -> Array:
	var names := ["ExawaveE", "ExawaveN", "ExawaveW"] if east_first else ["ExawaveW", "ExawaveN", "ExawaveE"]
	return names.map(func(n): return controller.find_child(n, false, false))


## An exaline's two seams as {foot, light} in FFXIV scenario-local space: "AB" and "CD".
static func fru_seams(exawave: Node3D) -> Dictionary:
	var out := {}
	for pair in [["AB", "WaveLightB"], ["CD", "WaveLightD"]]:
		var wave: Node3D = exawave.find_child(pair[1], true, false)
		var light_sim := -wave.global_transform.basis.z
		light_sim.y = 0
		var light := Vector3(light_sim.z, 0, -light_sim.x).normalized()
		var point := AnoMechWire.sim_to_local(wave.global_position)
		point.y = 0
		out[pair[0]] = {"foot": light * point.dot(light), "light": light}
	return out


static func _seam_error(a: Dictionary, b: Dictionary) -> float:
	return (a["foot"] - b["foot"]).length() + 10.0 * (1.0 - absf(a["light"].dot(b["light"])))


## The FRU-Sim controller placement that draws the host's layout: {position_index, rotation_index,
## mirrored, east_first, error (yalms), flips: per exaline {"AB": bool, "CD": bool}}, where a flip
## means that seam's light and dark run the other way. FRU-Sim's three exalines only come one way
## round, so half of AnoMech's layouts need the controller mirrored. Leaves it where it was.
static func match_layout(controller, m: Dictionary) -> Dictionary:
	var wanted := anomech_seams(m)
	var saved: Transform3D = controller.transform
	var best := {"error": INF}
	for mirrored in [false, true]:
		for position_index in 4:
			for rotation_index in 4:
				_place_controller(controller, position_index, rotation_index, mirrored)
				for east_first in [true, false]:
					var error := 0.0
					var flips := []
					var exalines := fru_exalines(controller, east_first)
					for group in GROUPS:
						var seams := fru_seams(exalines[group])
						var straight := _seam_error(seams["AB"], wanted[group][0]) + _seam_error(seams["CD"], wanted[group][1])
						var crossed := _seam_error(seams["AB"], wanted[group][1]) + _seam_error(seams["CD"], wanted[group][0])
						var ab: Dictionary = wanted[group][0] if straight <= crossed else wanted[group][1]
						var cd: Dictionary = wanted[group][1] if straight <= crossed else wanted[group][0]
						error += minf(straight, crossed)
						flips.append({"AB": seams["AB"]["light"].dot(ab["light"]) < 0.0,
							"CD": seams["CD"]["light"].dot(cd["light"]) < 0.0})
					if error < best["error"]:
						best = {"position_index": position_index, "rotation_index": rotation_index, "mirrored": mirrored,
							"east_first": east_first, "error": error, "flips": flips}
	controller.transform = saved
	return best


# FRU-Sim builds its exalines at FRU_STEP units to a roll, a little off its own run-speed scale;
# scaled to AnoMech's 5 yalms, with the pocket where AnoMech puts it.
static func _place_controller(controller, position_index: int, rotation_index: int, mirrored: bool) -> void:
	var fit := ANOMECH_STEP * AnoMechWire.SCALE / FRU_STEP
	var pocket: Vector3 = FRU_POSITIONS[position_index].normalized() * POCKET_DISTANCE * AnoMechWire.SCALE
	controller.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(FRU_ROTATIONS_DEG[rotation_index]))
		* Basis.from_scale(Vector3(fit, 1, -fit if mirrored else fit)), pocket)


## Puts FRU-Sim's ExawaveController on the host's layout and its exalines on the host's hits.
static func apply(controller, m: Dictionary) -> Dictionary:
	var layout := match_layout(controller, m)
	_place_controller(controller, layout["position_index"], layout["rotation_index"], layout["mirrored"])
	controller.set("east_first", layout["east_first"])
	controller.set("exawave_varaibles", {"pos": controller.position, "pos_index": layout["position_index"],
		"rota_y_rad": deg_to_rad(FRU_ROTATIONS_DEG[layout["rotation_index"]]), "east_first": layout["east_first"]})
	var exalines := fru_exalines(controller, layout["east_first"])
	for group in GROUPS:
		var exawave: Node3D = exalines[group]
		for suffix in ["AB", "CD"]:
			if layout["flips"][group][suffix]:
				for child in exawave.get_children():
					if child is Node3D and String(child.name).ends_with(suffix):
						child.rotate_y(PI)
		var player = exawave.get("exawave_anim")
		if player is AnimationPlayer and player.has_animation(EXALINE):
			var library: AnimationLibrary = player.get_animation_library("").duplicate()
			library.remove_animation(EXALINE)
			library.add_animation(EXALINE, retime_exaline(player.get_animation(EXALINE), group))
			player.remove_animation_library("")
			player.add_animation_library("", library)
	print("[AnoMech] Fulgent Blade on the host's rolls: %s, off by %.2f yalms" % [layout, layout["error"]])
	return layout


# ---- Timing ----------------------------------------------------------------------

## Where FRU-Sim's Fulgent Blade timeline starts on the host's clock: its exalines start as the
## host's strips do.
static func offset() -> float:
	return ANOMECH_STRIP_STARTS[0] - FRU_EXALINE_STARTS[0]


## When the host's strip group g deals hit h, on its run clock.
static func anomech_hit_time(group: int, hit: int) -> float:
	if hit == 0:
		return ANOMECH_STRIP_STARTS[group] + ANOMECH_FIRST_CAST
	return ANOMECH_ROLL_START + group * ANOMECH_GROUP_STEP + hit * ANOMECH_HIT_STEP


## The exaline animation's wave_hit cues for group g, in its own time, so each lands on the host's.
static func exaline_hit_times(group: int) -> Array:
	var start: float = offset() + FRU_EXALINE_STARTS[group]
	var out := []
	for hit in HITS:
		out.append(anomech_hit_time(group, hit) - start)
	return out


## A copy of FRU-Sim's exaline animation with its wave_hit cues on the host's hits.
static func retime_exaline(source: Animation, group: int) -> Animation:
	var timed: Animation = source.duplicate(true)
	var times := exaline_hit_times(group)
	for track in timed.get_track_count():
		if timed.track_get_type(track) != Animation.TYPE_METHOD:
			continue
		var cues := []
		for key in range(timed.track_get_key_count(track) - 1, -1, -1):
			var value: Dictionary = timed.track_get_key_value(track, key)
			if value.get("method") == &"wave_hit":
				cues.push_front(value)
				timed.track_remove_key(track, key)
		for i in (times.size() if not cues.is_empty() else 0):
			timed.track_insert_key(track, times[i], cues[mini(i, cues.size() - 1)])
	timed.length = maxf(timed.length, times[-1] + WAVE_HIT_LENGTH)
	return timed


# ---- Akh Morn ------------------------------------------------------------------

## [left, right] role keys, as the host picks them: of the four furthest to Pandora's left and
## right, by bearing off her facing (she faces the main tank).
static func akh_morn_targets(party: Dictionary, m: Dictionary) -> Array:
	if not party.has("t1"):
		return []
	var tank := AnoMechWire.sim_to_local(party["t1"].global_position)
	var facing := atan2(tank.x, tank.z)
	var keys := party.keys()
	var bearing := func(key) -> float:
		var p := AnoMechWire.sim_to_local(party[key].global_position)
		return wrapf(atan2(p.x, p.z) - facing, -PI, PI)
	keys.sort_custom(func(a, b): return bearing.call(a) < bearing.call(b))
	var half := mini(4, keys.size())
	var right: String = keys[mini(int(m["AkhMornRightPick"]), half - 1)]
	var left: String = keys[keys.size() - 1 - mini(int(m["AkhMornLeftPick"]), half - 1)]
	return [left, right]
