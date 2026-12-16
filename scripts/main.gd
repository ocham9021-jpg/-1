extends Node3D
const Builders = preload("res://scripts/builders.gd")
# 엘리베이터 게임 1층: 지하 창고 (웹 버전과 같은 내용)

const HALF := 37.5
const PlayerScript = preload("res://scripts/player.gd")
const JanitorScript = preload("res://scripts/janitor.gd")
const Floor2Script = preload("res://scripts/floor2.gd")

const RECIPES := {
	"나무 몽둥이": {"판자": 3},
	"쇠파이프": {"고철": 4, "테이프": 1},
	"곡괭이": {"고철": 3, "판자": 2},
	"쓰레기 뭉치": {"빈 캔": 1, "천": 1},
	"천 갑옷": {"천": 4, "테이프": 1},
	"손전등": {"고철": 2, "테이프": 2},
}
const RECIPE_ORDER := ["나무 몽둥이", "쇠파이프", "곡괭이", "쓰레기 뭉치", "천 갑옷", "손전등"]
const HOLDABLE := ["나무 몽둥이", "쇠파이프", "곡괭이", "손전등"]
const ARMOR := {"천 갑옷": "BODY"}
const DAMAGE := {"맨손": 1, "나무 몽둥이": 2, "쇠파이프": 3, "곡괭이": 2, "손전등": 1}
const SLOTS := ["HEAD", "BODY", "LEGS", "LARM", "RARM", "L", "R"]
const SLOT_NAME := {"HEAD": "머리", "BODY": "몸", "LEGS": "다리", "LARM": "왼팔", "RARM": "오른팔", "L": "왼손", "R": "오른손"}

var font: SystemFont
var player
var janitor
var boxes_root: Node3D
var crate_proto: Node3D

var safe_max := Vector2(-HALF + 12.0, -HALF + 12.0)
var workbench_pos := Vector3(-HALF + 3.0, 0, -HALF + 3.0)
var elevator_pos := Vector3.ZERO

var inv := {}
var hand_L := "손전등"
var hand_R := "맨손"
var gear := {"HEAD": "없음", "BODY": "없음", "LEGS": "없음", "LARM": "없음", "RARM": "없음"}
var blueprints := {"나무 몽둥이": true, "쇠파이프": true, "곡괭이": true, "쓰레기 뭉치": true}
var bp_nodes := []
var bags := []
var trash := []
var contact_mat: StandardMaterial3D
var bp_mat: StandardMaterial3D

var hud: Label
var tut: Label
var msg: Label
var craft_lbl: Label
var inv_panel: PanelContainer
var eq_box: VBoxContainer
var bag_grid: GridContainer
var msg_time := 0.0
var craft_open := false
var inv_open := false
var picked := ""
var tut_step := 0
var tut_start := Vector3.ZERO
var tut_hide := 0.0
var prev_keys := {}
var floor2
var riding := false
var fade: ColorRect
var fade_lbl: Label

func _ready():
	randomize()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic", "맑은 고딕", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic"])

	# 어두운 환경 + 검은 안개
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.012)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.44, 0.47, 0.56)
	env.ambient_light_energy = 0.06
	env.fog_enabled = true
	env.fog_light_color = Color(0.01, 0.01, 0.012)
	env.fog_density = 0.06
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	contact_mat = StandardMaterial3D.new()
	contact_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	contact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	contact_mat.albedo_texture = _contact_tex()

	crate_proto = Builders.build_crate()

	_build_floor_and_walls()
	_build_safe_room()
	_build_elevator()
	_build_shelves()

	light(Vector3(-31.5, 3.5, -31.5), 14, 1.3)
	light(Vector3(15, 4, 20), 9, 0.6)
	light(Vector3(-20, 4, 18), 9, 0.6)

	bp_mat = Builders.mat(Color.WHITE, 0.9, 0.0)
	bp_mat.albedo_texture = Builders.blueprint_texture()
	bp_mat.emission_enabled = true
	bp_mat.emission = Color("2a5a99")
	bp_mat.emission_energy_multiplier = 1.0

	boxes_root = Node3D.new()
	add_child(boxes_root)
	spawn_boxes()
	spawn_blueprints()

	player = PlayerScript.new()
	player.main = self
	add_child(player)
	player.global_position = Vector3(-31.5, 0.1, -31.5)
	player.yaw = PI * 1.25
	tut_start = player.global_position

	janitor = JanitorScript.new()
	janitor.main = self
	add_child(janitor)
	janitor.global_position = Vector3(25, 1, 25)

	build_ui()

	floor2 = Floor2Script.new()
	floor2.main = self
	add_child(floor2)
	fade = ColorRect.new()
	fade.color = Color.BLACK
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fade.visible = false
	fade_lbl = Label.new()
	fade_lbl.text = "엘리베이터 이동 중..."
	fade_lbl.add_theme_font_override("font", font)
	fade_lbl.add_theme_font_size_override("font_size", 26)
	fade_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fade_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fade.add_child(fade_lbl)
	var cl := CanvasLayer.new()
	cl.layer = 10
	add_child(cl)
	cl.add_child(fade)

