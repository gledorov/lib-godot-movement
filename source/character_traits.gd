class_name CharacterTraits
extends Resource

@export var leg_length: float = 0.9:
	set(value):
		leg_length = value

		emit_changed()

@export_group("Movement", "move_")
@export var move_speed: float = 5
@export var move_acceleration: float = 10
@export var move_stand: float = 30
@export var move_jump: float = 100
