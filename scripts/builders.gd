extends RefCounted

# 모양 만들기 도우미: 상자, 엘리베이터, 선반, 바닥/벽/안전방 질감

static func mat(color: Color, rough := 0.9, metal := 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	return m

static func glow(color: Color, emit: Color, energy: float) -> StandardMaterial3D:
	var m := mat(color, 0.3, 0.0)
	m.emission_enabled = true
	m.emission = emit
	m.emission_energy_multiplier = energy
	return m

static var _jit := 0
static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	# 같은 자리에 면이 겹쳐 깜빡이지 않게 아주 조금씩 크기를 다르게 함
	_jit += 1
	var j := 1.0 + float(_jit % 7) * 0.0015
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size * j
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

# ---------- Gemini 로우폴리 상자 (크기 1) ----------
static func build_crate() -> Node3D:
	var crate := Node3D.new()
	var planks := [mat(Color("63503d"), 0.92, 0.04), mat(Color("594736"), 0.92, 0.04), mat(Color("6c5843"), 0.92, 0.04), mat(Color("524131"), 0.92, 0.04)]
	var frame := mat(Color("453628"))
	var brace := mat(Color("4d3d2e"))
	var metal := mat(Color("2b2d30"), 0.65, 0.55)
	var pad := 0.004
	var body := 1.0 - pad * 2
	var ft := 0.088
	var inner := body - ft * 2
	var pd := 0.024
	var pin := 0.026
	var n := 5
	var gap := 0.008
	var pw := (inner - gap * (n - 1)) / n
	var ho := body / 2 - pin - pd / 2
	for i in n:
		var o := -inner / 2 + pw / 2 + i * (pw + gap)
		box(crate, Vector3(pw, inner, pd), Vector3(o, 0, ho), planks[(i * 3 + 1) % 4])
		box(crate, Vector3(pw, inner, pd), Vector3(o, 0, -ho), planks[(i * 5 + 2) % 4])
		box(crate, Vector3(pd, inner, pw), Vector3(-ho, 0, o), planks[(i * 7) % 4])
		box(crate, Vector3(pd, inner, pw), Vector3(ho, 0, o), planks[(i * 2 + 3) % 4])
		box(crate, Vector3(pw, pd, inner), Vector3(o, ho, 0), planks[(i * 4 + 1) % 4])
		box(crate, Vector3(pw, pd, inner), Vector3(o, -ho, 0), planks[(i * 6 + 2) % 4])
	var pp := (body - ft) / 2
	for c in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		box(crate, Vector3(ft, body, ft), Vector3(c[0] * pp, 0, c[1] * pp), frame)
		box(crate, Vector3(inner, ft, ft), Vector3(0, c[0] * pp, c[1] * pp), frame)
		box(crate, Vector3(ft, ft, inner), Vector3(c[0] * pp, c[1] * pp, 0), frame)
	var bt := 0.022
	var bw := 0.068
	var dl := sqrt(2.0) * inner - 0.02
	var bo := body / 2 - pin * 0.52
	for z in [1, -1]:
		box(crate, Vector3(dl, bw, bt), Vector3(0, 0, z * bo), brace, Vector3(0, 0, PI / 4))
		box(crate, Vector3(dl, bw, bt), Vector3(0, 0, z * (bo - 0.004)), brace, Vector3(0, 0, -PI / 4))
	for x in [1, -1]:
		box(crate, Vector3(bt, bw, dl), Vector3(x * bo, 0, 0), brace, Vector3(PI / 4, 0, 0))
		box(crate, Vector3(bt, bw, dl), Vector3(x * (bo - 0.004), 0, 0), brace, Vector3(-PI / 4, 0, 0))
	var al := 0.145
	var ct := ft + pad * 2
	var ao := 0.5 - al / 2
	var co := 0.5 - ct / 2
	for sx in [-1, 1]:
		for sy in [-1, 1]:
			for sz in [-1, 1]:
				box(crate, Vector3(al, ct, ct), Vector3(sx * ao, sy * co, sz * co), metal)
				box(crate, Vector3(ct, al, ct), Vector3(sx * co, sy * ao, sz * co), metal)
				box(crate, Vector3(ct, ct, al), Vector3(sx * co, sy * co, sz * ao), metal)
	return crate

# ---------- Gemini 산업용 화물 엘리베이터 (4 x 4 x 5, 바닥 중심이 원점) ----------
static func build_elevator() -> Node3D:
	var e := Node3D.new()
	var hull_dark := mat(Color("363b3e"), 0.85, 0.45)
	var hull_grime := mat(Color("434642"), 0.9, 0.35)
	var steel := mat(Color("25282a"), 0.75, 0.65)
	var rust := mat(Color("5c3a28"), 0.95, 0.25)
	var door_base := mat(Color("4c5154"), 0.82, 0.5)
	var door_panel := mat(Color("3c4043"), 0.88, 0.45)
	var floor_plate := mat(Color("2c2f31"), 0.85, 0.55)
	var yellow := mat(Color("c98a18"), 0.8, 0.2)
	var black := mat(Color("17191a"), 0.85, 0.3)
	var panel := mat(Color("1f2224"), 0.75, 0.5)
	var amber := glow(Color("ff7b00"), Color("ff6a00"), 1.6)
	var amber_dim := glow(Color("3b220d"), Color("221104"), 0.4)
	var button := glow(Color("ff9d2e"), Color("ff7700"), 1.4)
	var cable := mat(Color("181a1b"), 0.7, 0.7)
	var W := 4.0
	var D := 4.0
	var H := 5.0
	var wt := 0.22
	var bh := 0.24
	var rh := 0.28
	box(e, Vector3(W - 0.12, bh, D - 0.12), Vector3(0, bh / 2, 0), floor_plate)
	var rx := -1.35
	while rx <= 1.36:
		box(e, Vector3(0.08, 0.025, D - 0.75), Vector3(rx, bh + 0.012, -0.05), steel)
		rx += 0.45
	var body_h := H - bh - rh
	var cy := bh + body_h / 2
	box(e, Vector3(W - 0.2, body_h, wt), Vector3(0, cy, -D / 2 + wt / 2 + 0.06), hull_dark)
	for ry in [1.0, 2.0, 3.0, 4.0]:
		box(e, Vector3(W - 0.55, 0.12, 0.08), Vector3(0, ry, -D / 2 + wt + 0.08), hull_grime)
	box(e, Vector3(2.4, 0.07, 0.07), Vector3(0, 1.15, -D / 2 + wt + 0.22), steel)
	box(e, Vector3(0.07, 0.07, 0.16), Vector3(-1, 1.15, -D / 2 + wt + 0.14), steel)
	box(e, Vector3(0.07, 0.07, 0.16), Vector3(1, 1.15, -D / 2 + wt + 0.14), steel)
	box(e, Vector3(wt, body_h, D - 0.24), Vector3(-W / 2 + wt / 2 + 0.06, cy, 0), hull_grime)
	box(e, Vector3(wt, body_h, D - 0.24), Vector3(W / 2 - wt / 2 - 0.06, cy, 0), hull_grime)
	var bands := [0.24, 1.85, 3.45, 4.72]
	for i in bands.size():
		var bhh := 0.16 if (i == 0 or i == 3) else 0.12
		box(e, Vector3(0.08, bhh, D - 0.08), Vector3(-W / 2 + 0.04, bands[i], 0), steel)
		box(e, Vector3(0.08, bhh, D - 0.08), Vector3(W / 2 - 0.04, bands[i], 0), steel)
		box(e, Vector3(W - 0.08, bhh, 0.08), Vector3(0, bands[i], -D / 2 + 0.04), steel)
	box(e, Vector3(0.04, 0.65, 0.9), Vector3(-W / 2 + 0.05, 1.15, -0.6), rust)
	box(e, Vector3(0.04, 0.55, 0.75), Vector3(W / 2 - 0.05, 2.65, 0.5), rust)
	box(e, Vector3(1.1, 0.5, 0.04), Vector3(0.7, 1.3, -D / 2 + 0.05), rust)
	for c in [[-1, -1], [1, -1], [-1, 1], [1, 1]]:
		var sx: float = c[0]
		var sz: float = c[1]
		var cx := sx * (W / 2 - 0.09)
		var cz := sz * (D / 2 - 0.09)
		box(e, Vector3(0.18, H - 0.18, 0.18), Vector3(cx, (H - 0.18) / 2, cz), steel)
		box(e, Vector3(0.24, H - 0.22, 0.06), Vector3(sx * (W / 2 - 0.12), (H - 0.22) / 2, sz * (D / 2 - 0.03)), steel)
		box(e, Vector3(0.06, H - 0.22, 0.24), Vector3(sx * (W / 2 - 0.03), (H - 0.22) / 2, sz * (D / 2 - 0.12)), steel)
		for vy in [0.5, 1.5, 2.5, 3.5, 4.5]:
			box(e, Vector3(0.26, 0.06, 0.26), Vector3(cx, vy, cz), hull_dark)
	box(e, Vector3(W - 0.06, rh, D - 0.06), Vector3(0, 4.68, 0), hull_dark)
	box(e, Vector3(1.5, 0.18, 1.2), Vector3(0, 4.91, -0.2), steel)
	box(e, Vector3(0.55, 0.15, 0.55), Vector3(-0.95, 4.895, -0.2), rust)
	box(e, Vector3(0.55, 0.15, 0.55), Vector3(0.95, 4.895, -0.2), hull_grime)
	box(e, Vector3(0.24, 0.16, 0.24), Vector3(-0.35, 4.92, 0.65), cable)
	box(e, Vector3(0.24, 0.16, 0.24), Vector3(0.35, 4.92, 0.65), cable)
	var fz := D / 2
	var dw := 2.24
	var dh := 3.36
	var side_w := (W - dw) / 2 - 0.12
	box(e, Vector3(side_w, body_h, 0.26), Vector3(-(dw / 2 + side_w / 2), cy, fz - 0.15), hull_dark)
	box(e, Vector3(side_w, body_h, 0.26), Vector3(dw / 2 + side_w / 2, cy, fz - 0.15), hull_dark)
	var hdr := 4.54 - (bh + dh)
	box(e, Vector3(dw + 0.4, hdr, 0.28), Vector3(0, bh + dh + hdr / 2, fz - 0.15), hull_grime)
	var jt := 0.2
	var jd := 0.36
	var jz := fz - jd / 2 + 0.02
	box(e, Vector3(jt, dh + 0.18, jd), Vector3(-(dw / 2 + jt / 2), bh + (dh + 0.18) / 2, jz), steel)
	box(e, Vector3(jt, dh + 0.18, jd), Vector3(dw / 2 + jt / 2, bh + (dh + 0.18) / 2, jz), steel)
	box(e, Vector3(dw + jt * 2 + 0.08, 0.24, jd + 0.04), Vector3(0, bh + dh + 0.12, jz), steel)
	var sc := 18
	var tw := W - 0.36
	var sw := tw / sc
	for i in sc:
		box(e, Vector3(sw, 0.18, 0.14), Vector3(-tw / 2 + sw * (i + 0.5), 0.12, fz - 0.06), yellow if i % 2 == 0 else black)
	var vc := 16
	var vh := dh / vc
	for i in vc:
		var m: Material = yellow if i % 2 == 0 else black
		var sy := bh + vh * (i + 0.5)
		box(e, Vector3(0.09, vh, 0.04), Vector3(-(dw / 2 + 0.1), sy, fz + 0.02), m)
		box(e, Vector3(0.09, vh, 0.04), Vector3(dw / 2 + 0.1, sy, fz + 0.02), m)
	var sdw := dw / 2
	var door_h := dh - 0.02
	var door_d := 0.11
	for left in [true, false]:
		var g := Node3D.new()
		g.position = Vector3(-sdw / 2 if left else sdw / 2, bh + door_h / 2, fz - 0.18)
		e.add_child(g)
		box(g, Vector3(sdw - 0.01, door_h, door_d), Vector3.ZERO, door_base)
		box(g, Vector3(sdw - 0.24, 1.25, 0.04), Vector3(0, 0.78, door_d / 2 + 0.015), door_panel)
		box(g, Vector3(sdw - 0.24, 1.25, 0.04), Vector3(0, -0.78, door_d / 2 + 0.015), door_panel)
		box(g, Vector3(sdw - 0.04, 0.16, 0.05), Vector3(0, 0, door_d / 2 + 0.02), steel)
		if left:
			box(g, Vector3(0.42, 0.35, 0.03), Vector3(-0.18, -0.95, door_d / 2 + 0.025), rust)
		else:
			box(g, Vector3(0.38, 0.45, 0.03), Vector3(0.2, 0.65, door_d / 2 + 0.025), rust)
		box(g, Vector3(0.06, door_h, door_d + 0.03), Vector3((sdw / 2 - 0.03) if left else (-sdw / 2 + 0.03), 0, 0), black)
		box(g, Vector3(0.08, 0.36, 0.06), Vector3((sdw / 2 - 0.18) if left else (-sdw / 2 + 0.18), -0.18, door_d / 2 + 0.03), steel)
	var ig := Node3D.new()
	ig.position = Vector3(0, 4.12, fz + 0.03)
	e.add_child(ig)
	box(ig, Vector3(1.16, 0.44, 0.14), Vector3.ZERO, panel)
	box(ig, Vector3(1.22, 0.05, 0.22), Vector3(0, 0.22, 0.04), steel)
	box(ig, Vector3(1.02, 0.3, 0.04), Vector3(0, -0.01, 0.06), black)
	for i in 5:
		box(ig, Vector3(0.12, 0.18, 0.04), Vector3(-0.34 + i * 0.17, -0.01, 0.08), amber if i <= 1 else amber_dim)
	var cp := Node3D.new()
	cp.position = Vector3(1.52, 1.45, fz + 0.01)
	e.add_child(cp)
	box(cp, Vector3(0.28, 0.48, 0.1), Vector3.ZERO, panel)
	box(cp, Vector3(0.32, 0.04, 0.14), Vector3(0, 0.24, 0.02), steel)
	box(cp, Vector3(0.32, 0.04, 0.14), Vector3(0, -0.24, 0.02), steel)
	box(cp, Vector3(0.1, 0.04, 0.04), Vector3(0, 0.14, 0.05), amber)
	box(cp, Vector3(0.12, 0.12, 0.06), Vector3(0, -0.02, 0.06), button)
	box(cp, Vector3(0.08, 0.05, 0.04), Vector3(0, -0.15, 0.05), rust)
	return e

# ---------- 창고 선반 ----------
static func build_shelf(length: float, crate_proto: Node3D) -> Node3D:
	var g := Node3D.new()
	var metal := mat(Color("3d4a5c"), 0.6, 0.6)
	var board := mat(Color("5a5f66"), 0.75, 0.4)
	var beam := mat(Color("b5651d"), 0.6, 0.4)
	var D := 1.1
	var H := 3.2
	for a in [-1, 1]:
		for b in [-1, 1]:
			box(g, Vector3(0.08, H, 0.08), Vector3(a * (length / 2 - 0.04), H / 2, b * (D / 2 - 0.04)), metal)
	for y in [0.15, 1.2, 2.25, 3.15]:
		box(g, Vector3(length - 0.17, 0.05, D + 0.03), Vector3(0, y, 0), board)
		for b in [-1, 1]:
			box(g, Vector3(length + 0.02, 0.1, 0.05), Vector3(0, y - 0.02, b * (D / 2 + 0.03)), beam)
	var dl := sqrt(length * length + H * H)
	var ang := atan2(H, length)
	box(g, Vector3(dl, 0.04, 0.03), Vector3(0, H / 2, -D / 2 + 0.02), metal, Vector3(0, 0, ang))
	box(g, Vector3(dl, 0.04, 0.03), Vector3(0, H / 2, -D / 2 + 0.04), metal, Vector3(0, 0, -ang))
	for y in [0.175, 1.225, 2.275]:
		var t := -length / 2 + 0.5
		while t <= length / 2 - 0.5 + 0.01:
			if randf() >= 0.4:
				var c := crate_proto.duplicate()
				c.scale = Vector3.ONE * 0.88
				c.position = Vector3(t + randf_range(-0.025, 0.025), y + 0.44, 0)
				c.rotation.y = randf_range(-0.075, 0.075)
				g.add_child(c)
			t += 1.0
	return g

# ---------- 질감 ----------
static func noise_img(w: int, h: int, freq: float, seed_v: int) -> Image:
	var n := FastNoiseLite.new()
	n.seed = seed_v
	n.frequency = freq
	n.fractal_octaves = 4
	return n.get_image(w, h)

static func floor_texture(size: int) -> ImageTexture:
	# 리썰 컴퍼니 느낌 바닥: 평평한 시설 콘크리트, 거친 알갱이, 반복 없음
	var big := noise_img(size, size, 0.004, randi())
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var step := size / 15
	for y in size:
		for x in size:
			var v := 0.21 + big.get_pixel(x, y).r * 0.1 + randf_range(-0.07, 0.07)
			if randf() < 0.02:
				v -= 0.08
			if x % step < 2 or y % step < 2:
				v *= 0.55
			img.set_pixel(x, y, Color(v * 1.02, v, v * 0.95))
	return ImageTexture.create_from_image(img)

static func wall_texture(w: int, h: int) -> ImageTexture:
	var big := noise_img(w, h, 0.01, randi())
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var base := int(h * 0.18)
	var seams := {}
	var px := randi_range(40, 120)
	while px < w:
		seams[px] = true
		px += randi_range(70, 120)
	for y in h:
		for x in w:
			var v := 0.25 + big.get_pixel(x, y).r * 0.08 + randf_range(-0.05, 0.05)
			if y > h - base:
				v *= 0.55
			elif y > h - base - 3:
				v *= 0.3
			elif seams.has(x) or seams.has(x - 1):
				v *= 0.5
			var grime := float(y) / h
			v *= 1.0 - grime * grime * 0.35
			img.set_pixel(x, y, Color(v * 1.02, v, v * 0.93))
	return ImageTexture.create_from_image(img)

static func safe_texture(size: int) -> ImageTexture:
	# 안전방 바닥: 낡은 철판 + 노랑/검정 경고 줄무늬
	var img := Image.create(size, size, false, Image.FORMAT_RGB8)
	var bw := size / 19
	for y in size:
		for x in size:
			var c := Color(0.29, 0.31, 0.33)
			var cx := (x % 12) - 6
			var cy := (y % 12) - 6
			var flip := ((x / 12) + (y / 12)) % 2 == 0
			if abs(cx + (cy if flip else -cy)) < 2 and abs(cy) < 4:
				c = Color(0.38, 0.4, 0.42)
			if x < bw or y < bw or x >= size - bw or y >= size - bw:
				c = Color(0.85, 0.66, 0.1) if ((x + y) / 16) % 2 == 0 else Color(0.06, 0.06, 0.06)
			var n := randf_range(-0.05, 0.05)
			img.set_pixel(x, y, Color(c.r + n, c.g + n, c.b + n))
	return ImageTexture.create_from_image(img)

static func blueprint_texture() -> ImageTexture:
	var img := Image.create(128, 96, false, Image.FORMAT_RGB8)
	img.fill(Color("1f4f8f"))
	for y in 96:
		for x in 128:
			if x % 8 == 0 or y % 8 == 0:
				img.set_pixel(x, y, Color("3a6aa8"))
	var white := Color("e8f2ff")
	for x in range(5, 123):
		img.set_pixel(x, 5, white); img.set_pixel(x, 90, white)
	for y in range(5, 91):
		img.set_pixel(5, y, white); img.set_pixel(122, y, white)
	for x in range(25, 70):
		img.set_pixel(x, 25, white); img.set_pixel(x, 60, white)
	for y in range(25, 61):
		img.set_pixel(25, y, white); img.set_pixel(69, y, white)
	return ImageTexture.create_from_image(img)