func ride(to: int):
	riding = true
	fade.visible = true
	await get_tree().create_timer(3.0).timeout
	player.velocity = Vector3.ZERO
	if to == 2:
		player.global_position = floor2.C + Vector3(0, 0.1, floor2.H - 6)
		player.yaw = 0.0
		show_msg("2층 · 버려진 사무실. 서류 5장을 모아 부장실 결재함에 넣자")
	else:
		player.global_position = Vector3(0, 0.1, 3.5)
		player.yaw = PI
		show_msg("1층 · 지하 창고")
	fade.visible = false
	riding = false

# ---------- 도우미 ----------
func solid(pos: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	add_child(b)
	b.global_position = pos
	return b

func light(pos: Vector3, rng: float, energy: float):
	var o := OmniLight3D.new()
	o.omni_range = rng
	o.light_energy = energy
	o.light_color = Color(1.0, 0.9, 0.72)
	o.shadow_enabled = true
	add_child(o)
	o.global_position = pos

func contact_shadow(parent: Node3D, w: float, d: float, y := 0.03):
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(w * 1.35, d * 1.35)
	m.mesh = pm
	m.material_override = contact_mat
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.position.y = y
	parent.add_child(m)

func _contact_tex() -> GradientTexture2D:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.85))
	g.set_color(1, Color(0, 0, 0, 0))
	var t := GradientTexture2D.new()
	t.gradient = g
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	return t

func rand_pos(margin: float) -> Vector3:
	for i in 60:
		var p := Vector3(randf_range(-HALF + 2, HALF - 2), 0, randf_range(-HALF + 2, HALF - 2))
		if not in_safe(p, margin) and Vector2(p.x, p.z).length() > 6.0:
			return p
	return Vector3(20, 0, 20)

func in_safe(p: Vector3, margin: float = 0.0) -> bool:
	return p.x < safe_max.x + margin and p.z < safe_max.y + margin

# ---------- 맵 ----------
func _build_floor_and_walls():
	solid(Vector3(0, -0.5, 0), Vector3(75, 1, 75))
	var fl := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(75, 75)
	fl.mesh = pm
	var fm := Builders.mat(Color.WHITE, 0.95, 0.05)
	fm.albedo_texture = Builders.floor_texture(1024)
	fl.material_override = fm
	add_child(fl)

	var walls := [[Vector3(0, 3, -HALF), true], [Vector3(0, 3, HALF), true], [Vector3(-HALF, 3, 0), false], [Vector3(HALF, 3, 0), false]]
	for w in walls:
		var along: bool = w[1]
		var size := Vector3(75, 6, 1) if along else Vector3(1, 6, 75)
		solid(w[0], size)
		var body := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = size
		body.mesh = bm
		body.material_override = Builders.mat(Color("222220"), 1.0, 0.0)
		add_child(body)
		body.global_position = w[0]
		# 안쪽 면에 질감 그림을 붙임
		var face := MeshInstance3D.new()
		var qm := QuadMesh.new()
		qm.size = Vector2(75, 6)
		face.mesh = qm
		var wm := Builders.mat(Color.WHITE, 0.95, 0.0)
		wm.albedo_texture = Builders.wall_texture(2048, 164)
		face.material_override = wm
		add_child(face)
		var p: Vector3 = w[0]
		var inward := -Vector3(signf(p.x), 0, signf(p.z))
		face.global_position = p + inward * 0.51
		face.look_at(face.global_position - inward, Vector3.UP)

