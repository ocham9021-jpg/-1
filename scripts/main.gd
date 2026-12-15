extends Node3D
# 1층: 지하 창고 (75m x 75m), 네모로만 만든 시험판

const HALF := 37.5
const PlayerScript = preload("res://scripts/player.gd")
const JanitorScript = preload("res://scripts/janitor.gd")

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
const DAMAGE := {"맨손": 1, "나무 몽둥이": 2, "쇠파이프": 3, "곡괭이": 2, "손전등": 1}

var font: SystemFont
var player
var janitor
var boxes_root: Node3D

var safe_min := Vector2(-HALF, -HALF)
var safe_max := Vector2(-HALF + 12.0, -HALF + 12.0)
var workbench_pos := Vector3(-HALF + 3.0, 0, -HALF + 3.0)
var elevator_pos := Vector3.ZERO

var inv := {}
var left_item := "맨손"
var right_item := "맨손"
var blueprints := {"나무 몽둥이": true, "쇠파이프": true, "곡괭이": true, "쓰레기 뭉치": true}
var bp_nodes := []
var bags := []
var trash := []

var hud: Label
var tut: Label
var msg: Label
var craft_lbl: Label
var msg_time := 0.0
var craft_open := false
var tut_step := 0
var tut_start := Vector3.ZERO
var tut_hide := 0.0
var prev_keys := {}

func _ready():
	randomize()
	font = SystemFont.new()
	font.font_names = PackedStringArray(["Malgun Gothic", "맑은 고딕", "Apple SD Gothic Neo", "Noto Sans CJK KR", "NanumGothic"])

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.02, 0.02, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.5, 0.5, 0.55)
	env.ambient_light_energy = 0.25
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# 바닥과 바깥 벽
	block(Vector3(0, -0.5, 0), Vector3(75, 1, 75), Color(0.25, 0.25, 0.25))
	block(Vector3(0, 3, -HALF), Vector3(75, 6, 1), Color(0.35, 0.33, 0.3))
	block(Vector3(0, 3, HALF), Vector3(75, 6, 1), Color(0.35, 0.33, 0.3))
	block(Vector3(-HALF, 3, 0), Vector3(1, 6, 75), Color(0.35, 0.33, 0.3))
	block(Vector3(HALF, 3, 0), Vector3(1, 6, 75), Color(0.35, 0.33, 0.3))

	# 안전방 벽 (문은 동쪽에)
	var wx := safe_max.x
	block(Vector3(wx, 2, -35.25), Vector3(0.5, 4, 4.5), Color(0.3, 0.45, 0.3))
	block(Vector3(wx, 2, -27.75), Vector3(0.5, 4, 4.5), Color(0.3, 0.45, 0.3))
	block(Vector3(-31.5, 2, safe_max.y), Vector3(12, 4, 0.5), Color(0.3, 0.45, 0.3))
	label3d("안전방", Vector3(-31.5, 4.5, -31.5))

	# 작업대
	block(workbench_pos + Vector3(0, 0.5, 0), Vector3(2, 1, 1), Color(0.5, 0.35, 0.2))
	label3d("작업대", workbench_pos + Vector3(0, 1.6, 0))

	# 엘리베이터
	block(elevator_pos + Vector3(0, 1.5, 0), Vector3(4, 3, 4), Color(0.6, 0.6, 0.65))
	label3d("엘리베이터", elevator_pos + Vector3(0, 3.6, 0))

	# 선반 (큰 네모)
	for i in 14:
		var p := rand_pos(4.0)
		block(p + Vector3(0, 1.5, 0), Vector3(randf_range(3, 8), 3, 1.2), Color(0.4, 0.4, 0.42))

	# 전등
	light(Vector3(-31.5, 3.5, -31.5), 18, 2.0)
	for p in [Vector3(-10, 5, -10), Vector3(15, 5, 20), Vector3(20, 5, -20), Vector3(-20, 5, 18)]:
		light(p, 14, 1.2)

	boxes_root = Node3D.new()
	add_child(boxes_root)
	spawn_boxes()
	spawn_blueprints()

	player = PlayerScript.new()
	player.main = self
	add_child(player)
	player.global_position = Vector3(-31.5, 0.5, -31.5)
	tut_start = player.global_position

	janitor = JanitorScript.new()
	janitor.main = self
	add_child(janitor)
	janitor.global_position = Vector3(25, 1, 25)

	build_ui()

# ---------- 만들기 도우미 ----------
func block(pos: Vector3, size: Vector3, color: Color, parent: Node = self) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	m.material_override = mat
	b.add_child(m)
	parent.add_child(b)
	b.global_position = pos
	return b

func label3d(t: String, pos: Vector3, parent: Node = self) -> Label3D:
	var l := Label3D.new()
	l.text = t
	l.font = font
	l.font_size = 48
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(l)
	l.global_position = pos
	return l

