extends Node2D
## 船舱内景：墙面 + 地面两层背景（各自在生态环境里换）+ 按脚底 y 排序的动物/装饰/食盆/便便/金币层 + 特效层。
## 画面上半是墙、下半是地面；墙和地面都是能左右平铺的瓦片，窗口多宽就铺多宽。
## 墙上的窗是挖空的，后面垫着航行画面（见 hud.show_view），窗里看到的就是当前航线的景色。
## 动物产的金币从身上掉到地板，点一下才进账。
## 和 Game 的当前舱数据同步：放入的动物从门口走进来，收回的走回门口；切舱时整间重建。

signal animal_clicked(animal)
signal decor_clicked(node)
signal message(text)

const Items := preload("res://scripts/items.gd")
const AnimalScript := preload("res://scripts/animal.gd")
const FxScript := preload("res://scripts/fx.gd")
const BOWL_TEX := preload("res://assets/kit/food/bowl.png")
const COIN_ROWS := ["..kkk..", ".kllgk.", "kllggdk", "klgggdk", "kgggddk", ".kgddk.", "..kkk.."]
const COIN_COL := {"k": Color8(122, 74, 22), "l": Color8(255, 236, 140), "g": Color8(236, 186, 64), "d": Color8(196, 136, 40)}

# 房间 290 高贴画面底边：墙 0～WALL_H，地面 WALL_H～ROOM_H（瓦片在 assets/kit/cabin，由云桌面 scene/cabin2/tools/cut.py 切）
const ROOM_H := 290
const WALL_H := 145
const FLOOR_TOP := Items.FLOOR_TOP     # 动物、装饰、食盆、金币脚底能到的范围
const FLOOR_BOT := Items.FLOOR_BOT
const X_MIN := 6
const DOOR_OUT := 40                   # 动物从画面右边外面走进来、走出去

var x_max := 954             # 右边界跟着窗口宽度走（_fit_room 维护）
var door_x := 1000           # 动物进出的位置：画面右边外面

var mode := "normal"        # normal / feed / pet
var locked := false
var eco_edit := false       # 生态环境面板开着时才能点选装饰
var moving_decor = null     # 正在移动的装饰节点

var bg_top: Sprite2D         # 窗口比房间高时，墙顶那一行往上拉满
var bg_wall: Sprite2D
var bg_floor: Sprite2D
var layer: Node2D
var fx_layer: Node2D
var animals: Dictionary = {}   # uid -> 动物节点
var _shown := -1
var _shown_bg := -1
var _shown_floor := -1
var _shown_w := -1
var _rub := 0.0
var _rub_warned := false
var _night_k := 0.0


func _ready() -> void:
	bg_top = _bg_sprite()
	bg_wall = _bg_sprite()
	bg_floor = _bg_sprite()
	layer = Node2D.new()
	layer.y_sort_enabled = true
	add_child(layer)
	fx_layer = Node2D.new()
	add_child(fx_layer)
	Game.cabin_changed.connect(_sync)
	Game.poop_added.connect(_on_poop_added)
	Game.coin_dropped.connect(_on_coin_dropped)
	Game.view_resized.connect(_sync)
	Game.view_resized.connect(_place_room)
	_place_room()
	Game.pos_of = func(uid: int):
		return animals[uid].pos_f if animals.has(uid) and is_instance_valid(animals[uid]) else null
	_sync()


func _place_room() -> void:
	position.y = Game.view_h - ROOM_H
	bg_floor.position.y = WALL_H
	bg_top.position.y = -position.y
	bg_top.scale.y = maxf(position.y, 0.0)


func _bg_sprite() -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	add_child(s)
	return s


