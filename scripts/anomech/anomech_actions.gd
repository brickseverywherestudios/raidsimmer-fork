# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## Draws an AnoMech host's own hits of some actions as its packets show them: the ones aimed at
## whoever stood nearest or furthest at that moment, where FRU-Sim's own pick could differ from
## the host's. Each is drawn where the host's caster stood, the way it faced.
class_name AnoMechActions
extends Node

## Emitted for each hit drawn: action id, its shape, and where and which way (FRU-Sim space).
signal drawn(action_id: int, shape: String, at: Vector2, toward: Vector2)

## action id -> {shape: "line" | "cone" | "circle" (on its caster) | "circle_on_target", width, length, angle (cone, degrees),
## radius (circle), lifetime, color, fail: [min, max, name], fail_on_targets: the fail check names
## the host's targets, on_cast: drawn from its cast instead, with the fail check as its bar ends,
## when the host decides who it hits (its effect only goes out after)}.
var shapes := {}


static func attach(parent: Node, action_shapes: Dictionary) -> AnoMechActions:
	var actions := AnoMechActions.new()
	actions.name = "AnoMechActions"
	actions.shapes = action_shapes
	parent.add_child(actions)
	return actions


func _ready() -> void:
	AnoMechNet.host_action.connect(_on_host_action)


func _on_host_action(kind: String, action_id: int, position: Vector3, facing: Vector3, targets: Array, packet: Dictionary) -> void:
	if not shapes.has(action_id):
		return
	var shape: Dictionary = shapes[action_id]
	if kind != ("cast" if shape.get("on_cast", false) else "effect"):
		return
	var aoe = get_tree().get_first_node_in_group("ground_aoe_controller")
	if aoe == null:
		return
	var at := Vector2(position.x, position.z)
	var toward := Vector2(facing.x, facing.z).normalized()
	var hit := []
	for key in targets:
		var character := character_for(key)
		if character != null:
			hit.append(character)
	var fail: Array = shape.get("fail", []).duplicate()
	if shape.get("fail_on_targets", false) and not fail.is_empty():
		fail[0] = hit.size()
		fail[1] = hit.size()
		fail.append(hit)
	match shape["shape"]:
		"line":
			var target: Vector2 = at + toward * float(shape["length"])
			if kind == "cast":
				var bar := maxf(float(packet.get("CastTime", 0.0)), 0.05)
				aoe.spawn_line(at, shape["width"], shape["length"], target, bar, shape["color"], fail, true)
				aoe.spawn_line(at, shape["width"], shape["length"], target, shape["lifetime"], shape["color"])
			else:
				aoe.spawn_line(at, shape["width"], shape["length"], target, shape["lifetime"], shape["color"], fail)
		"circle":
			aoe.spawn_circle(at, shape["radius"], shape["lifetime"], shape["color"], fail)
		"cone":
			aoe.spawn_cone(at, shape["angle"], shape["length"], at + toward * shape["length"],
				shape["lifetime"], shape["color"], fail)
		"circle_on_target":
			for character in hit:
				var spot := Vector2(character.global_position.x, character.global_position.z)
				aoe.spawn_circle(spot, shape["radius"], shape["lifetime"], shape["color"], fail)
				drawn.emit(action_id, "circle_on_target", spot, toward)
			return
	drawn.emit(action_id, shape["shape"], at, toward)


## The party member in seat `key` (t1, m2...), or null.
func character_for(key: String) -> Node3D:
	var layer := get_tree().get_first_node_in_group("characters_layer")
	if layer == null or key == "":
		return null
	for character in layer.get_children():
		if character.has_method("get_role") and character.get_role() == key:
			return character
	return null