func light(pos: Vector3, rng: float, energy: float):
	var o := OmniLight3D.new()
	o.omni_range = rng
	o.light_energy = energy
	o.light_color = Color(1.0, 0.9, 0.7)
	add_child(o)
	o.global_position = pos

func rand_pos(margin: float) -> Vector3:
	for i in 50:
		var p := Vector3(randf_range(-HALF + 2, HALF - 2), 0, randf_range(-HALF + 2, HALF - 2))
		if not in_safe(p, margin) and p.distance_to(elevator_pos) > 6.0:
			return p
	return Vector3(20, 0, 20)

func in_safe(p: Vector3, margin: float = 0.0) -> bool:
	return p.x < safe_max.x + margin and p.z < safe_max.y + margin

# ---------- 층 리셋 ----------
func spawn_boxes():
	for c in boxes_root.get_children():
		c.queue_free()
	for i in 45:
		var b := block(rand_pos(2.0) + Vector3(0, 0.5, 0), Vector3(1, 1, 1), Color(0.55, 0.4, 0.22), boxes_root)
		b.set_meta("box", true)
		b.set_meta("hp", 3)

func spawn_blueprints():
	for n in bp_nodes:
		if is_instance_valid(n):
			n.queue_free()
	bp_nodes.clear()
	for bp_name in ["천 갑옷", "손전등"]:
		if blueprints.has(bp_name):
			continue
		var p := rand_pos(4.0)
		var b := block(p + Vector3(0, 0.3, 0), Vector3(0.6, 0.6, 0.6), Color(0.3, 0.8, 1.0))
		b.set_meta("blueprint", bp_name)
		label3d("설계도", p + Vector3(0, 1.2, 0), b)
		bp_nodes.append(b)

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
	craft_lbl = make_label(ui, Vector2(16, 230))
	msg = make_label(ui, Vector2(440, 120))
	tut = make_label(ui, Vector2(360, 640))
	tut.add_theme_font_size_override("font_size", 24)
	var cross := make_label(ui, Vector2(632, 330))
	cross.text = "+"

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
	if pressed_once(KEY_ESCAPE):
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	if pressed_once(KEY_E): interact()
	if pressed_once(KEY_F): eat()
	if pressed_once(KEY_G): drop_trash()
	if pressed_once(KEY_Z): cycle_hand("left")
	if pressed_once(KEY_X): cycle_hand("right")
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

	# 능력치
	var has_flash := left_item == "손전등" or right_item == "손전등"
	player.flash.visible = has_flash
	if in_safe(player.global_position):
		player.sanity = min(100.0, player.sanity + 2.0 * d)
	else:
		player.sanity -= (0.25 if has_flash else 0.5) * d
	if player.hp <= 0 or player.sanity <= 0:
		die()

	# 떨어진 가방 10분 타이머
	var now := Time.get_ticks_msec() / 1000.0
	for b in bags.duplicate():
		if now - b.t > 600.0:
			b.node.queue_free()
			bags.erase(b)
			show_msg("청소부가 떨어진 물건을 치웠다")

	update_tutorial()
	update_hud()
	msg_time -= d
	if msg_time <= 0:
		msg.text = ""

