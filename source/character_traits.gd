class_name CharacterTraits
extends Resource


@export_group("Size")
@export var height: float = 1.8:
	set(value):
		height = value
		if height < 2 * radius:
			radius = height / 2
		emit_changed()

@export var radius: float = 0.2:
	set(value):
		radius = value
		if 2 * radius > height:
			height = 2 * radius
		emit_changed()

@export var leg_length: float = 0.9:
	set(value):
		leg_length = value

		emit_changed()

@export_group("Movement", "move_")
@export var move_speed: float = 5
@export var move_acceleration: float = 10
@export var move_stand: float = 30
@export var move_jump: float = 100
