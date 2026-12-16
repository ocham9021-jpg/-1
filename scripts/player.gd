extends CharacterBody3D
const Builders = preload("res://scripts/builders.gd")
# 플레이어: 1인칭, 양손이 보임

var main
var cam: Camera3D
var flash: SpotLight3D
var col: CollisionShape3D
var hands := {}
var shown := {"L": "", "R": ""}
var swing := {"L": 0.0, "R": 0.0}

var yaw := 0.0
var pitch := 0.0
var hp := 100.0
var stamina := 100.0
var sanity := 100.0
var prone := false
var running := false
const GRAV := 20.0

func _ready():
	col = CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.8, 1.8, 0.8)
	col.shape = s
	col.position.y = 0.9
	add_child(col)

	cam = Camera3D.new()
	cam.position.y = 1.6
	cam.fov = 70
	cam.near = 0.05
	add_child(cam)

	flash = SpotLight3D.new()
	flash.spot_range = 26.0
	flash.spot_angle = 28.0
	flash.light_energy = 4.0
	flash.shadow_enabled = true
	flash.visible = false
	cam.add_child(flash)

	var hl := OmniLight3D.new()
	hl.omni_range = 2.0
	hl.light_energy = 0.25
	cam.add_child(hl)

	for side in ["L", "R"]:
		var g := Node3D.new()
		g.position = Vector3(-0.45 if side == "L" else 0.45, -0.4, -0.7)
		cam.add_child(g)
		hands[side] = g
		draw_hand(side, "맨손")

func draw_hand(side: String, item: String):
	var g: Node3D = hands[side]
	for c in g.get_children():
		c.queue_free()
	Builders.box(g, Vector3(0.14, 0.14, 0.3), Vector3(0, 0, 0.05), Builders.mat(Color("d9a77a")))
	match item:
		"나무 몽둥이":
			Builders.box(g, Vector3(0.08, 0.6, 0.08), Vector3(0, 0.28, -0.05), Builders.mat(Color("8c6436")))
		"쇠파이프":
			Builders.box(g, Vector3(0.06, 0.7, 0.06), Vector3(0, 0.33, -0.05), Builders.mat(Color("9a9aa4"), 0.4, 0.7))
		"곡괭이":
			Builders.box(g, Vector3(0.06, 0.6, 0.06), Vector3(0, 0.28, -0.05), Builders.mat(Color("8c6436")))
			Builders.box(g, Vector3(0.5, 0.07, 0.07), Vector3(0, 0.58, -0.05), Builders.mat(Color("77777f"), 0.5, 0.6))
		"손전등":
			Builders.box(g, Vector3(0.08, 0.08, 0.3), Vector3(0, 0.05, -0.15), Builders.mat(Color("333338")))
			Builders.box(g, Vector3(0.1, 0.1, 0.04), Vector3(0, 0.05, -0.31), Builders.glow(Color("fff2a0"), Color("fff2a0"), 1.0))
	shown[side] = item

func set_prone(on: bool):
	prone = on
	var h := 0.6 if on else 1.8
	(col.shape as BoxShape3D).size = Vector3(0.8, h, 0.8)
	col.position.y = h / 2.0
	cam.position.y = 0.5 if on else 1.6

func _unhandled_input(event):
	if main.inv_open:
		return
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			swing["L"] = 1.0
			main.use_hand(main.hand_L)
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			swing["R"] = 1.0
			main.use_hand(main.hand_R)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clamp(pitch - event.relative.y * 0.003, -1.3, 1.3)
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE and is_on_floor() and stamina >= 10 and not prone:
			velocity.y = 7.0
			stamina -= 10.0
		if event.keycode == KEY_C:
			set_prone(not prone)

func _process(d):
	for side in ["L", "R"]:
		var it: String = main.hand_L if side == "L" else main.hand_R
		if shown[side] != it:
			draw_hand(side, it)
		swing[side] = max(0.0, swing[side] - d * 5.0)
		hands[side].rotation.x = -sin(swing[side] * PI) * 0.9

func _physics_process(d):
	if main.inv_open or main.riding:
		return
	rotation.y = yaw
	cam.rotation.x = pitch

	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): inp.y -= 1
	if Input.is_key_pressed(KEY_S): inp.y += 1
	if Input.is_key_pressed(KEY_A): inp.x -= 1
	if Input.is_key_pressed(KEY_D): inp.x += 1

	var dir := (transform.basis * Vector3(inp.x, 0, inp.y)).normalized()
	var speed := 5.0
	running = Input.is_key_pressed(KEY_SHIFT) and stamina > 0 and inp != Vector2.ZERO and not prone
	if running:
		speed = 8.0
		stamina -= 15.0 * d
	elif prone:
		speed = 1.5
	if not running:
		stamina = min(100.0, stamina + 10.0 * d)

	velocity.x = dir.x * speed
	velocity.z = dir.z * speed
	if not is_on_floor():
		velocity.y -= GRAV * d
	move_and_slide()
