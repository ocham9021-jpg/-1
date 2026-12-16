extends Node3D
# 2층: 버려진 사무실 (50m×50m). 1층에서 멀리 떨어진 곳(x=200)에 만들어 둠
const Builders = preload("res://scripts/builders.gd")
const C := Vector3(200, 0, 0)
const H := 25.0

var main
var desks := []
var docs := []
var got := 0
var approved := false
var working := true
var cycle_t := 300.0
var workers := []
var stock := []
var tray_pos := Vector3.ZERO
var elev_pos := Vector3.ZERO
var guard: Node3D
var guard_i := 0
var guard_warn := 0.0
var lights := []
var doc_mat: StandardMaterial3D
const GUARD_PATH := [Vector2(-20, 15), Vector2(-20, -12), Vector2(20, -12), Vector2(20, 15), Vector2(0, 15), Vector2(0, -12)]

func m(c: String, rough := 0.85, metal := 0.05) -> StandardMaterial3D:
	return Builders.mat(Color(c), rough, metal)

func solid_box(pos: Vector3, size: Vector3, mt: Material) -> StaticBody3D:
	var b: StaticBody3D = main.solid(pos, size)
	Builders.box(b, size, Vector3.ZERO, mt)
	return b

func wall(pos: Vector3, length: float, along_x: bool):
	var size := Vector3(length, 4, 1) if along_x else Vector3(1, 4, length)
	solid_box(pos + Vector3(0, 2, 0), size, m("6b6a62", 0.95))

func sign_label(text: String, pos: Vector3, ry: float, col := Color(0.15, 0.15, 0.15)):
	var l := Label3D.new()
	l.text = text
	l.font = main.font
	l.font_size = 48
	l.modulate = col
	l.pixel_size = 0.006
	add_child(l)
	l.global_position = pos
	l.rotation.y = ry

func _ready():
	# 바닥, 천장
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(50, 50)
	fl.mesh = pm
	fl.material_override = m("3a3f45", 1.0)
	add_child(fl)
	fl.global_position = C + Vector3(0, 0.01, 0)
	main.solid(C + Vector3(0, -0.5, 0), Vector3(50, 1, 50))
	var ce := MeshInstance3D.new()
	var cm := PlaneMesh.new()
	cm.size = Vector2(50, 50)
	cm.flip_faces = true
	ce.mesh = cm
	ce.material_override = m("55575a", 1.0)
	add_child(ce)
	ce.global_position = C + Vector3(0, 4, 0)
	# 바깥 벽
	wall(C + Vector3(0, 0, -H), 50, true)
	wall(C + Vector3(0, 0, H), 50, true)
	wall(C + Vector3(-H, 0, 0), 50, false)
	wall(C + Vector3(H, 0, 0), 50, false)
	# 휴게실(왼쪽 위), 부장실(오른쪽 위): 문은 사무 공간 쪽
	for s in [-1, 1]:
		var x: float = C.x + s * (H - 10)
		wall(Vector3(C.x + s * (H - 5), 0, C.z - H + 10), 10, true)
		wall(Vector3(x, 0, C.z - H + 3), 6, false)
		wall(Vector3(x, 0, C.z - H + 9), 1.6, false)
	sign_label("휴게실", Vector3(C.x - H + 10.55, 2.9, C.z - H + 6), PI / 2, Color(0.85, 0.82, 0.7))
	sign_label("부장실", Vector3(C.x + H - 10.55, 2.9, C.z - H + 6), -PI / 2, Color(0.85, 0.82, 0.7))
	_build_desks()
	_build_rest_room()
	_build_boss_room()
	_build_elevator()
	# 형광등
	for p in [Vector2(-12, -4), Vector2(12, -4), Vector2(-12, 9), Vector2(12, 9), Vector2(0, 2)]:
		var o := OmniLight3D.new()
		o.light_color = Color("d8f0ff")
		o.light_energy = 0.7
		o.omni_range = 16
		add_child(o)
		o.global_position = C + Vector3(p.x, 3.7, p.y)
		lights.append(o)
		var tube := Builders.box(self, Vector3(1.6, 0.06, 0.25), C + Vector3(p.x, 3.95, p.y), Builders.glow(Color("eef6ff"), Color("cfe6ff"), 1.0))
	doc_mat = m("ece6d4", 0.9)
	doc_mat.emission_enabled = true
	doc_mat.emission = Color("444033")
	for i in 7:
		var w := _build_clerk(Color("cfcfc4"))
		w.set_meta("hp", 6)
		w.set_meta("worker", true)
		workers.append({"n": w, "desk": desks[(i * 4 + 3) % desks.size()], "mode": "sit", "t": 3.0, "tx": Vector3.ZERO, "chase": 0.0, "cd": 0.0, "alive": true})
	guard = _build_clerk(Color("1d2a44"))
	guard.collision_layer = 0
	var sl := SpotLight3D.new()
	sl.light_color = Color("fff3c4")
	sl.light_energy = 3.0
	sl.spot_range = 14
	sl.spot_angle = 20
	sl.position = Vector3(0.3, 1.3, -0.3)
	sl.rotation.x = -0.15
	guard.add_child(sl)
	reset_floor()