# ---------- 행동 ----------
func use_hand(side: String):
	var item := left_item if side == "left" else right_item
	if player.stamina < 5:
		show_msg("스태미나가 부족해")
		return
	player.stamina -= 5
	var from: Vector3 = player.cam_pivot.global_position
	var dir: Vector3 = -player.cam.global_transform.basis.z
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 3.5)
	q.exclude = [player.get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return
	var c = hit.collider
	var dmg: int = DAMAGE.get(item, 1)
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
	var got := []
	add_item("판자", 1); got.append("판자 1")
	if randf() < 0.7:
		var n := randi_range(1, 2); add_item("고철", n); got.append("고철 %d" % n)
	if randf() < 0.3:
		add_item("천", 1); got.append("천 1")
	if randf() < 0.12:
		add_item("테이프", 1); got.append("테이프 1")
	if randf() < 0.12:
		add_item("통조림", 1); got.append("통조림 1")
	show_msg("얻음: " + ", ".join(got))

func interact():
	var pp: Vector3 = player.global_position
	if pp.distance_to(elevator_pos) < 4.0:
		show_msg("2층은 아직 준비 중이에요")
		return
	for b in bags.duplicate():
		if pp.distance_to(b.node.global_position) < 2.5:
			for k in b.items:
				add_item(k, b.items[k])
			b.node.queue_free()
			bags.erase(b)
			show_msg("떨어뜨린 물건을 되찾았다")
			return
	for n in bp_nodes:
		if is_instance_valid(n) and pp.distance_to(n.global_position) < 2.5:
			var bp_name: String = n.get_meta("blueprint")
			blueprints[bp_name] = true
			n.queue_free()
			bp_nodes.erase(n)
			show_msg("설계도 얻음: " + bp_name)
			return
	if pp.distance_to(workbench_pos) < 3.5:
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
	var t := block(player.global_position + fwd * 1.2 + Vector3(0, 0.2, 0), Vector3(0.4, 0.4, 0.4), Color(0.3, 0.6, 0.3))
	t.get_child(0).disabled = true
	trash.append(t)
	if janitor.global_position.distance_to(player.global_position) < 15.0:
		janitor.force_chase()
		show_msg("청소부가 봤다! 쫓아온다!")
	else:
		show_msg("쓰레기를 깔아 뒀다")

func cycle_hand(side: String):
	var opts := ["맨손"]
	for h in HOLDABLE:
		if count(h) > 0:
			opts.append(h)
	var cur := left_item if side == "left" else right_item
	var other := right_item if side == "left" else left_item
	var i := opts.find(cur)
	for step in opts.size():
		i = (i + 1) % opts.size()
		var cand: String = opts[i]
		if cand == "맨손" or cand != other or count(cand) >= 2:
			if side == "left": left_item = cand
			else: right_item = cand
			return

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
	if count("천 갑옷") > 0:
		dmg *= 0.8
	player.hp -= dmg

func die():
	# 가진 것 전부 죽은 자리에 떨어뜨림
	if not inv.is_empty():
		var pos: Vector3 = player.global_position
		var node := block(pos + Vector3(0, 0.3, 0), Vector3(0.7, 0.6, 0.7), Color(0.8, 0.2, 0.2))
		node.get_child(0).disabled = true
		label3d("떨어진 물건", pos + Vector3(0, 1.3, 0), node)
		bags.append({"node": node, "items": inv.duplicate(), "t": Time.get_ticks_msec() / 1000.0})
	inv = {}
	left_item = "맨손"
	right_item = "맨손"
	player.hp = 100.0
	player.stamina = 100.0
	player.sanity = 100.0
	player.set_prone(false)
	player.global_position = Vector3(-31.5, 0.5, -31.5)
	player.velocity = Vector3.ZERO
	# 층 리셋 (안전방 제외)
	spawn_boxes()
	spawn_blueprints()
	for t in trash:
		if is_instance_valid(t):
			t.queue_free()
	trash.clear()
	janitor.reset_to(Vector3(25, 1, 25))
	show_msg("죽었다... 10분 안에 떨어진 물건을 주우세요")

# ---------- 화면 ----------
func update_tutorial():
	match tut_step:
		0:
			tut.text = "WASD로 움직이기"
			if player.global_position.distance_to(tut_start) > 3.0:
				tut_step = 1
		1:
			tut.text = "안전방 밖으로 나가서 상자를 클릭해 부수기"
		2:
			tut.text = "재료를 모아 안전방 작업대에서 Tab으로 만들기"
		3:
			tut.text = "자원을 모아 2층을 열 수 있어 (2층은 준비 중)"
			tut_hide -= get_process_delta_time()
			if tut_hide <= 0:
				tut_step = 4
		_:
			tut.text = ""

func update_hud():
	var mats := []
	for k in inv:
		mats.append("%s %d" % [k, inv[k]])
	var bp := []
	for k in blueprints:
		bp.append(k)
	hud.text = "체력 %d   스태미나 %d   정신력 %d\n왼손: %s   오른손: %s%s\n가방: %s\n설계도(%d장): %s\n\nWASD 이동 · Shift 달리기 · Space 점프 · Ctrl 엎드리기\n왼쪽/오른쪽 클릭 왼손/오른손 · Z/X 손 바꾸기\nE 상호작용 · F 먹기 · G 쓰레기 놓기 · Tab 만들기 · Esc 마우스 풀기" % [
		int(player.hp), int(player.stamina), int(player.sanity),
		left_item, right_item, ("   (천 갑옷 착용)" if count("천 갑옷") > 0 else ""),
		(", ".join(mats) if mats.size() > 0 else "비어 있음"),
		bp.size(), ", ".join(bp)]
	if craft_open:
		var lines := ["[작업대] 숫자 키로 만들기"]
		for i in RECIPE_ORDER.size():
			var n: String = RECIPE_ORDER[i]
			var need: Dictionary = RECIPES[n]
			var parts := []
			for k in need:
				parts.append("%s %d" % [k, need[k]])
			var st := "설계도 없음" if not blueprints.has(n) else ""
			lines.append("%d. %s (%s) %s" % [i + 1, n, ", ".join(parts), st])
		craft_lbl.text = "\n".join(lines)
	else:
		craft_lbl.text = ""