# ---------------- 同步 ----------------
func _sync() -> void:
	var c: Dictionary = Game.cabin()
	_fit_room(c, _shown_w != Game.view_w)
	if _shown != Game.cur_cabin:
		var first := _shown < 0
		_shown = Game.cur_cabin
		for n in layer.get_children():
			n.queue_free()
		animals.clear()
		moving_decor = null
		if not first:
			modulate.a = 0.0
			create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
		for e in Game.cabin_animals():
			_make(e, false)
	else:
		var keep := {}
		for e in Game.cabin_animals():
			keep[int(e["uid"])] = true
			if not animals.has(int(e["uid"])):
				_make(e, true)
		for uid in animals.keys():
			if not keep.has(uid):
				if is_instance_valid(animals[uid]):
					animals[uid].leave()
				animals.erase(uid)
	var resized := _shown_w != Game.view_w
	_shown_w = Game.view_w
	if resized or _shown_bg != int(c["bg"]):
		_shown_bg = int(c["bg"])
		bg_wall.texture = load("res://assets/kit/cabin/wall_%d.png" % _shown_bg)
		bg_wall.region_rect = Rect2(0, 0, _shown_w, WALL_H)
		bg_top.texture = bg_wall.texture
		bg_top.region_rect = Rect2(0, 0, _shown_w, 1)
	if resized or _shown_floor != int(c["floor"]):
		_shown_floor = int(c["floor"])
		bg_floor.texture = load("res://assets/kit/cabin/floor_%d.png" % _shown_floor)
		bg_floor.region_rect = Rect2(0, 0, _shown_w, ROOM_H - WALL_H)
	_sync_decor()
	refresh_bowls()
	_sync_poops()
	_sync_coins()


## 房间宽度跟窗口走。窗口变窄时，把落在新右边界外面的动物、装饰、食盆、便便、金币挪回屋里。
func _fit_room(c: Dictionary, resized: bool) -> void:
	x_max = Game.view_w - 6
	door_x = Game.view_w + DOOR_OUT
	for key in ["decor", "bowls", "poops", "coins"]:
		for d in c[key]:
			if float(d["x"]) > x_max - 10:
				d["x"] = x_max - 10
	if resized:
		for a in animals.values():
			if is_instance_valid(a):
				a.fit_room()


func _make(e: Dictionary, enter: bool) -> void:
	var a = AnimalScript.new()
	a.setup(e, self)
	layer.add_child(a)
	animals[int(e["uid"])] = a
	if enter:
		a.enter_from_door()
	else:
		a.place_random()


func _clear_group(g: String) -> void:
	for n in layer.get_children():
		if n.is_in_group(g):
			n.queue_free()


func _sync_decor() -> void:
	for n in layer.get_children():
		if n.is_in_group("decor") and n != moving_decor:
			n.queue_free()
	for d in Game.cabin()["decor"]:
		if moving_decor and moving_decor.get_meta("d") == d:
			continue
		var s := Sprite2D.new()
		s.texture = load("res://assets/kit/decor/%s.png" % d["id"])
		s.centered = false
		var sz := s.texture.get_size()
		s.offset = Vector2(-int(sz.x / 2), -sz.y)
		s.flip_h = d["flip"]
		s.position = Vector2(float(d["x"]), float(d["y"]))
		s.set_meta("d", d)
		s.add_to_group("decor")
		layer.add_child(s)


func refresh_bowls() -> void:
	_clear_group("bowl")
	for b in Game.cabin()["bowls"]:
		var s := Sprite2D.new()
		s.texture = BOWL_TEX
		s.centered = false
		s.offset = Vector2(-9, -BOWL_TEX.get_height())
		s.position = Vector2(float(b["x"]), float(b["y"]))
		s.add_to_group("bowl")
		var f := Sprite2D.new()
		f.texture = load("res://assets/kit/food/%s_s.png" % b["food"])
		f.centered = false
		f.position = Vector2(-int(f.texture.get_width() / 2), -BOWL_TEX.get_height() - f.texture.get_height() + 4)
		s.add_child(f)
		layer.add_child(s)
	for a in animals.values():
		if is_instance_valid(a):
			a.notice_food()


func _sync_poops() -> void:
	_clear_group("poop")
	for p in Game.cabin()["poops"]:
		_add_poop_node(p)


func _on_poop_added(i: int, p: Dictionary) -> void:
	if i == Game.cur_cabin:
		_add_poop_node(p)


