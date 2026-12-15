extends CharacterBody3D
# 플레이어: 네모 몸, 뒤에서 따라가는 카메라

var main
var cam_pivot: Node3D
var cam: Camera3D
var flash: SpotLight3D
var mesh: MeshInstance3D
var col: CollisionShape3D

var yaw := 0.0
var pitch := -0.3
var hp := 100.0
var stamina := 100.0
var sanity := 100.0
var prone := false
var running := false

var _prev_space := false
var _prev_ctrl := false
const GRAV := 20.0

func _ready():
	col = CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.8, 1.8, 0.8)
	col.shape = s
	col.position.y = 0.9
	add_child(col)

	mesh = MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.8, 1.8, 0.8)
	mesh.mesh = bm
	mesh.position.y = 0.9
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.3, 0.5, 0.9)
	mesh.material_override = mat
	add_child(mesh)

	cam_pivot = Node3D.new()
	cam_pivot.position.y = 1.6
	add_child(cam_pivot)
	cam = Camera3D.new()
	cam.position = Vector3(0, 0.6, 4.0)
	cam_pivot.add_child(cam)

	flash = SpotLight3D.new()
	flash.spot_range = 22.0
	flash.spot_angle = 28.0
	flash.light_energy = 5.0
	flash.visible = false
	cam_pivot.add_child(flash)

func set_prone(on: bool):
	prone = on
	var h := 0.6 if on else 1.8
	(col.shape as BoxShape3D).size = Vector3(0.8, h, 0.8)
	col.position.y = h / 2.0
	(mesh.mesh as BoxMesh).size = Vector3(0.8, h, 0.8)
	mesh.position.y = h / 2.0
	cam_pivot.position.y = 0.6 if on else 1.6

func _unhandled_input(event):
	if event is InputEventMouseButton and event.pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
			return
		if event.button_index == MOUSE_BUTTON_LEFT:
			main.use_hand("left")
		elif event.button_index == MOUSE_BUTTON_RIGHT:
			main.use_hand("right")
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		yaw -= event.relative.x * 0.003
		pitch = clamp(pitch - event.relative.y * 0.003, -1.2, 0.6)

func _physics_process(d):
	rotation.y = yaw
	cam_pivot.rotation.x = pitch

	var inp := Vector2.ZERO
	if Input.is_key_pressed(KEY_W): inp.y -= 1
	if Input.is_key_pressed(KEY_S): inp.y += 1
	if Input.is_key_pressed(KEY_A): inp.x -= 1
	if Input.is_key_pressed(KEY_D): inp.x += 1

	# 엎드리기 (Ctrl 누를 때마다 바뀜)
	var ctrl := Input.is_key_pressed(KEY_CTRL)
	if ctrl and not _prev_ctrl:
		set_prone(not prone)
	_prev_ctrl = ctrl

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

	var space := Input.is_key_pressed(KEY_SPACE)
	if is_on_floor():
		if space and not _prev_space and stamina >= 10 and not prone:
			velocity.y = 7.0
			stamina -= 10.0
	else:
		velocity.y -= GRAV * d
	_prev_space = space

	move_and_slide()
