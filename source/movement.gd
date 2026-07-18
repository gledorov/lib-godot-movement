@tool
class_name Character3D
extends RigidBody3D


@export var traits: CharacterTraits:
	set(value):
		if traits:
			if traits.changed.is_connected(traits_changed):
				traits.changed.disconnect(traits_changed)
		traits = value
		traits.changed.connect(traits_changed)
		traits_changed()


var _col: CollisionShape3D
var _shape: SphereShape3D
var _leg: ShapeCast3D
var _leg_shape: SphereShape3D


func _init():
	_shape = SphereShape3D.new()
	_leg_shape = SphereShape3D.new()

	if _col:
		_col.queue_free()
	_col = CollisionShape3D.new()
	add_child(_col, false, Node.INTERNAL_MODE_BACK)
	_col.shape = _shape

	if _leg:
		_leg.queue_free()
	_leg = ShapeCast3D.new()
	add_child(_leg, false, Node.INTERNAL_MODE_BACK)
	_leg.shape = _leg_shape

	traits_changed()


func _enter_tree():
	pass


func _exit_tree():
	pass


func _ready():
	pass


func _physics_process(_delta: float):
	#angular_velocity = Vector3.ZERO
	#apply_torque(5 * global_basis.y.cross(-get_gravity().normalized()))

	if _leg.is_colliding():
		var surface := _leg.get_collider(0)
		var leg_col_pos := _leg.get_collision_point(0)

		var surface_velocity := Vector3.ZERO
		if surface is RigidBody3D or surface is PhysicalBone3D:
			surface_velocity = get_body_point_velocity(surface, leg_col_pos - surface.global_position)

		var relative_velocity := surface_velocity - linear_velocity
		var spring_force := relative_velocity
		spring_force *= traits.move_jump if Input.is_action_pressed("jump") else traits.move_stand
		apply_central_force(spring_force * relative_velocity)
		#angular_velocity = Vector3.ZERO
		#apply_torque(5 * global_basis.y.cross(relative_velocity.normalized()))

		if surface is RigidBody3D or surface is PhysicalBone3D:
			surface.apply_force(-spring_force * relative_velocity, leg_col_pos - surface.global_position)


func _integrate_forces(_state: PhysicsDirectBodyState3D):
	pass


func _process(_delta: float):
	pass


func traits_changed():
	var t: CharacterTraits
	if traits:
		t = traits
	else:
		t = CharacterTraits.new()
	_col.position = Vector3(0, t.leg_length, 0)
	_shape.radius = t.radius
	_leg.position = Vector3(0, t.leg_length, 0)
	_leg.target_position = Vector3(0, -t.leg_length + t.radius, 0)
	_leg_shape.radius = t.radius - 0.01


func get_body_point_velocity(body: RigidBody3D, point: Vector3) -> Vector3:
	return body.linear_velocity + body.angular_velocity.cross(point)