func _build_desks():
	var desk_m := m("8a7a62", 0.8)
	var leg_m := m("2e3033", 0.6, 0.5)
	var mon_m := m("1b1d1f", 0.5, 0.3)
	var chair_m := m("23272c", 0.9)
	for ox in [-18, -12, -6, 6, 12, 18]:
		for oz in [-8, -3, 2, 7, 12]:
			var p := C + Vector3(ox, 0, oz)
			var b: StaticBody3D = main.solid(p + Vector3(0, 0.39, 0), Vector3(1.8, 0.78, 0.9))
			var g := Node3D.new()
			add_child(g)
			g.global_position = p
			Builders.box(g, Vector3(1.8, 0.06, 0.9), Vector3(0, 0.75, 0), desk_m)
			for a in [-1, 1]:
				Builders.box(g, Vector3(0.06, 0.72, 0.84), Vector3(a * 0.85, 0.36, 0), leg_m)
			if randf() < 0.8:
				Builders.box(g, Vector3(0.6, 0.4, 0.05), Vector3(0.1, 1.06, -0.2), mon_m)
				Builders.box(g, Vector3(0.08, 0.2, 0.08), Vector3(0.1, 0.85, -0.22), leg_m)
			if randf() < 0.6:
				Builders.box(g, Vector3(0.35, randf_range(0.06, 0.2), 0.25), Vector3(-0.5, 0.82, 0.1), m("e6e1d3"))
			var ch := Node3D.new()
			g.add_child(ch)
			ch.position = Vector3(randf_range(-0.2, 0.2), 0, 0.9)
			ch.rotation.y = randf_range(-0.4, 0.4)
			Builders.box(ch, Vector3(0.5, 0.08, 0.5), Vector3(0, 0.48, 0), chair_m)
			Builders.box(ch, Vector3(0.5, 0.55, 0.07), Vector3(0, 0.8, 0.24), chair_m)
			Builders.box(ch, Vector3(0.06, 0.44, 0.06), Vector3(0, 0.24, 0), chair_m)
			desks.append(p)

func _build_rest_room():
	var b := C + Vector3(-H, 0, -H)
	solid_box(b + Vector3(2, 1, 1.2), Vector3(1.4, 2, 1), Builders.glow(Color("8c2222"), Color("3a0c0c"), 0.6))
	solid_box(b + Vector3(5, 1, 1.1), Vector3(1.1, 2, 0.9), m("c9c6bb", 0.5, 0.3))
	solid_box(b + Vector3(3, 0.3, 8), Vector3(3, 0.6, 1), m("3d4a3a"))
	solid_box(b + Vector3(3, 0.75, 8.45), Vector3(3, 0.9, 0.2), m("34402f"))
	solid_box(b + Vector3(8, 0.7, 1), Vector3(0.5, 1.4, 0.5), m("9fb6c4"))
	stock = [{"p": b + Vector3(2, 0, 1.9), "name": "자판기", "n": 0}, {"p": b + Vector3(5, 0, 1.9), "name": "냉장고", "n": 0}]
	var o := OmniLight3D.new()
	o.light_color = Color("fff0d0")
	o.light_energy = 0.8
	o.omni_range = 10
	add_child(o)
	o.global_position = b + Vector3(5, 3.6, 5)

func _build_boss_room():
	var b := C + Vector3(H, 0, -H)
	solid_box(b + Vector3(-5, 0.4, 4), Vector3(2.6, 0.8, 1.2), m("4a3020", 0.7))
	tray_pos = b + Vector3(-5.6, 0.88, 4)
	Builders.box(self, Vector3(0.5, 0.16, 0.4), tray_pos, m("8c7a52", 0.6, 0.3))
	sign_label("휴가 중", b + Vector3(-4.6, 1.0, 4.62), 0, Color(0.65, 0.08, 0.08))
	sign_label("결재함", b + Vector3(-5.6, 1.08, 4.25), 0, Color(0.85, 0.82, 0.7))
	solid_box(b + Vector3(-5, 0.55, 2.6), Vector3(0.7, 1.1, 0.7), m("1e1e22"))
	solid_box(b + Vector3(-1, 1.2, 1), Vector3(1.2, 2.4, 0.6), m("3a3328"))
	var o := OmniLight3D.new()
	o.light_color = Color("ffe2b0")
	o.light_energy = 0.7
	o.omni_range = 9
	add_child(o)
	o.global_position = b + Vector3(-5, 3.6, 5)

