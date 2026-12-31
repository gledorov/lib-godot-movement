@tool
class_name Character3D
extends RigidBody3D


@export var capsule_shape: CapsuleShape3D:
	set(value):
		if capsule_shape:
			capsule_shape.changed.disconnect(_on_shape_changed)
		capsule_shape = value
		if capsule_shape:
			capsule_shape.changed.connect(_on_shape_changed)
		_on_shape_changed()

#@export var traits: CharacterTraits:
	#set(value):
		#if traits:
			#if traits.changed.is_connected(traits_changed):
				#traits.changed.disconnect(traits_changed)
		#traits = value
		#traits.changed.connect(traits_changed)
		#traits_changed()

var move_acceleration: float = 25
var input_look: Vector2
var leg_stiffness: float = 300
var leg_damping: float = 35
var jump_acceleration: float = 50

var _sphere_shape: SphereShape3D
var _leg: ShapeCast3D
var _head: ShapeCast3D


func _ready():
	_on_shape_changed()


func _physics_process(_delta: float):
	if Engine.is_editor_hint():
		return

	_turn()
	_move()

	if Input.is_action_pressed("jump"):
		_jump()
	else:
		_stand()


## Set some values when the characters shape changes.
func _on_shape_changed():
	if not is_node_ready():
		return

	_sphere_shape = SphereShape3D.new()
	_sphere_shape.radius = capsule_shape.radius

	var collision_shapes: Array[CollisionShape3D]
	collision_shapes.assign(find_children("*", "CollisionShape3D"))
	collision_shapes[0].shape = _sphere_shape

	var casts: Array[ShapeCast3D]
	casts.assign(find_children("*", "ShapeCast3D"))
	_leg = casts[0]
	_head = casts[1]
	for i in casts.size():
		var up := Vector3.UP
		var h := capsule_shape.height / 2
		var r := capsule_shape.radius
		casts[i].shape = _sphere_shape
		casts[i].target_position = (up * h - up * r) * (i * 2 - 1)


#func traits_changed():
	#var t: CharacterTraits
	#if traits:
		#t = traits
	#else:
		#t = CharacterTraits.new()
	#_col.position = Vector3(0, t.leg_length, 0)
	#_shape.radius = t.radius
	#_leg.position = Vector3(0, t.leg_length, 0)
	#_leg.target_position = Vector3(0, -t.leg_length + t.radius, 0)
	#_leg_shape.radius = t.radius - 0.01


## Hookes law F = -kx -bv.
func spring(displacement, velocity, stiffness, damping):
	return -displacement * stiffness - velocity * damping


func get_linear_velocity_of(body: RID) -> Vector3:
	return PhysicsServer3D.body_get_state(body, PhysicsServer3D.BODY_STATE_LINEAR_VELOCITY)


func get_angular_velocity_of(body: RID) -> Vector3:
	return PhysicsServer3D.body_get_state(body, PhysicsServer3D.BODY_STATE_ANGULAR_VELOCITY)


## Velocity of a point offset in global coordinates.
func get_velocity_of(body: RID, point: Vector3) -> Vector3:
	return get_linear_velocity_of(body) + get_angular_velocity_of(body).cross(point)


func _turn():

	if Engine.is_editor_hint():
		return

	var delta := get_physics_process_delta_time()
	var relative_angular_vel = angular_velocity - get_angular_velocity_of(_leg.get_collider_rid(0)) if _leg.is_colliding() else Vector3.ZERO
	apply_torque(global_basis.y * input_look.x * mass / delta)
	#apply_torque(
			#spring(relative_angular_velocity,
			#relative_angular_velocity, 1, 1) * mass)
	input_look.x = 0


## Upright standing and leg spring.
func _stand():

	if Engine.is_editor_hint():
		return

	if not _leg.is_colliding():
		return

	var up := global_basis.y
	var col := _leg.get_collider(0)
	var g := -get_gravity()
	#var g := get_acceleration_of(_leg.get_collider_rid(0), _leg.get_collision_point(0) - col.global_position)

	# Exit before math breaks.
	#if not g:
		#return

	apply_torque(spring(global_basis.y.cross(-g), angular_velocity, 1, 1))

	apply_force(g * mass) # Cancel out gravity when standing since we are doing our own spring physics.
	var leg_length := _leg.target_position.length() * _leg.get_closest_collision_safe_fraction() + capsule_shape.radius
	var leg_displacement := leg_length - (capsule_shape.height / 2 - 0.05)
	#var leg_displacement: float = leg_length - leg_target_length_crouch if Input.is_action_pressed("crouch") else leg_target_length_stand

	var force: Vector3 = spring(
			up * leg_displacement,
			linear_velocity.project(up),
			leg_stiffness, leg_damping)
	apply_force(force)

	# Equal and oppisite force.
	if col.has_method("apply_force"):
		col.apply_force(-force)


## Horizontal movement.
func _move():

	if Engine.is_editor_hint():
		return

	# Movement is not possible when there is nothing for the legs to push of.
	if not _leg.is_colliding():
		return

	var input := Input.get_vector(
			"strafe_left", "strafe_right",
			"move_forward", "move_backward").limit_length()

	var up := global_basis.y
	var right := global_basis.x
	var forward := global_basis.z
	var col := _leg.get_collider(0)
	var col_rid := _leg.get_collider_rid(0)
	var col_point := _leg.get_collision_point(0)
	var col_normal := _leg.get_collision_normal(0)
	var g := -get_gravity()
	#var g := get_acceleration_of(col_rid, col_point - col.global_position)

	var point_vel := get_velocity_of(col_rid, col_point - col.global_position)
	var relative_h_velocity := slide(slide(linear_velocity, col_normal, up) - slide(point_vel, col_normal, up), col_normal, up)

	var force := Vector3.ZERO
	if input:
		#var move_dir := (right * input.x + forward * input.y).limit_length()
		var move_dir := slide(right * input.x + forward * input.y, col_normal, up).normalized() * input.length()
		var target_vel: Vector3 = move_dir * (2 if Input.is_action_pressed("crouch") else 6)
		#force = slide(velocity_target - linear_velocity, col_normal, up)
		force = target_vel - relative_h_velocity
	else:
		force -= relative_h_velocity

	force = force.limit_length() * move_acceleration * mass
	apply_force(force)
	if col.has_method("apply_force"):
		col.apply_force(-force)


## Pushes the player up and any surfaces downwards.
func _jump():

	if Engine.is_editor_hint():
		return

	# Jumping is not possible when there is nothing for the legs to push of.
	if not _leg.is_colliding():
		return

	# Calculate upwards force.
	var up := global_basis.y
	var force := up * mass * jump_acceleration
	apply_force(force)

	# Push the surface with equal force in the opposite direction.
	var col := _leg.get_collider(0)
	if col.has_method("apply_force"):
		var col_point := _leg.get_collision_point(0)
		col.apply_force(-force, col_point - col.global_position)


## Similar to Vector3.slide()
## Returns a new vector resulting from sliding v along d onto a plane with normal n.
## See also Vector3.project().
## Note: The vector n must be normalized. See also normalized().
func slide(v: Vector3, n: Vector3, d: Vector3) -> Vector3:
	var denom = n.dot(d)
	if is_zero_approx(denom):
		return v # or handle: direction parallel to plane -> no intersection
	var t = -n.dot(v) / denom
	return v + d * t
