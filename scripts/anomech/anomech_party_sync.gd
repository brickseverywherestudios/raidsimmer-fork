# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Added to an arena scene by AnoMechNet while in a session: puts every other seat where the
## AnoMech host has it (other players from their poses, the host's bots from its packets), and
## hands AnoMechNet this client's own pose.
class_name AnoMechPartySync
extends Node

# A seat not heard from for this long goes back to FRU-Sim's own bot.
const STALE_MS := 1500
# How far ahead of its last pose a seat is carried at its velocity.
const MAX_EXTRAPOLATE := 0.25
const RUNNING_SPEED := 0.5
# AnoMech's carry (ForcedMove.Carry): it starts after a moment and settles 0.9s in.
const CARRY_START := 0.2
const CARRY_SECONDS := 0.7


func _ready() -> void:
	# After the bots' own _physics_process, so the host's position wins.
	process_physics_priority = 100
	AnoMechNet.pose_provider = _own_pose
	AnoMechNet.forced_move.connect(_on_forced_move)
	AnoMechNet.pushed.connect(_on_pushed)


# The host moved this client's own character (a rewind, a teleport).
func _on_forced_move(kind: String, position: Vector3) -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayableCharacter
	if player == null:
		return
	if kind == "teleport":
		player.global_position = Vector3(position.x, 0.0, position.z)
		return
	await get_tree().create_timer(CARRY_START).timeout
	if is_instance_valid(player):
		player.slide(Vector2(position.x, position.z), CARRY_SECONDS)


var _push_tween: Tween


# The host's knockback or push of this client's own character: the host decided it, so a
# knockback immunity FRU-Sim shows doesn't stop it (the host doesn't know of it). AnoMech slides
# a pushed character easing out from about twice its average speed, and holds its walk meanwhile.
func _on_pushed(from: Variant, direction: Vector3, distance: float, seconds: float) -> void:
	var player := get_tree().get_first_node_in_group("player") as PlayableCharacter
	if player == null:
		return
	var start := Vector2(player.global_position.x, player.global_position.z)
	var along := Vector2(direction.x, direction.z)
	if from is Vector3:
		along = start - Vector2(from.x, from.z)
	if along.length() < 0.001:
		return
	var end := start + along.normalized() * distance
	if _push_tween != null and _push_tween.is_valid():
		_push_tween.kill()
	player.reset_movement()
	player.sliding = true
	_push_tween = create_tween()
	_push_tween.tween_property(player, "global_position", Vector3(end.x, 0.0, end.y), maxf(seconds, 0.01)) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_push_tween.finished.connect(func():
		if is_instance_valid(player):
			player.sliding = false)


func _exit_tree() -> void:
	if AnoMechNet.pose_provider == Callable(self, "_own_pose"):
		AnoMechNet.pose_provider = Callable()


func _own_pose() -> Dictionary:
	var player := get_tree().get_first_node_in_group("player") as PlayableCharacter
	if player == null or player.model == null:
		return {}
	var forward := -player.model.global_transform.basis.z
	forward.y = 0
	return {
		"position": player.global_position,
		"facing": forward.normalized() if forward.length() > 0.001 else Vector3.RIGHT,
		"velocity": Vector3(player.velocity.x, 0, player.velocity.z),
		"jumping": not player.is_on_floor(),
	}


# The dropdowns along the top that AnoMechHostSetup sets from the host's lobby: while seated they
# show the host's choices and can't be changed here (they'd only drift from the host's run).
const HOST_CONTROLS := ["RoleSelectButton", "StratSelectButton", "DebuffSelectButton",
	"SequenceSelectButton", "SequenceSelectButton2", "P5SubSequenceSelectButton"]
const HOST_CONTROLS_TOOLTIP := "Set by the AnoMech host while you're in its session"
var _locked := false
var _lock_timer := 0.0


func _process(delta: float) -> void:
	_lock_timer -= delta
	if _lock_timer > 0.0:
		return
	_lock_timer = 0.3
	var lock := AnoMechNet.holds_seat()
	if lock == _locked:
		return
	_locked = lock
	var scene := get_tree().current_scene
	var shown := []
	for name in HOST_CONTROLS:
		var control := scene.find_child(name, true, false) as BaseButton if scene != null else null
		if control != null:
			control.disabled = lock
			control.tooltip_text = HOST_CONTROLS_TOOLTIP if lock else ""
			if control is OptionButton and control.visible:
				shown.append("%s=%s" % [name, control.get_item_text(control.selected) if control.selected >= 0 else "-"])
	if AnoMechNet.debug_log:
		print("[AnoMech] %s %s: %s" % ["locked" if lock else "unlocked", scene.scene_file_path if scene else "", ", ".join(shown)])


func _physics_process(_delta: float) -> void:
	if not AnoMechNet.is_joined() or not AnoMechNet.entered:
		return
	var layer := get_tree().get_first_node_in_group("characters_layer")
	if layer == null:
		return
	var now := Time.get_ticks_msec()
	for character in layer.get_children():
		if not (character is PlayableCharacter) or character.is_player():
			continue
		var pose: Dictionary = AnoMechNet.seat_poses.get(character.get_role(), {})
		if pose.is_empty() or now - int(pose["at"]) > STALE_MS:
			continue
		var age := minf((now - int(pose["at"])) / 1000.0, MAX_EXTRAPOLATE)
		_place(character, pose["position"] + pose["velocity"] * age, pose)


func _place(character: PlayableCharacter, target: Vector3, pose: Dictionary) -> void:
	character.global_position = Vector3(target.x, 0.0, target.z)
	character.velocity = Vector3.ZERO
	character.at_target = true
	if character.model == null:
		return
	var facing: Vector3 = pose["facing"]
	character.model.look_at(character.global_position + facing * 10.0)
	character.model.scale = Vector3.ONE * character.model_scale
	var moving: bool = pose["velocity"].length() > RUNNING_SPEED
	if character.xiv_model:
		character.anim_tree.set("parameters/conditions/running", moving)
		character.anim_tree.set("parameters/conditions/idle", not moving)
	else:
		character.anim_tree.set("parameters/IWR/blend_position", Vector2(0, -1) if moving else Vector2.ZERO)