func _build_elevator():
	elev_pos = C + Vector3(0, 0, H - 2.5)
	main.solid(elev_pos + Vector3(0, 2.5, 0), Vector3(4, 5, 4))
	var e := Builders.build_elevator()
	add_child(e)
	e.global_position = elev_pos
	e.rotation.y = PI
	var o := OmniLight3D.new()
	o.light_color = Color("ff7a22")
	o.light_energy = 0.8
	o.omni_range = 6
	add_child(o)
	o.global_position = elev_pos + Vector3(0, 3.6, -3)

func _build_clerk(shirt_c: Color) -> CharacterBody3D:
	var body := CharacterBody3D.new()
	var cs := CollisionShape3D.new()
	var sh := BoxShape3D.new()
	sh.size = Vector3(0.6, 1.9, 0.6)
	cs.shape = sh
	cs.position.y = 0.95
	body.add_child(cs)
	add_child(body)
	var pants := m("2a2d33")
	var shirt := Builders.mat(shirt_c)
	var skin := m("9d978a")
	var black := m("050505", 0.4)
	var legs := []
	for x in [-0.12, 0.12]:
		var pivot := Node3D.new()
		pivot.position = Vector3(x, 0.86, 0)
		body.add_child(pivot)
		Builders.box(pivot, Vector3(0.2, 0.85, 0.22), Vector3(0, -0.43, 0), pants)
		legs.append(pivot)
	Builders.box(body, Vector3(0.56, 0.7, 0.3), Vector3(0, 1.2, 0), shirt)
	Builders.box(body, Vector3(0.08, 0.45, 0.02), Vector3(0, 1.25, -0.16), m("6e1414"))
	for x in [-0.36, 0.36]:
		Builders.box(body, Vector3(0.15, 0.65, 0.18), Vector3(x, 1.2, 0), shirt)
	Builders.box(body, Vector3(0.36, 0.4, 0.36), Vector3(0, 1.78, 0), skin)
	for x in [-0.08, 0.08]:
		Builders.box(body, Vector3(0.07, 0.07, 0.02), Vector3(x, 1.8, -0.18), black)
	Builders.box(body, Vector3(0.18, 0.03, 0.02), Vector3(0, 1.68, -0.18), black)
	body.set_meta("legs", legs)
	return body

func reset_floor():
	for d in docs:
		if is_instance_valid(d):
			d.queue_free()
	docs.clear()
	got = 0
	approved = false
	var pool := desks.duplicate()
	pool.shuffle()
	for i in 5:
		var p: Vector3 = pool[i]
		var d := Builders.box(self, Vector3(0.3, 0.01, 0.42), p + Vector3(randf_range(-0.4, 0.4), 0.79, 0.15), doc_mat)
		d.rotation.y = randf() * PI
		docs.append(d)
	for s in stock:
		s.n = 2
	working = true
	cycle_t = 300.0
	reset_workers()
	guard_i = 0
	guard.global_position = C + Vector3(-20, 0, 15)

func reset_workers():
	for w in workers:
		w.alive = true
		w.n.set_meta("hp", 6)
		w.n.visible = true
		w.n.collision_layer = 1
		w.mode = "sit" if randf() < 0.6 else "walk"
		w.t = randf_range(3, 11)
		w.chase = 0.0
		w.n.global_position = w.desk + Vector3(0, 0, 0.9)
		w.tx = _rand_target()

func _rand_target() -> Vector3:
	return C + Vector3(randf_range(-20, 20), 0, randf_range(-9, 15))

func hide_workers():
	for w in workers:
		w.n.visible = false
		w.n.collision_layer = 0

func is_on(p: Vector3) -> bool:
	return p.x > 150

func hit_worker(node, dmg: int) -> bool:
	for w in workers:
		if w.n == node and w.alive:
			var hp: int = node.get_meta("hp") - dmg
			node.set_meta("hp", hp)
			w.chase = 4.0
			if hp <= 0:
				w.alive = false
				node.visible = false
				node.collision_layer = 0
				main.show_msg("회사원을 쓰러뜨렸다")
				if randf() < 0.5:
					main.add_item("천", 1)
			else:
				main.show_msg("회사원 체력 %d" % hp)
			return true
	return false

