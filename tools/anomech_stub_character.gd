# This file is released under "GNU General Public License 3.0".
# Please see the LICENSE file that should have been included as part of this package.

## A PlayableCharacter without a model scene, for headless tests of AnoMechPartySync.
extends PlayableCharacter


func setup(key: String, player: bool) -> void:
	role_key = key
	is_player_character = player
	if player:
		add_to_group("player")


func _ready() -> void:
	model = Node3D.new()
	add_child(model)
	anim_tree = AnimationTree.new()
	model.add_child(anim_tree)
	xiv_model = true
	var shape := CollisionShape3D.new()
	shape.shape = CapsuleShape3D.new()
	add_child(shape)


func _physics_process(_delta: float) -> void:
	pass