func _add_poop_node(p: Dictionary) -> void:
	var n := Node2D.new()
	n.position = Vector2(float(p["x"]), float(p["y"]))
	n.set_meta("p", p)
	n.add_to_group("poop")
	n.draw.connect(func():
		var dk := Color("4a2c14")
		var md := Color("7a4a22")
		var lt := Color("a8703a")
		n.draw_rect(Rect2(-4, -2, 9, 2), dk)
		n.draw_rect(Rect2(-3, -3, 7, 1), md)
		n.draw_rect(Rect2(-3, -4, 6, 1), dk)
		n.draw_rect(Rect2(-2, -5, 4, 1), md)
		n.draw_rect(Rect2(-1, -6, 2, 1), dk)
		n.draw_rect(Rect2(-2, -4, 1, 1), lt)
		n.draw_rect(Rect2(1, -3, 1, 1), lt))
	layer.add_child(n)


# ---------------- 地上的金币 ----------------
func _sync_coins() -> void:
	_clear_group("coin")
	for p in Game.cabin()["coins"]:
		_add_coin_node(p, 0.0)


func _on_coin_dropped(i: int, p: Dictionary, fresh: bool) -> void:
	if i != Game.cur_cabin:
		return
	if fresh:
		# 从动物身体中间掉下来
		var drop := 14.0
		var uid := int(p["uid"])
		if animals.has(uid) and is_instance_valid(animals[uid]):
			drop = clampf(float(animals[uid].h) * 0.5 + 4.0, 10.0, 60.0)
		_add_coin_node(p, drop)
		return
	for n in layer.get_children():
		if n.is_in_group("coin") and n.get_meta("p") == p:
			n.set_meta("t", 0.0)
			n.set_meta("h", 6.0)
			n.queue_redraw()


func _add_coin_node(p: Dictionary, drop: float) -> void:
	var n := Node2D.new()
	n.position = Vector2(float(p["x"]), float(p["y"]))
	n.set_meta("p", p)
	n.set_meta("h", drop)      # 起落高度
	n.set_meta("t", 0.0 if drop > 0.0 else 9.0)
	n.add_to_group("coin")
	n.draw.connect(_draw_coin.bind(n))
	layer.add_child(n)


## 落地动画：0.35 秒落下 + 一次小弹跳；地上的堆 n=1～3 枚叠着画
func _coin_y(n: Node2D) -> int:
	var t: float = n.get_meta("t")
	var h: float = n.get_meta("h")
	if t < 0.35:
		var k := t / 0.35
		return -int(round(h * (1.0 - k * k)))
	if t < 0.6:
		var k := (t - 0.35) / 0.25
		return -int(round(sin(k * PI) * 3.0))
	return 0


func _draw_coin(n: Node2D) -> void:
	var p: Dictionary = n.get_meta("p")
	var y := _coin_y(n)
	if y == 0:
		n.draw_rect(Rect2(-3, 0, 7, 1), Color(0, 0, 0, 0.22))
	var offs := [Vector2i(0, 0), Vector2i(-3, 1), Vector2i(3, 1)]
	var cnt := int(p["n"])
	for j in range(cnt - 1, -1, -1):
		var o: Vector2i = offs[j]
		for r in COIN_ROWS.size():
			var row: String = COIN_ROWS[r]
			for c in row.length():
				if row[c] != ".":
					n.draw_rect(Rect2(o.x + c - 3, o.y + y + r - 7, 1, 1), COIN_COL[row[c]])


func _pick_coin_at(p: Vector2):
	var best = null
	for n in layer.get_children():
		if n.is_in_group("coin") and Rect2(n.position + Vector2(-7, -10), Vector2(15, 12)).has_point(p):
			if best == null or n.position.y > best.position.y:
				best = n
	return best


# ---------------- 工具 ----------------
func random_floor_point(half_w: int) -> Vector2:
	return Vector2(randi_range(X_MIN + half_w, x_max - half_w), randi_range(FLOOR_TOP, FLOOR_BOT))


func spawn_fx(kind: String, at: Vector2, text := "") -> void:
	var f = FxScript.new()
	f.setup(kind, at, text)
	fx_layer.add_child(f)


func set_mode(m: String) -> void:
	mode = m
	_rub = 0.0


func start_move_decor(n: Sprite2D) -> void:
	moving_decor = n


## 装饰能摆的高度范围（位置记的是图的底边中点）：挂墙的在墙上，其余在地面上
func decor_y_range(id: String) -> Vector2i:
	if Items.decor_on_wall(id):
		return Vector2i(30, WALL_H - 10)
	return Vector2i(FLOOR_TOP, FLOOR_BOT)


