extends Node3D

const Motor = preload("res://addons/hanami_movement/motor.gd")
const PanelUI = preload("res://demo/telemetry.gd")
const INK = Color("192945")
const AQUA = Color("64f9db")
const CORAL = Color("ff7856")
var pilot := CharacterBody3D.new()
var eye := Camera3D.new()
var motor := Motor.new()
var ui := PanelUI.new()
var speed := 0.0
var best := 0.0
var yaw := 0.0
var pitch := -0.09
var tick := 0
var preview := "preview" in OS.get_cmdline_user_args()
var gates: Array[Vector2] = []
var next_gate := 0
var elapsed := 0.0
var running := false
var mats := {}


func box(pos: Vector3, size: Vector3, colour: Color, solid := false) -> MeshInstance3D:
	var cube := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	cube.mesh = mesh
	if not mats.has(colour):
		var material := StandardMaterial3D.new()
		material.albedo_color = colour
		if colour in [AQUA, CORAL]:
			material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mats[colour] = material
	cube.material_override = mats[colour]
	add_child(cube)
	cube.position = pos
	if solid:
		var wall := StaticBody3D.new()
		var hull := CollisionShape3D.new()
		hull.shape = BoxShape3D.new()
		hull.shape.size = size
		cube.add_child(wall)
		wall.add_child(hull)
	return cube


func track() -> void:
	var world := WorldEnvironment.new()
	var env := Environment.new()
	world.environment = env
	add_child(world)
	env.background_mode = Environment.BG_SKY
	env.sky = Sky.new()
	var sky := ProceduralSkyMaterial.new()
	sky.sky_top_color = Color("386bc2")
	sky.sky_horizon_color = Color("ffd3ae")
	sky.sky_curve = 0.22
	sky.ground_horizon_color = sky.sky_horizon_color
	sky.ground_bottom_color = Color("685e96")
	env.sky.sky_material = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("d4dafa")
	env.ambient_light_energy = 0.76
	env.fog_enabled = true
	env.fog_density = 0.009
	env.fog_light_color = Color("e8cff3")
	var sun := DirectionalLight3D.new()
	add_child(sun)
	sun.rotation_degrees = Vector3(-35, 48, 0)
	sun.light_color = Color("ffe0ce")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 80
	var rng := RandomNumberGenerator.new()
	rng.seed = 217
	for i in 112:
		var side := -1 if i % 2 else 1
		var x := side * rng.randf_range(25, 88)
		var z := rng.randf_range(-145, 26)
		var h := rng.randf_range(8, 57)
		var w := rng.randf_range(4, 13)
		var col := Color("4c5180").lerp(Color("9990b9"), rng.randf())
		box(Vector3(x, h*0.5-28, z), Vector3(w,h,w), col)
		if i % 4 == 0:
			box(Vector3(x, h-28, z), Vector3(w+0.1, 0.32, w+0.1), CORAL)
	box(Vector3(0,-0.5,-46), Vector3(32,1,116), Color("38486b"), true)
	for i in 29:
		box(Vector3(0,0.003,8-4*i), Vector3(32,0.006,0.04), Color("8393b9"))
	for i in range(-7,8):
		box(Vector3(i*2,0.004,-46), Vector3(0.025,0.006,116), Color("69799c"))
	for side in [-1,1]:
		box(Vector3(side*15.5,0.35,-46), Vector3(1,0.7,116), INK, true)
		box(Vector3(side*15.5,0.71,-46), Vector3(1,0.035,116), AQUA)
		for i in 12:
			var pos := Vector3(12.7*side,1.4,-8*i)
			box(pos, Vector3(1.0,2.8,1.0), INK, true)
			box(pos+Vector3.UP, Vector3(1.05,0.23,1.05), CORAL)
	for x in [0,-5,5,-4,4,0]:
		var gate := Vector2(x,-8-16*gates.size())
		gates.append(gate)
		var col := AQUA if gates.size() % 2 else CORAL
		for side in [-1,1]:
			var post := Vector3(x+side*3.0,2,gate.y)
			box(post, Vector3(0.58,4,0.75), INK, true)
			box(post+Vector3(0,0,0.385), Vector3(0.135,3.62,0.03), col)
			box(post+Vector3(0,1.64,0), Vector3(0.62,0.23,0.78), col)
			for j in 3:
				var stripe := box(Vector3(x+side*0.44,0.02,gate.y+2+j), Vector3(1.09,0.01,0.19), col)
				stripe.rotation.y = side * -0.54
		box(Vector3(x,4.3,gate.y), Vector3(6.58,0.72,0.75), INK, true)
		box(Vector3(x,3.91,gate.y), Vector3(5.48,0.09,0.65), col)
		box(Vector3(x,0.013,gate.y), Vector3(5.5,0.012,0.23), col)
		var label := Label3D.new()
		add_child(label)
		label.text = "G A T E    /    0%d" % gates.size()
		label.font_size = 80
		label.pixel_size = 0.006
		label.outline_size = 0
		label.position = Vector3(x,4.29,gate.y+0.388)


func reset() -> void:
	motor.reset()
	pilot.position = Vector3(0,0.02,3)
	pilot.velocity = Vector3.ZERO
	yaw = 0.0
	pitch = -0.09
	next_gate = 0
	elapsed = 0.0
	running = false


func _ready() -> void:
	track()
	add_child(pilot)
	var shape := CollisionShape3D.new()
	pilot.add_child(shape)
	shape.shape = CapsuleShape3D.new()
	shape.shape.radius = 0.3
	shape.shape.height = 1.6
	shape.position.y = 0.8
	pilot.add_child(eye)
	eye.fov = 78
	eye.position.y = 1.48
	var overlay := CanvasLayer.new()
	add_child(overlay)
	ui.host = self
	overlay.add_child(ui)
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	reset()
	if not preview:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if preview:
		return
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.screen_relative.x * 0.0023
		pitch = clampf(pitch - event.screen_relative.y * 0.0023, -1.45, 1.45)
	if event is InputEventMouseButton and event.pressed:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		if event.keycode == KEY_R:
			reset()


func _physics_process(dt: float) -> void:
	tick += 1
	var move := Vector2.ZERO
	var low := false
	var jump := false
	var sprint := false
	if preview:
		if tick > 5:
			move = Vector2.UP
			low = tick > 18
			jump = low
	elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		move = Vector2(int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A)),
			int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W)))
		low = Input.is_key_pressed(KEY_CTRL)
		jump = Input.is_physical_key_pressed(KEY_SPACE)
		sprint = Input.is_key_pressed(KEY_SHIFT)
	if move.length() > 0.0 and next_gate < gates.size():
		running = true
	if running:
		elapsed += dt
	motor.step(pilot, dt, move, yaw, low, jump, sprint)
	speed = Vector2(pilot.velocity.x,pilot.velocity.z).length()
	best = maxf(best,speed)
	eye.rotation = Vector3(pitch,yaw,0)
	eye.position.y = move_toward(eye.position.y,1.04 if low else 1.48,dt*3.0)
	if next_gate < gates.size():
		var goal := gates[next_gate]
		if absf(pilot.position.x-goal.x) < 2.7 and absf(pilot.position.z-goal.y) < 0.6:
			next_gate += 1
			if next_gate == gates.size():
				running = false
	if pilot.position.y < -4:
		reset()
	ui.queue_redraw()
	if preview and tick == 47:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://range.png")
		get_tree().quit()