func _build_safe_room():
	var sf := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(12, 12)
	sf.mesh = pm
	var m := Builders.mat(Color.WHITE, 0.6, 0.5)
	m.albedo_texture = Builders.safe_texture(384)
	sf.material_override = m
	add_child(sf)
	sf.global_position = Vector3(-31.5, 0.02, -31.5)
	# 작업대
	solid(workbench_pos + Vector3(0, 0.5, 0), Vector3(2, 1, 1))
	var wb := Node3D.new()
	add_child(wb)
	wb.global_position = workbench_pos
	Builders.box(wb, Vector3(2, 0.1, 1), Vector3(0, 0.95, 0), Builders.mat(Color("80592f")))
	for a in [-1, 1]:
		for b in [-1, 1]:
			Builders.box(wb, Vector3(0.1, 0.9, 0.1), Vector3(a * 0.9, 0.45, b * 0.4), Builders.mat(Color("3d3f44"), 0.6, 0.6))
	contact_shadow(wb, 2, 1)

func _build_elevator():
	solid(elevator_pos + Vector3(0, 2.5, 0), Vector3(4, 5, 4))
	var e := Builders.build_elevator()
	add_child(e)
	e.global_position = elevator_pos
	contact_shadow(e, 4.2, 4.2)
	var l := OmniLight3D.new()
	l.light_color = Color("ff7a22")
	l.light_energy = 0.8
	l.omni_range = 6
	l.shadow_enabled = true
	add_child(l)
	l.global_position = Vector3(0, 4, 2.8)

func _build_shelves():
	for i in 14:
		var p := rand_pos(4.0)
		var length: float = [3.0, 4.5, 6.0][randi() % 3]
		var rot := randf() < 0.5
		var w := 1.1 if rot else length
		var d := length if rot else 1.1
		solid(p + Vector3(0, 1.6, 0), Vector3(w, 3.2, d))
		var g := Builders.build_shelf(length, crate_proto)
		add_child(g)
		g.global_position = p
		if rot:
			g.rotation.y = PI / 2
		contact_shadow(g, length, 1.1)

# ---------- 층 리셋 ----------
func spawn_boxes():
	for c in boxes_root.get_children():
		c.queue_free()
	for i in 45:
		var p := rand_pos(2.0)
		var b := StaticBody3D.new()
		var c := CollisionShape3D.new()
		var s := BoxShape3D.new()
		s.size = Vector3(1, 1, 1)
		c.shape = s
		b.add_child(c)
		b.add_child(crate_proto.duplicate())
		contact_shadow(b, 1, 1, -0.47)
		b.set_meta("box", true)
		b.set_meta("hp", 3)
		boxes_root.add_child(b)
		b.global_position = p + Vector3(0, 0.5, 0)
		b.rotation.y = randf_range(-0.3, 0.3)

func spawn_blueprints():
	for n in bp_nodes:
		if is_instance_valid(n):
			n.queue_free()
	bp_nodes.clear()
	for bp_name in ["천 갑옷", "손전등"]:
		if blueprints.has(bp_name):
			continue
		var p := rand_pos(4.0)
		var n := Node3D.new()
		add_child(n)
		n.global_position = p
		n.rotation.y = randf() * PI
		Builders.box(n, Vector3(0.6, 0.01, 0.45), Vector3(0, 0.03, 0), bp_mat)
		n.set_meta("blueprint", bp_name)
		bp_nodes.append(n)

# ---------- UI ----------
func build_ui():
	var layer := CanvasLayer.new()
	add_child(layer)
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 18
	var ui := Control.new()
	ui.theme = th
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(ui)

	hud = make_label(ui, Vector2(16, 12))
	craft_lbl = make_label(ui, Vector2(16, 200))
	msg = make_label(ui, Vector2(440, 150))
	msg.add_theme_font_size_override("font_size", 20)
	tut = make_label(ui, Vector2(380, 640))
	tut.add_theme_font_size_override("font_size", 24)
	tut.add_theme_color_override("font_color", Color("ffe9a8"))
	var cross := make_label(ui, Vector2(634, 346))
	cross.text = "+"

	# 인벤토리 창
	inv_panel = PanelContainer.new()
	inv_panel.custom_minimum_size = Vector2(680, 520)
	inv_panel.anchor_left = 0.5
	inv_panel.anchor_right = 0.5
	inv_panel.anchor_top = 0.5
	inv_panel.anchor_bottom = 0.5
	inv_panel.offset_left = -340
	inv_panel.offset_right = 340
	inv_panel.offset_top = -260
	inv_panel.offset_bottom = 260
	inv_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	inv_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1b1714")
	sb.border_color = Color("5a4632")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	sb.set_content_margin_all(18)
	inv_panel.add_theme_stylebox_override("panel", sb)
	inv_panel.visible = false
	ui.add_child(inv_panel)
	var vb := VBoxContainer.new()
	inv_panel.add_child(vb)
	var title := Label.new()
	title.text = "인벤토리"
	title.add_theme_font_size_override("font_size", 22)
	vb.add_child(title)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 20)
	vb.add_child(hb)
	eq_box = VBoxContainer.new()
	eq_box.custom_minimum_size = Vector2(210, 0)
	hb.add_child(eq_box)
	bag_grid = GridContainer.new()
	bag_grid.columns = 3
	bag_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(bag_grid)
	var tip := Label.new()
	tip.text = "가방 물건을 누른 다음 내 몸 칸을 누르면 장착돼요.\n장착한 칸을 누르면 가방으로 돌아가요. I 키로 닫기"
	tip.add_theme_color_override("font_color", Color("a89377"))
	tip.add_theme_font_size_override("font_size", 14)
	vb.add_child(tip)

