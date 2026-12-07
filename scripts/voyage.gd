extends Node2D
## 航行画面（统一像素版素材 assets/voyage，参数照 scene/unify/out/info.json）：
## 天空底 → 太阳（屏幕固定）→ 云 → 富士山地标（远景层，整段航区只出现一次）→ 远山 → 长城中景 → 方舟 → 近景浪 → 漂浮物。
## 船向左开，景物往右退；卷动按 Game.voyage_time() 走，所以切走再切回来画面是连着的。
## 漂浮物只在航行画面开着时漂来（间隔看方舟引擎等级），从左边进、右边出，点它打捞。

signal float_salvaged(result: Dictionary, at: Vector2)
signal message(text)

const Items := preload("res://scripts/items.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const D := "res://assets/voyage/"
const BASE := 60.0
const SP := {"clouds": 0.05, "far": 0.2, "mid": 0.5, "near": 1.2}
const FAR_DY := -46
const SUN_POS := Vector2(179, 36)
const FUJI_Y := 115 - 46
const SHIP_PORT := 0.793

var sky: Sprite2D
var sun: Sprite2D
var clouds: Sprite2D
var fuji: Sprite2D
var far: Sprite2D
var mid: Sprite2D
var ship: Sprite2D
var near: Sprite2D
var floats_layer: Node2D
var fx_layer: Node2D
var _float_t := 0.0
var _night_k := 0.0
var _clock := 0.0


func _ready() -> void:
	sky = _spr("sky_bg")
	sun = _spr("sun")
	sun.position = SUN_POS
	clouds = _loop("clouds_loop", 0)
	fuji = _spr("lm_fuji")
	far = _loop("far_loop", FAR_DY)
	mid = _loop("mid_loop", 0)
	ship = _spr("ship60")
	near = _loop("near_loop", 228 - 160 + 8)
	floats_layer = Node2D.new()
	add_child(floats_layer)
	fx_layer = Node2D.new()
	add_child(fx_layer)
	_float_t = 6.0
	_layout()


func _spr(name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(D + name + ".png")
	s.centered = false
	add_child(s)
	return s


## 循环层：贴图开重复，用 region 卷动
func _loop(name: String, dy: int) -> Sprite2D:
	var s := _spr(name)
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.position = Vector2(0, maxi(dy, 0))
	var h := s.texture.get_height()
	s.region_rect = Rect2(0, maxi(-dy, 0), 960, h - maxi(-dy, 0))
	return s


func _scroll(s: Sprite2D, px: float) -> void:
	var r := s.region_rect
	r.position.x = -floor(px)       # 景物往右退
	s.region_rect = r


func _layout() -> void:
	var t := Game.voyage_time()
	_scroll(clouds, t * BASE * SP["clouds"])
	var far_px := t * BASE * SP["far"]
	_scroll(far, far_px)
	_scroll(mid, t * BASE * SP["mid"])
	_scroll(near, t * BASE * SP["near"])
	# 富士山：指定航区里，进入 FUJI_AT 秒后从左边远处迎面出现，随远景层往右退，整段只这一次
	var fx := -fuji.texture.get_width() + (t - Items.FUJI_AT) * BASE * SP["far"]
	fuji.visible = int(Game.voyage["leg"]) % Items.SEAS.size() == Items.FUJI_LEG and t >= Items.FUJI_AT and fx < 960.0
	fuji.position = Vector2(floor(fx), FUJI_Y)
	var sw := ship.texture.get_width()
	var sh := ship.texture.get_height()
	var bob := int(round(sin(_clock * 1.6)))
	var drift := int(round(6.0 * sin(_clock * 0.35)))
	ship.position = Vector2((960 - sw) / 2 + drift, round(193.0 - SHIP_PORT * sh) + bob)


func _process(delta: float) -> void:
	_clock += delta
	_layout()
	var tgt := 1.0 if Game.is_night() else 0.0
	_night_k = move_toward(_night_k, tgt, delta * 0.5)
	var col := Color(1, 1, 1).lerp(Color(0.5, 0.55, 0.85), _night_k)
	for s in [sky, clouds, fuji, far, mid, ship, near, floats_layer]:
		s.modulate = col
	sun.modulate.a = 1.0 - _night_k
	if not visible:
		return
	_float_t -= delta
	if _float_t <= 0.0:
		_float_t = Items.float_interval(int(Game.voyage["eng"]))
		spawn_float()


# ---------------- 漂浮物 ----------------
func spawn_float(kind := "") -> Node2D:
	if kind == "":
		var ks := Items.FLOAT_KINDS.keys()
		kind = ks[randi() % ks.size()]
	var f := FloatItem.new()
	f.kind = kind
	f.font = Kit.font()
	f.pos_f = Vector2(-16.0, randf_range(196.0, 210.0))
	f.speed = BASE * SP["near"] * randf_range(0.75, 0.9)
	f.phase = randf() * TAU
	floats_layer.add_child(f)
	return f


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if not (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		return
	var p: Vector2 = make_input_local(event).position
	for f in floats_layer.get_children():
		if f.hit(p):
			salvage(f)
			get_viewport().set_input_as_handled()
			return


func salvage(f) -> void:
	var at: Vector2 = f.position
	f.queue_free()
	var fx = preload("res://scripts/fx.gd").new()
	fx.setup("sparkle", at + Vector2(0, -6))
	fx_layer.add_child(fx)
	var r := Game.salvage()
	var c = preload("res://scripts/fx.gd").new()
	c.setup("coin", at + Vector2(0, -12), "+%d" % int(r["coins"]))
	fx_layer.add_child(c)
	float_salvaged.emit(r, at)


## 一个漂浮物：随近景浪往右漂、上下起伏，头上一块“漂浮物”小牌子
class FloatItem extends Node2D:
	const INK := Color8(59, 35, 20)
	const WOOD := Color8(176, 112, 58)
	const WOOD_D := Color8(128, 78, 38)
	const WOOD_L := Color8(214, 158, 92)
	var kind := "crate"
	var pos_f := Vector2.ZERO
	var speed := 60.0
	var phase := 0.0
	var t := 0.0
	var font: Font

	func _process(delta: float) -> void:
		t += delta
		pos_f.x += speed * delta
		if pos_f.x > 980.0:
			queue_free()
			return
		position = Vector2(round(pos_f.x), round(pos_f.y + sin(t * 2.4 + phase) * 1.5))
		queue_redraw()

	func hit(p: Vector2) -> bool:
		return Rect2(position + Vector2(-14, -34), Vector2(28, 38)).has_point(p)

	func _draw() -> void:
		match kind:
			"crate":
				draw_rect(Rect2(-10, -16, 20, 16), INK)
				draw_rect(Rect2(-9, -15, 18, 14), WOOD)
				draw_rect(Rect2(-9, -15, 18, 1), WOOD_L)
				draw_rect(Rect2(-9, -10, 18, 1), WOOD_D)
				draw_rect(Rect2(-9, -6, 18, 1), WOOD_D)
				draw_rect(Rect2(-9, -15, 2, 14), WOOD_D)
				draw_rect(Rect2(7, -15, 2, 14), WOOD_D)
			"barrel":
				draw_rect(Rect2(-6, -18, 12, 18), INK)
				draw_rect(Rect2(-8, -15, 16, 12), INK)
				draw_rect(Rect2(-5, -17, 10, 16), WOOD)
				draw_rect(Rect2(-7, -14, 14, 10), WOOD)
				draw_rect(Rect2(-7, -14, 14, 1), Color8(120, 120, 128))
				draw_rect(Rect2(-7, -5, 14, 1), Color8(120, 120, 128))
				draw_rect(Rect2(-3, -17, 2, 16), WOOD_L)
			"bottle":
				draw_rect(Rect2(-9, -9, 15, 9), INK)
				draw_rect(Rect2(6, -7, 4, 5), INK)
				draw_rect(Rect2(-8, -8, 13, 7), Color8(150, 210, 190))
				draw_rect(Rect2(-8, -8, 13, 1), Color8(210, 245, 230))
				draw_rect(Rect2(6, -6, 3, 3), Color8(176, 112, 58))
				draw_rect(Rect2(-5, -6, 7, 3), Color8(246, 231, 196))
		# 小牌子
		var label := "漂浮物"
		var w := int(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 6
		var y := -34 + (1 if fmod(t, 1.0) < 0.5 else 0)
		var r := Rect2(-w / 2, y, w, 14)
		draw_rect(r, INK)
		draw_rect(r.grow(-1), Color8(246, 231, 196))
		draw_rect(Rect2(-1, y + 14, 3, 1), INK)
		draw_rect(Rect2(0, y + 15, 1, 1), INK)
		draw_string(font, Vector2(-w / 2 + 3, y + 11), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color8(74, 44, 23))
