extends CharacterBody3D
# 청소부: 순찰, 추격, 쓰레기 치우기. 안전방에는 못 들어감.

var main
var active := false
var hp := 300.0
var state := "patrol"   # patrol / chase / to_trash / cleaning
var target := Vector3.ZERO
var clean_t := 0.0
var clean_target = null
var chase_t := 0.0
var hit_cd := 0.0
var cleaned_count := 0

func _ready():
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(1.0, 2.2, 1.0)
	c.shape = s
	c.position.y = 1.1
	add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(1.0, 2.2, 1.0)
	m.mesh = bm
	m.position.y = 1.1
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.85, 0.75, 0.2)
	m.material_override = mat
	add_child(m)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	visible = false
	collision_layer = 0
	pick_patrol()

func pick_patrol():
	for i in 20:
		var p := Vector3(randf_range(-33, 33), 0, randf_range(-33, 33))
		if not main.in_safe(p, 2.0):
			target = p
			return

func activate():
	active = true
	visible = true
	collision_layer = 1

func reset_to(pos: Vector3):
	global_position = pos
	hp = 300.0
	state = "patrol"
	cleaned_count = 0
	pick_patrol()

func force_chase():
	state = "chase"
	chase_t = 8.0

func take(dmg: float):
	hp -= dmg
	main.show_msg("청소부 체력 %d" % int(max(hp, 0)))
	if hp <= 0:
		main.show_msg("청소부가 쓰러졌다... 곧 다시 나타난다")
		reset_to(Vector3(30, 1, 30))

func _physics_process(d):
	if not active or main.inv_open:
		return
	hit_cd -= d
	var p = main.player
	var pp: Vector3 = p.global_position
	var dist := global_position.distance_to(pp)
	var player_safe: bool = main.in_safe(pp)

	if state == "cleaning":
		clean_t -= d
		velocity.x = 0
		velocity.z = 0
		if clean_t <= 0:
			if is_instance_valid(clean_target):
				main.trash.erase(clean_target)
				clean_target.queue_free()
			state = "patrol"
			pick_patrol()
	else:
		# 근처(15m) 쓰레기 찾기
		if state != "chase":
			for t in main.trash:
				if is_instance_valid(t) and global_position.distance_to(t.global_position) < 15.0:
					state = "to_trash"
					clean_target = t
					break
		var see: bool = dist < 12.0 and not player_safe and not (p.prone and dist > 5.0)
		if see and state != "to_trash":
			state = "chase"
			chase_t = max(chase_t, 3.0)

		if state == "chase":
			chase_t -= d
			if player_safe or (not see and chase_t <= 0):
				state = "patrol"
				pick_patrol()
			else:
				target = pp
		elif state == "to_trash":
			if not is_instance_valid(clean_target):
				state = "patrol"
				pick_patrol()
			else:
				target = clean_target.global_position
				if global_position.distance_to(target) < 1.6:
					state = "cleaning"
					clean_t = 5.0 if cleaned_count == 0 else 3.0
					cleaned_count += 1
		else:
			if Vector2(global_position.x - target.x, global_position.z - target.z).length() < 2.0:
				pick_patrol()

		var dir := target - global_position
		dir.y = 0
		var spd := 5.5 if state == "chase" else 3.0
		if dir.length() > 0.2:
			dir = dir.normalized()
			velocity.x = dir.x * spd
			velocity.z = dir.z * spd
			rotation.y = atan2(-dir.x, -dir.z)

	if not is_on_floor():
		velocity.y -= 20.0 * d
	move_and_slide()

	# 안전방에 못 들어가게 밀어냄
	if main.in_safe(global_position, 1.2):
		global_position.x = main.safe_max.x + 1.5

	if state == "chase" and dist < 1.7 and hit_cd <= 0:
		main.hurt_player(20.0)
		hit_cd = 1.0