func make_label(parent: Control, pos: Vector2) -> Label:
	var l := Label.new()
	l.position = pos
	l.add_theme_constant_override("outline_size", 6)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	parent.add_child(l)
	return l

func show_msg(t: String):
	msg.text = t
	msg_time = 3.0

# ---------- 인벤토리 ----------
func get_slot(k: String) -> String:
	if k == "L": return hand_L
	if k == "R": return hand_R
	return gear[k]

func empty_of(k: String) -> String:
	return "맨손" if k == "L" or k == "R" else "없음"

func set_slot(k: String, v: String):
	if k == "L": hand_L = v
	elif k == "R": hand_R = v
	else: gear[k] = v

func slot_ok(k: String, item: String) -> bool:
	if k == "L" or k == "R":
		return item in HOLDABLE
	return ARMOR.get(item, "") == k

func toggle_inv():
	inv_open = not inv_open
	picked = ""
	inv_panel.visible = inv_open
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE if inv_open else Input.MOUSE_MODE_CAPTURED
	if inv_open:
		draw_inv()

func _slot_button(text: String, sub: String, sel: bool) -> Button:
	var b := Button.new()
	b.text = text + "\n" + sub
	b.custom_minimum_size = Vector2(0, 54)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	if sel:
		b.add_theme_color_override("font_color", Color("ffd27a"))
	return b

func draw_inv():
	for c in eq_box.get_children():
		c.queue_free()
	for c in bag_grid.get_children():
		c.queue_free()
	var h1 := Label.new()
	h1.text = "내 몸"
	h1.add_theme_color_override("font_color", Color("c9b48f"))
	eq_box.add_child(h1)
	for k in SLOTS:
		var b := _slot_button(get_slot(k), SLOT_NAME[k], false)
		b.pressed.connect(_on_eq.bind(k))
		eq_box.add_child(b)
	if inv.is_empty():
		var e := Label.new()
		e.text = "가방이 비어 있음"
		bag_grid.add_child(e)
	for it in inv:
		var b := _slot_button(it, "%d개" % inv[it], picked == it)
		b.custom_minimum_size = Vector2(130, 54)
		b.pressed.connect(_on_item.bind(it))
		bag_grid.add_child(b)

func _on_item(it: String):
	picked = "" if picked == it else it
	draw_inv()

func _on_eq(k: String):
	var cur := get_slot(k)
	if picked != "":
		if not slot_ok(k, picked):
			show_msg(SLOT_NAME[k] + "에는 그걸 장착할 수 없어")
		else:
			if cur != empty_of(k):
				add_item(cur, 1)
			add_item(picked, -1)
			set_slot(k, picked)
			picked = ""
	elif cur != empty_of(k):
		add_item(cur, 1)
		set_slot(k, empty_of(k))
	draw_inv()

# ---------- 입력 ----------
func pressed_once(k) -> bool:
	var now := Input.is_key_pressed(k)
	var was: bool = prev_keys.get(k, false)
	prev_keys[k] = now
	return now and not was

func count(item: String) -> int:
	return inv.get(item, 0)

func add_item(item: String, n: int = 1):
	inv[item] = count(item) + n
	if inv[item] <= 0:
		inv.erase(item)