func interact(p: Vector3) -> bool:
	if Vector2(p.x - elev_pos.x, p.z - (elev_pos.z - 2)).length() < 3.5:
		if approved:
			main.ride(1)
		else:
			main.show_msg("엘리베이터가 잠겨 있다. 서류 결재가 필요해 (%d/5)" % got)
		return true
	if Vector2(p.x - tray_pos.x, p.z - tray_pos.z).length() < 2.5:
		if approved:
			main.show_msg("이미 결재가 끝났다")
		elif got < 5:
			main.show_msg("서류가 부족해 (%d/5)" % got)
		else:
			approved = true
			main.show_msg("결재 완료! 엘리베이터가 열렸다 (3층은 준비 중)")
		return true
	for s in stock:
		if Vector2(p.x - s.p.x, p.z - s.p.z).length() < 2.2:
			if s.n > 0:
				s.n -= 1
				main.add_item("통조림", 1)
				main.show_msg(s.name + "에서 통조림을 꺼냈다")
			else:
				main.show_msg(s.name + "이 비어 있다")
			return true
	return false

func hud_line() -> String:
	return "2층 · 서류 %d/5%s · %s 시간 %d:%02d\n" % [got, " · 결재 완료" if approved else "", "근무" if working else "퇴근", int(cycle_t) / 60, int(cycle_t) % 60]

func _physics_process(d):
	var player = main.player
	if not is_on(player.global_position) or main.riding:
		return
	var pp: Vector3 = player.global_position
	cycle_t -= d
	if cycle_t <= 0:
		working = not working
		cycle_t = 300.0 if working else 180.0
		if working:
			reset_workers()
			main.show_msg("출근 시간이다... 회사원들이 돌아왔다")
		else:
			hide_workers()
			main.show_msg("퇴근 시간. 회사원들이 사라졌다")
	var t := Time.get_ticks_msec() / 1000.0
	for i in lights.size():
		lights[i].light_energy = 0.1 if sin(t * 13 + i * 7) > 0.97 else 0.7
	if working:
		for w in workers:
			if not w.alive:
				continue
			var n: CharacterBody3D = w.n
			var np := n.global_position
			var dist := Vector2(np.x - pp.x, np.z - pp.z).length()
			w.cd -= d
			if dist < 8 and not (player.prone and dist > 4):
				w.chase = 4.0
			else:
				w.chase -= d
			var sp := 1.6
			if w.chase > 0:
				w.mode = "walk"
				w.tx = pp
				sp = 4.2
			else:
				w.t -= d
				if w.t <= 0:
					w.mode = "walk" if w.mode == "sit" else "sit"
					w.t = randf_range(6, 16)
					if w.mode == "walk":
						w.tx = _rand_target()
				if w.mode == "sit":
					w.tx = w.desk + Vector3(0, 0, 0.9)
			var to: Vector3 = w.tx - np
			to.y = 0
			var seated: bool = w.mode == "sit" and w.chase <= 0 and to.length() < 0.3
			var legs: Array = n.get_meta("legs")
			if seated:
				n.velocity = Vector3.ZERO
				n.rotation.y = 0
				for l in legs:
					l.rotation.x = 1.4
				n.position.y = -0.4
			else:
				if n.position.y < 0:
					n.position.y = 0
				var dir := to.normalized() if to.length() > 0.3 else Vector3.ZERO
				n.velocity = Vector3(dir.x * sp, n.velocity.y - 20 * d, dir.z * sp)
				if dir != Vector3.ZERO:
					n.rotation.y = atan2(dir.x, dir.z) + PI
				n.move_and_slide()
				if n.is_on_floor():
					n.velocity.y = 0
				var swing := sin(t * 8) * 0.5 if dir != Vector3.ZERO else 0.0
				legs[0].rotation.x = swing
				legs[1].rotation.x = -swing
				if w.mode == "walk" and w.chase <= 0 and to.length() < 1:
					w.tx = _rand_target()
			if w.chase > 0 and dist < 1.4 and w.cd <= 0:
				main.hurt_player(12)
				w.cd = 1.2
	# 경비원
	var tp: Vector2 = GUARD_PATH[guard_i]
	var gt := C + Vector3(tp.x, 0, tp.y) - guard.global_position
	gt.y = 0
	if gt.length() < 0.5:
		guard_i = (guard_i + 1) % GUARD_PATH.size()
	else:
		guard.global_position += gt.normalized() * 1.8 * d
		guard.rotation.y = atan2(gt.x, gt.z) + PI
	var tg := pp - guard.global_position
	tg.y = 0
	var fwd := -guard.global_transform.basis.z
	if tg.length() < 13 and tg.normalized().dot(Vector3(fwd.x, 0, fwd.z).normalized()) > 0.93:
		player.sanity -= 14 * d
		guard_warn -= d
		if guard_warn <= 0:
			main.show_msg("경비원의 손전등에 비쳤다! 정신력이 깎인다")
			guard_warn = 3.0
	# 서류 줍기
	for dn in docs.duplicate():
		if Vector2(pp.x - dn.global_position.x, pp.z - dn.global_position.z).length() < 1.5:
			dn.queue_free()
			docs.erase(dn)
			got += 1
			main.show_msg("서류를 주웠다 (%d/5)" % got)
