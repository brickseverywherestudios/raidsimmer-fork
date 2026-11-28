# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Apocalypse on an AnoMech host's rolls: who holds Dark Water for how long, where the lights start
## and which way they turn, Spirit Taker's target, Darkest Dance, and the host's times. From
## FruP3ApocalypseState and its Scenario in AnoMech.
class_name AnoMechApocalypse
extends RefCounted

const MESSAGE := "fruP3ApocalypseAiReplayState"
const LANDING_MESSAGE := "fruP3ApocalypseDanceLandingUpdate"
const SCENE := "res://scenes/p3/p3_apoc_main.tscn"
const ANIMATION := "apoc"
const LIGHTS_ANIMATION := "light_sequence"

# FRU-Sim's timeline calls at the host's run times, when the host decides each. Both start at 0.
const CUES := {
	"hide_stack_markers": [12.3],
	"short_lock_cd": [17.8],
	"start_apoc": [22.1],
	"short_water_hit": [22.8],
	"spirit_taker_hit": [24.8],
	"eruption_hit": [36.0],
	"med_lock_cd": [35.8],
	"med_water_hit": [41.8],
	"snapshot_jump": [44.0],
	"start_jump": [45.1],
	"kb_hit": [46.8],
	"long_water_hit": [50.8],
}
# The lights' own timeline (ApocLights' light_sequence), started by start_apoc: the rings pulse
# with the host's light beats and go off with its waves.
const LIGHT_CUES := {
	"pulse_rings": [22.1, 24.1, 26.1, 28.1, 30.1, 32.1],
	"hit_rings": [33.3, 35.3, 37.3, 39.3, 41.3, 43.3],
}

# Darkest Dance goes at whoever stands farthest when it is cast: drawn as the host casts it.
const DARKEST_DANCE := 40182
const SPIRIT_TAKER := 40289


static func action_shapes() -> Dictionary:
	return {DARKEST_DANCE: {"shape": "circle_on_target", "radius": 16.0, "lifetime": 0.3, "color": Color.REBECCA_PURPLE,
		"fail": [1, 1, "Darkest Dance (Oracle Jump)"]}}


## The FRU-Sim state the host's rolls make: {water_order (seats, two each without water, then short,
## medium, long, as apoc_seq deals its debuffs), arena_rotation_deg, cw_light, spirit_target};
## {} if they aren't a possible run.
static func state(m: Dictionary) -> Dictionary:
	var durations = m.get("WaterDurations", [])
	var rotation := int(m.get("Rotation", -1))
	if not (durations is Array) or durations.size() != 8 or rotation < 0 or rotation > 3:
		return {}
	var order := []
	for duration in 4:
		for role in 8:
			if int(durations[role]) == duration:
				order.append(AnoMechWire.role_key(role))
	var spirit := AnoMechWire.role_key(AnoMechWire.parse_role(m.get("SpiritTakerTarget", -1)))
	if order.size() != 8 or spirit == "":
		return {}
	for duration in 4:
		if order.slice(duration * 2, duration * 2 + 2).any(func(key): return int(durations[AnoMechWire.party_role(key)]) != duration):
			return {}
	return {"water_order": order, "arena_rotation_deg": 45 * rotation, "cw_light": bool(m.get("Clockwise", false)),
		"spirit_target": spirit}


## Turns FRU-Sim's Apocalypse (apoc_seq, after its instantiate_party) to the host's lights, and
## puts its lights' timeline on the host's times.
static func apply(seq, s: Dictionary) -> void:
	seq.arena_rotation_deg = s["arena_rotation_deg"]
	seq.special_markers.rotation.y = deg_to_rad(-s["arena_rotation_deg"])
	seq.cw_light = s["cw_light"]
	var lights: AnimationPlayer = seq.apoc_lights.apoc_lights_anim
	AnoMechTimeline.use(lights, LIGHTS_ANIMATION,
		AnoMechTimeline.retime(lights.get_animation(LIGHTS_ANIMATION), LIGHT_CUES, CUES["start_apoc"][0]))
	print("[AnoMech] Apocalypse on the host's rolls: ", s)
