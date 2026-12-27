extends SceneTree
## Usage: godot --headless --path . --script tests/run.gd
const Motor = preload("res://addons/hanami_movement/motor.gd")
const Flow = preload("res://addons/hanami_movement/strafe.gd")
var passed := 0
var failed := 0


func check(value: bool, description: String) -> void:
	if value:
		passed += 1
		print("PASS ", description)
	else:
		failed += 1
		push_error(description)


func _initialize() -> void:
	for hz in [30,60,120]:
		physics(1.0/hz, "%d Hz  " % hz)
	input_packets()
	run_body.call_deferred()


func physics(dt: float, label: String) -> void:
	var motor := Motor.new()
	var v := Vector3.ZERO
	var forward := Vector2.UP
	var moving := Vector3.FORWARD * 6.0
	for frame in roundi(0.5/dt):
		v = motor.integrate(dt,v,true,Vector2(1,-1),0,false,false)
	check(is_equal_approx(v.length(),motor.run_speed), label+"diagonal speed is normalized")
	motor.reset()
	v = motor.integrate(dt,Vector3.ZERO,true,Vector2.ZERO,0,true,true)
	check(is_equal_approx(v.y,motor.jump_speed) and v.x == 0 and v.z == 0, label+"no horizontal boost at rest")
	motor.reset()
	v = motor.integrate(dt,moving,true,forward,0,true,true)
	check(is_equal_approx(-v.z,Flow.BASE) and is_equal_approx(v.y,Flow.LOW_RISE), label+"low launch")
	v = motor.integrate(dt,v,false,forward,PI,true,true)
	check(motor.flow.ts_count == 1 and is_equal_approx(v.z,Flow.BASE), label+"TS reverses 180 degrees without speed loss")
	motor.reset()
	v = motor.integrate(dt,moving,true,forward,0,true,true)
	v = motor.integrate(dt,v,false,Vector2(-1,-1),0,true,true)
	check(v.x < -9.59 and motor.flow.lurch_count == 1,label+"lurch redirects held forward input")
	for frame in ceili(0.1/dt):
		v = motor.integrate(dt,v,false,Vector2(1,-1),0,true,false)
	check(v.x > 9.59 and motor.flow.rs_count == 1, label+"RS finishes in the opposite direction")
	motor.resolve_contacts(true,true,Vector3.ZERO)
	check(motor.flow.hops == 0 and motor.flow.blocked > 0.0, label+"wall has priority over landing")
	motor.reset()
	v = motor.integrate(dt,moving,true,forward,0,false,false)
	v = motor.integrate(dt,v,false,forward,0,false,true)
	check(is_equal_approx(v.y,motor.jump_speed), label+"coyote jump")
	motor.reset()
	v = motor.integrate(dt,moving,false,forward,0,false,true)
	for frame in ceili(0.21/dt):
		v = motor.integrate(dt,v,false,forward,0,false,true)
	v = motor.integrate(dt,Vector3.ZERO,true,forward,0,false,true)
	check(v.y == 0, label+"expired input cannot trigger an ordinary jump")
	motor.reset()
	v = moving
	for frame in ceili(0.12/dt):
		v = motor.integrate(dt,v,true,forward,0,true,false)
	check(motor.slide_remaining > 0 and v.length() > 7.0, label+"slide accelerates a moving body")
	motor.reset()
	motor.auto_hop = false
	v = motor.integrate(dt,moving,true,forward,0,true,true)
	motor.resolve_contacts(true,false,v)
	v = motor.integrate(dt,Vector3.FORWARD*Flow.BASE,true,forward,0,true,true)
	check(v.y == 0.0, label+"manual mode requires a fresh jump edge")
	motor.reset()
	check(not motor.auto_hop and motor.flow.hops == 0,label+"reset preserves configuration")
	v = motor.integrate(dt,moving,true,forward,0,true,true)
	for hop in 6:
		var turn := PI if hop % 2 == 0 else 0.0
		v = motor.integrate(dt,v,false,forward,turn,true,false)
		v = motor.integrate(dt,v,false,forward,turn,true,true)
		v.y = 0.0
		motor.resolve_contacts(true,false,v)
		v = motor.integrate(dt,v,true,forward,turn,true,false)
	check(motor.flow.timed_count == 6 and motor.flow.hops == 7, label+"buffered presses count once per landing")
	check(is_equal_approx(absf(v.z),Flow.CAP),label+"turn and timing bonuses stop at the cap")


func input_packets() -> void:
	var flow := Flow.new()
	var packet := (10 << 15) | (Flow.LEFT << 12)
	flow.start_frame(0.016,Vector2.ZERO,packet,false)
	check(flow.tap == Flow.LEFT, "short direction tap survives sampling")
	flow.start_frame(0.016,Vector2.ZERO,packet,false)
	check(flow.tap == 0, "repeated input serial is ignored")
	flow.start_frame(0.016,Vector2.ZERO,(11 << 15) | (7 << 12),false)
	check(flow.tap == 0,"invalid direction is ignored")


func run_body() -> void:
	var fixture := Node3D.new()
	root.add_child(fixture)
	for data in [[Vector3(0,-0.5,0),Vector3(20,1,20)], [Vector3(0,1,-5),Vector3(10,2,0.4)]]:
		var wall := StaticBody3D.new()
		fixture.add_child(wall)
		wall.position = data[0]
		var box := CollisionShape3D.new()
		box.shape = BoxShape3D.new()
		box.shape.size = data[1]
		wall.add_child(box)
	var body := CharacterBody3D.new()
	var hull := CollisionShape3D.new()
	hull.shape = CapsuleShape3D.new()
	hull.shape.height = 1.6
	hull.shape.radius = 0.3
	hull.position.y = 0.8
	body.add_child(hull)
	fixture.add_child(body)
	var motor := Motor.new()
	var hops := 0
	var contact := false
	for tick in 90:
		await physics_frame
		motor.step(body,1.0/Engine.physics_ticks_per_second,Vector2.UP,0,true,tick > 4)
		hops = maxi(hops,motor.flow.hops)
		contact = contact or body.is_on_wall()
	check(hops >= 2, "CharacterBody3D auto-hop after real floor contact")
	check(contact and body.position.z >= -4.51 and motor.flow.hops == 0, "wall blocks the player and resets the chain")
	fixture.queue_free()
	print("Hanami Movement  /  %d passed, %d failed" % [passed,failed])
	quit(1 if failed else 0)