func _process(d):
	if pressed_once(KEY_I):
		toggle_inv()
	if inv_open:
		return
	if pressed_once(KEY_ESCAPE):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if pressed_once(KEY_E): interact()
	if pressed_once(KEY_F): eat()
	if pressed_once(KEY_G): drop_trash()
	if pressed_once(KEY_TAB):
		if player.global_position.distance_to(workbench_pos) < 3.5:
			craft_open = not craft_open
		else:
			show_msg("작업대 가까이에서만 만들 수 있어요")
	if craft_open and player.global_position.distance_to(workbench_pos) > 4.0:
		craft_open = false
	var keys := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6]
	for i in keys.size():
		if pressed_once(keys[i]) and craft_open:
			craft_item(RECIPE_ORDER[i])

	var has_flash := hand_L == "손전등" or hand_R == "손전등"
	player.flash.visible = has_flash
	if in_safe(player.global_position):
		player.sanity = min(100.0, player.sanity + 2.0 * d)
	else:
		player.sanity -= (0.25 if has_flash else 0.5) * d

	# 걸어가면 줍기
	var pp: Vector3 = player.global_position
	for b in bags.duplicate():
		if Vector2(pp.x - b.node.global_position.x, pp.z - b.node.global_position.z).length() < 1.5:
			for k in b.items:
				add_item(k, b.items[k])
			b.node.queue_free()
			bags.erase(b)
			show_msg("떨어뜨린 물건을 되찾았다")
	for n in bp_nodes.duplicate():
		if Vector2(pp.x - n.global_position.x, pp.z - n.global_position.z).length() < 1.5:
			var bp_name: String = n.get_meta("blueprint")
			blueprints[bp_name] = true
			n.queue_free()
			bp_nodes.erase(n)
			show_msg("설계도 얻음: " + bp_name)

	if player.hp <= 0 or player.sanity <= 0:
		die()

	var now := Time.get_ticks_msec() / 1000.0
	for b in bags.duplicate():
		if now - b.t > 600.0:
			b.node.queue_free()
			bags.erase(b)
			show_msg("청소부가 떨어진 물건을 치웠다")

	update_tutorial(d)
	if floor2.is_on(player.global_position):
		tut.text = ""
	update_hud()
	msg_time -= d
	if msg_time <= 0:
		msg.text = ""

# ---------- 행동 ----------
func use_hand(item: String):
	if player.stamina < 5:
		show_msg("스태미나가 부족해")
		return
	player.stamina -= 5
	var from: Vector3 = player.cam.global_position
	var dir: Vector3 = -player.cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 3.0)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var c = hit.collider
	var dmg: int = DAMAGE.get(item, 1)
	if floor2.hit_worker(c, dmg):
		return
	if c == janitor:
		janitor.take(dmg * 5)
	elif c.has_meta("box"):
		var hp: int = c.get_meta("hp") - dmg
		c.set_meta("hp", hp)
		if hp <= 0:
			loot_box()
			c.queue_free()
			if tut_step == 1:
				tut_step = 2

func loot_box():
	var got := ["판자 1"]
	add_item("판자", 1)
	if randf() < 0.7:
		var n := randi_range(1, 2)
		add_item("고철", n)
		got.append("고철 %d" % n)
	if randf() < 0.3:
		add_item("천", 1); got.append("천 1")
	if randf() < 0.12:
		add_item("테이프", 1); got.append("테이프 1")
	if randf() < 0.12:
		add_item("통조림", 1); got.append("통조림 1")
	show_msg("얻음: " + ", ".join(got))

func interact():
	if riding:
		return
	if floor2.is_on(player.global_position):
		floor2.interact(player.global_position)
		return
	if Vector2(player.global_position.x, player.global_position.z - 2).length() < 4.5:
		ride(2)
		return
	if player.global_position.distance_to(workbench_pos) < 3.5:
		craft_open = true

func eat():
	if count("통조림") <= 0:
		show_msg("먹을 게 없어")
		return
	add_item("통조림", -1)
	add_item("빈 캔", 1)
	player.hp = min(100.0, player.hp + 30)
	player.sanity = min(100.0, player.sanity + 10)
	player.stamina = min(100.0, player.stamina + 20)
	show_msg("통조림을 먹었다 (빈 캔이 남음)")

