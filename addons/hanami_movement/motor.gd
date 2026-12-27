extends RefCounted
## One motor per CharacterBody3D. Coordinate convention: Y up, forward along -Z.
## Input, camera, visuals and collision shape belong to the host project.
const Strafe = preload("strafe.gd")

var run_speed := 4.85
var sprint_speed := 7.55
var acceleration := 32.0
var air_acceleration := 9.0
var jump_speed := 5.57
var gravity := 16.8
var coyote_time := 0.125
var auto_hop := true

var flow := Strafe.new()
var slide_remaining := 0.0
var _slide_cooldown := 0.0
var _slide_dir := Vector3.ZERO
var _slide_grace := 0.0
var _slide_speed := 0.0
var _ground_grace := 0.0
var _low_time := 0.0
var _held_jump := false
var _air_turn := false


## Drop transient movement state, preserving tunables. Clear body.velocity separately.
func reset() -> void:
	flow = Strafe.new()
	slide_remaining = 0.0
	_slide_cooldown = 0.0
	_slide_dir = Vector3.ZERO
	_slide_grace = 0.0
	_slide_speed = 0.0
	_ground_grace = 0.0
	_low_time = 0.0
	_held_jump = false
	_air_turn = false


## Computes requested velocity before collision. Use resolve_contacts after moving.
## For a keyboard, move = Vector2(D - A, S - W). Yaw is in radians.
func integrate(dt: float, velocity: Vector3, grounded: bool, move: Vector2,
		yaw: float, low: bool, jump: bool, sprint := false, tap_packet := 0) -> Vector3:
	assert(dt > 0.0)
	move = move.limit_length(1.0)
	var wish := Basis(Vector3.UP, yaw) * Vector3(move.x, 0.0, move.y)
	var horizontal := Vector3(velocity.x, 0.0, velocity.z)
	var vertical := velocity.y
	flow.start_frame(dt, move, tap_packet, jump and not _held_jump)
	_held_jump = jump
	_ground_grace = coyote_time if grounded else maxf(0.0, _ground_grace - dt)
	_low_time = _low_time + dt if low else 0.0
	_slide_cooldown = maxf(0.0, _slide_cooldown - dt)
	_slide_grace = maxf(0.0, _slide_grace - dt)
	var can_hop := low and wish.length() > 0.15 and flow.blocked <= 0.0
	if (grounded and _low_time > 0.05 and _low_time < 0.25
			and _slide_cooldown <= 0.0 and flow.land <= 0.0
			and flow.blocked <= 0.0 and horizontal.length() > 2.9):
		slide_remaining = 0.78
		_slide_cooldown = 0.84
		_slide_dir = horizontal.normalized()
	if slide_remaining > 0.0:
		_slide_grace = 0.16
		_slide_speed = horizontal.length()
		slide_remaining = maxf(0.0, slide_remaining - dt)
		if not low and slide_remaining < 0.55:
			slide_remaining = 0.0

	var speed := sprint_speed if sprint and move.y < -0.4 else run_speed
	if low:
		speed = 2.19
	if move.y > 0.2:
		speed *= 0.81
	if not grounded:
		vertical -= gravity * dt
	if (grounded or _ground_grace > 0.0) and (flow.buffer > 0.0 or (can_hop and jump and auto_hop)):
		var from_slide := _slide_grace > 0.0
		var launch_speed := horizontal.length()
		if from_slide and slide_remaining <= 0.0 and launch_speed > 1.0:
			launch_speed = maxf(launch_speed, _slide_speed)
		launch_speed = flow.launch(yaw, move, can_hop, from_slide, launch_speed, flow.buffer > 0.0)
		_air_turn = from_slide or can_hop
		if _air_turn:
			var heading := wish.normalized() if wish.length() > 0.1 else Vector3.FORWARD.rotated(Vector3.UP, yaw)
			horizontal = heading * launch_speed
		vertical = Strafe.LOW_RISE if can_hop else jump_speed
		slide_remaining = 0.0
		_slide_grace = 0.0
		_ground_grace = 0.0
	elif not grounded:
		if flow.air > 0.0 and horizontal.length() > 2.5:
			if flow.tap != 0 or absf(angle_difference(flow.ref_yaw, yaw)) > 0.24:
				_air_turn = true
		if _air_turn and flow.blocked <= 0.0:
			horizontal = flow.steer(dt, horizontal, wish, move, yaw)
		else:
			horizontal = horizontal.move_toward(wish * speed, dt * air_acceleration)
	elif flow.land > 0.0 and can_hop:
		horizontal = horizontal.move_toward(wish.normalized() * flow.carry, dt * 7.0)
	elif slide_remaining > 0.0:
		_slide_dir = _slide_dir.lerp(wish, minf(1.0, 0.98 * dt)).normalized()
		horizontal = _slide_dir * (2.9 + slide_remaining * 8.1)
	else:
		horizontal = horizontal.move_toward(wish * speed, dt * acceleration)
	return Vector3(horizontal.x, vertical, horizontal.z)


## Wall contact takes priority on a simultaneous landing.
func resolve_contacts(landed: bool, wall: bool, velocity: Vector3) -> void:
	if wall:
		flow.wall()
		_slide_grace = 0.0
		slide_remaining = 0.0
		_air_turn = false
	elif landed:
		flow.touchdown(Vector2(velocity.x, velocity.z).length())
		_air_turn = false


## Call once per physics tick. This owns the tick's single move_and_slide call.
func step(body: CharacterBody3D, dt: float, move: Vector2, yaw: float,
		low: bool, jump: bool, sprint := false, tap_packet := 0) -> void:
	var grounded := body.is_on_floor()
	body.velocity = integrate(dt, body.velocity, grounded, move, yaw, low, jump, sprint, tap_packet)
	var falling := body.velocity.y < 0.0
	body.move_and_slide()
	resolve_contacts(falling and body.is_on_floor() and not grounded, body.is_on_wall(), body.velocity)