# ---------------- 输入 ----------------
func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventMouseMotion:
		var p: Vector2 = make_input_local(event).position
		if moving_decor:
			var yr := decor_y_range(moving_decor.get_meta("d")["id"])
			moving_decor.position = Vector2(clampf(round(p.x), X_MIN + 8, x_max - 8), clampf(round(p.y), yr.x, yr.y))
		elif mode == "pet" and not locked and (event.button_mask & MOUSE_BUTTON_MASK_LEFT):
			var a = _pick(p)
			if a:
				_rub += event.relative.length()
				if _rub >= 30.0:
					_rub = 0.0
					_try_pet(a)
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = make_input_local(event).position
	if locked:
		message.emit("已锁定，点右上角的锁解开")
		return
	if moving_decor:
		var d: Dictionary = moving_decor.get_meta("d")
		d["x"] = int(moving_decor.position.x)
		d["y"] = int(moving_decor.position.y)
		moving_decor = null
		Game.decor_moved()
		get_viewport().set_input_as_handled()
		return
	var cn = _pick_coin_at(p)
	if cn:
		var got: int = Game.pick_coin(cn.get_meta("p"))
		spawn_fx("coin", cn.position + Vector2(0, -8), "+%d" % got)
		cn.queue_free()
		get_viewport().set_input_as_handled()
		return
	var hit = _pick(p)
	if hit:
		if mode == "pet":
			_try_pet(hit)
		else:
			hit.pet()
		animal_clicked.emit(hit)
		get_viewport().set_input_as_handled()
		return
	for n in layer.get_children():
		if n.is_in_group("poop") and Rect2(n.position + Vector2(-6, -8), Vector2(13, 10)).has_point(p):
			var got: int = Game.remove_poop(n.get_meta("p"))
			spawn_fx("coin", n.position + Vector2(0, -6), "+%d" % got)
			n.queue_free()
			get_viewport().set_input_as_handled()
			return
	if eco_edit:
		var dn = _pick_decor(p)
		if dn:
			decor_clicked.emit(dn)
			get_viewport().set_input_as_handled()
			return
	if mode == "feed":
		var at := Vector2(clampf(p.x, X_MIN + 10, x_max - 10), clampf(p.y, FLOOR_TOP, FLOOR_BOT))
		if Game.cur_food == "medicine":
			message.emit("药要点生病的动物喂，先在食物里选别的")
		elif Game.drop_bowl(at).is_empty():
			message.emit("%s没有了，去仓库-食物买" % Items.FOODS[Game.cur_food]["name"])
		get_viewport().set_input_as_handled()
		return
	animal_clicked.emit(null)
	decor_clicked.emit(null)


func _try_pet(a) -> void:
	if Game.pet(a.e):
		a.pet()
		_rub_warned = false
	elif not _rub_warned:
		_rub_warned = true
		message.emit("%s今天被摸够了，过一会儿再来" % a.e["name"])


## 从前往后（脚底 y 大的在前）找第一个点中不透明像素的动物
func _pick(p: Vector2):
	var list := animals.values().filter(func(a): return is_instance_valid(a) and a.state != AnimalScript.S.LEAVE)
	list.sort_custom(func(a, b): return a.position.y > b.position.y)
	for a in list:
		if a.hit_test(p):
			return a
	return null


func _pick_decor(p: Vector2):
	var list := layer.get_children().filter(func(n): return n.is_in_group("decor"))
	list.sort_custom(func(a, b): return a.position.y > b.position.y)
	for n in list:
		var r := Rect2(n.position + n.offset, n.texture.get_size())
		if r.has_point(p):
			return n
	return null


func _process(delta: float) -> void:
	var tgt := 1.0 if Game.is_night() else 0.0
	_night_k = move_toward(_night_k, tgt, delta * 0.5)
	var k := _night_k
	var col := Color(1, 1, 1).lerp(Color(0.55, 0.6, 0.85), k)
	bg_top.modulate = col
	bg_wall.modulate = col
	bg_floor.modulate = col
	layer.modulate = Color(1, 1, 1).lerp(Color(0.7, 0.72, 0.9), k)
	for n in layer.get_children():
		if n.is_in_group("coin") and float(n.get_meta("t")) < 0.6:
			n.set_meta("t", float(n.get_meta("t")) + delta)
			n.queue_redraw()