func drop_trash():
	if count("쓰레기 뭉치") <= 0:
		show_msg("쓰레기 뭉치가 없어")
		return
	add_item("쓰레기 뭉치", -1)
	var fwd: Vector3 = -player.global_transform.basis.z
	var t := Node3D.new()
	add_child(t)
	t.global_position = player.global_position + fwd * 1.2
	Builders.box(t, Vector3(0.4, 0.4, 0.4), Vector3(0, 0.2, 0), Builders.mat(Color("4d994d")))
	trash.append(t)
	if janitor.active and janitor.global_position.distance_to(player.global_position) < 15.0:
		janitor.force_chase()
		show_msg("청소부가 봤다! 쫓아온다!")
	else:
		show_msg("쓰레기를 깔아 뒀다")

func craft_item(item_name: String):
	if not blueprints.has(item_name):
		show_msg("설계도가 없어: " + item_name)
		return
	var need: Dictionary = RECIPES[item_name]
	for k in need:
		if count(k) < need[k]:
			show_msg("재료가 부족해")
			return
	for k in need:
		add_item(k, -need[k])
	add_item(item_name, 1)
	show_msg("만들었다: " + item_name)
	if tut_step == 2:
		tut_step = 3
		tut_hide = 8.0

func hurt_player(dmg: float):
	if gear["BODY"] == "천 갑옷":
		dmg *= 0.8
	player.hp -= dmg

func die():
	for k in SLOTS:
		var v := get_slot(k)
		if v != empty_of(k):
			add_item(v, 1)
		set_slot(k, empty_of(k))
	if not inv.is_empty():
		var pos: Vector3 = player.global_position
		var node := Node3D.new()
		add_child(node)
		node.global_position = pos
		Builders.box(node, Vector3(0.7, 0.6, 0.7), Vector3(0, 0.3, 0), Builders.mat(Color("cc3333")))
		bags.append({"node": node, "items": inv.duplicate(), "t": Time.get_ticks_msec() / 1000.0})
	inv = {}
	player.hp = 100.0
	player.stamina = 100.0
	player.sanity = 100.0
	player.set_prone(false)
	player.global_position = Vector3(-31.5, 0.1, -31.5)
	player.velocity = Vector3.ZERO
	spawn_boxes()
	spawn_blueprints()
	floor2.reset_floor()
	for t in trash:
		if is_instance_valid(t):
			t.queue_free()
	trash.clear()
	janitor.reset_to(Vector3(25, 1, 25))
	janitor.activate()
	show_msg("죽었다... 10분 안에 떨어진 물건을 주우세요")

# ---------- 화면 ----------
func update_tutorial(d: float):
	match tut_step:
		0:
			tut.text = "움직여 보기"
			if player.global_position.distance_to(tut_start) > 3.0:
				tut_step = 1
		1:
			tut.text = "안전방 밖으로 나가서 상자를 부수기"
		2:
			tut.text = "재료를 모아 안전방 작업대에서 만들기"
		3:
			tut.text = "가운데 엘리베이터에서 E를 누르면 2층으로 갈 수 있어"
			tut_hide -= d
			if tut_hide <= 0:
				tut_step = 4
		_:
			tut.text = ""

func update_hud():
	var mats := []
	for k in inv:
		mats.append("%s %d" % [k, inv[k]])
	hud.text = (floor2.hud_line() if floor2.is_on(player.global_position) else "") + "체력 %d   스태미나 %d   정신력 %d\n왼손: %s   오른손: %s\n장비: 머리 %s · 몸 %s · 다리 %s · 왼팔 %s · 오른팔 %s\n가방: %s\n설계도(%d장): %s" % [
		int(player.hp), int(player.stamina), int(player.sanity), hand_L, hand_R,
		gear["HEAD"], gear["BODY"], gear["LEGS"], gear["LARM"], gear["RARM"],
		(", ".join(mats) if mats.size() > 0 else "비어 있음"),
		blueprints.size(), ", ".join(blueprints.keys())]
	if craft_open:
		var lines := ["[작업대] 숫자 키로 만들기"]
		for i in RECIPE_ORDER.size():
			var n: String = RECIPE_ORDER[i]
			var need: Dictionary = RECIPES[n]
			var parts := []
			for k in need:
				parts.append("%s %d" % [k, need[k]])
			lines.append("%d. %s (%s) %s" % [i + 1, n, ", ".join(parts), "" if blueprints.has(n) else "설계도 없음"])
		craft_lbl.text = "\n".join(lines)
	else:
		craft_lbl.text = ""

func _exit_tree():
	if is_instance_valid(crate_proto):
		crate_proto.free()
