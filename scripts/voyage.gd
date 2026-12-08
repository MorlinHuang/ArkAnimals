extends Node2D
## 航行画面（统一像素版素材 assets/voyage，参数照 scene/unify/out/info.json）。
## 画面比例照竞品桌宠（12-07 定）：逻辑高 290，海平线在顶部 31%（y=90），下面七成是海，船底在 70%（y=203），船宽约为画面高的 1.4 倍。
## 海平线以上的各层（天、云、远山、城墙、中景水面）原稿按 228 高画、水线在 186，整体上移 BG_DY 对齐海平线，顶上被窗口截掉。
## 天空底 → 太阳（屏幕固定）→ 云 → 地标（远景层，每段航程只出现一次）→ 远山 → 岸线 → 中景水面 → 中景物件（树、石、水里露出来的房顶塔尖）
## 地标默认画在远山后面（亚洲的富士山）；洲表里写了 lm_front 的画在远山前面（欧洲的铁塔这类建筑，前面是高雪山）。
## 一个洲可以有几个地标（lm.png、lm2.png、lm3.png…），每段航程轮一个。
## → 方舟（烟囱冒烟、船头浪花、船尾尾迹）→ 漂浮物；天上偶尔飞过几只海鸟。
## 画面最前面原来有一排近景浪和荷叶浮木，挡镜头，12-07 去掉了。
## 海面、水面和物件分开出图（云桌面 tools/sea_split.py → scene/unify/out/layers2），物件摆放在下面 MID_PROPS / NEAR_PROPS，
## 跟着所在层一起卷动、按层宽循环。
## 每个洲一套卷轴层，放在 assets/voyage/<洲 key>/，文件名都一样（SEA_LAYERS + sea + lm），换洲时整套换；
## 太阳、方舟各洲共用，在 assets/voyage/ 下；漂浮物和中景物件的图都在 props/ 下，哪个洲用哪几样看 Items.SEA_FLOATS 和下面 MID_PROPS。
## 四洲的岸线、海面、天空底色由云桌面 tools/voy_cont.py 生成；云、远山、地标、物件是各洲另画的（欧洲 tools/voy_eu2.py，其余三洲 tools/voy_c2.py）。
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
const HZ := 90                       # 海平线 y
const BG_DY := HZ - 186              # 原稿水线 186 → 海平线
const SHIP_BOTTOM := 203             # 船底 y
const SUN_POS := Vector2(179, 36 + BG_DY)
const LM_BOTTOM := 182 + BG_DY       # 地标图的底边 y：画在远山后面，脚被远山和远水挡住
const SEA_LAYERS := ["sky_bg", "clouds_loop", "far_loop", "mid_wall", "mid_water"]
const PEEK_DY := 28                  # 垫在船舱后面时整幅往下挪这么多：海平线落到窗的下沿附近，窗里多看到些天和远山
const CHIMNEY := Vector2(330, 12)    # 烟囱口在船图里的位置
## 中景散件：[图名, 在循环层里的 x, 底边 y（原稿坐标，水面顶 y=186）]。亚洲是树和石头（层宽 874）；
## 其余四洲是从水里露出来的东西：欧洲塔尖、风车、电话亭（层宽 773），非洲泥塔、猴面包树、法老像（847），
## 美洲图腾柱、石像、校车顶（862），澳洲珊瑚、桉树、路牌（884）。
const MID_PROPS := {
	"asia": [["rock", 22, 201], ["tree", 196, 213], ["rocks", 318, 205], ["bush", 520, 212], ["tree", 676, 211], ["rock", 800, 202]],
	"europe": [["spire", 40, 206], ["lamp", 150, 200], ["mill", 250, 210], ["postbox", 372, 202], ["roof", 452, 207],
		["cypress", 566, 204], ["phone", 640, 209], ["arch", 706, 201]],
	"africa": [["mudspire", 30, 206], ["papyrus", 130, 203], ["baobab", 228, 210], ["obelisk", 348, 204], ["hut", 430, 207],
		["acacia", 548, 210], ["pots", 672, 202], ["pharaoh", 760, 207]],
	"america": [["totem", 34, 207], ["jungle", 132, 204], ["moai", 250, 208], ["barn", 340, 204], ["palm", 452, 210],
		["bus", 548, 203], ["tank", 670, 208], ["cactus", 770, 205]],
	"oceania": [["coral", 30, 203], ["gum", 124, 210], ["sign", 236, 205], ["tinroof", 318, 204], ["boab", 442, 210],
		["redrock", 556, 203], ["pump", 676, 209], ["mangrove", 770, 205]],
}

var sky: Sprite2D
var sun: Sprite2D
var clouds: Sprite2D
var landmark: Sprite2D        # 当前这个洲用的地标节点：lm_back 或 lm_front
var lm_back: Sprite2D         # 远山后面
var lm_front: Sprite2D        # 远山前面、岸线后面
var lms: Array[Texture2D] = []   # 当前这个洲的地标图，每段航程轮一个
var far: Sprite2D
var mid_wall: Sprite2D
var mid_water: Sprite2D
var sea: SeaFill
var waterline: Waterline
var mid_props: PropStrip
var ship: Sprite2D
var birds: Birds
var smoke: Smoke
var wake: Wake
var floats_layer: Node2D
var fx_layer: Node2D
var _float_t := 0.0
var _night_k := 0.0
var _clock := 0.0
var _in_sea := INF            # 从海图开进当前海域后过了几秒（读档进来不算刚开进来）
var _loops: Array = []
var _layers: Dictionary = {}  # 层文件名 -> 循环层
## 船舱视图时航行画面垫在船舱后面，从墙上的窗里透出去：只留景，不画方舟和漂浮物，也不接鼠标
var peek := false: set = set_peek


func _ready() -> void:
	sky = _loop(BG_DY)
	sun = _spr("sun")
	sun.position = SUN_POS
	clouds = _loop(BG_DY)
	birds = Birds.new()
	add_child(birds)
	lm_back = _lm_node()
	far = _loop(FAR_DY + BG_DY)
	lm_front = _lm_node()
	mid_wall = _loop(BG_DY)
	sea = SeaFill.new()
	add_child(sea)
	mid_water = _loop(BG_DY)
	mid_props = PropStrip.new()
	mid_props.position.y = BG_DY
	add_child(mid_props)
	_layers = {"sky_bg": sky, "clouds_loop": clouds, "far_loop": far, "mid_wall": mid_wall, "mid_water": mid_water}
	_load_sea()
	ship = _spr("ship")
	smoke = Smoke.new()
	add_child(smoke)
	waterline = Waterline.new()
	waterline.sea = sea
	add_child(waterline)
	wake = Wake.new()          # 画在吃水线上面，船头的白沫才不会被盖掉
	wake.sea = sea
	add_child(wake)
	floats_layer = Node2D.new()
	add_child(floats_layer)
	fx_layer = Node2D.new()
	add_child(fx_layer)
	_float_t = 6.0
	Game.view_resized.connect(_fit_width)
	Game.sea_changed.connect(_on_sea_changed)
	_fit_width()
	_layout()


func set_peek(v: bool) -> void:
	peek = v
	position.y = PEEK_DY if v else 0
	for n in [ship, smoke, waterline, wake, floats_layer, fx_layer]:
		n.visible = not v


func _spr(name: String) -> Sprite2D:
	var s := Sprite2D.new()
	s.texture = load(D + name + ".png")
	s.centered = false
	add_child(s)
	return s


func _lm_node() -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.visible = false
	add_child(s)
	return s


## 循环层：贴图开重复，用 region 卷动（y 可以是负的，顶上露出画面外的部分不画）。贴图由 _load_sea 按洲换
func _loop(dy: int) -> Sprite2D:
	var s := Sprite2D.new()
	s.centered = false
	s.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	s.region_enabled = true
	s.position = Vector2(0, dy)
	add_child(s)
	_loops.append(s)
	return s


## 换上当前所在洲的整套卷轴层。开阔海面的颜色是从中景水面底色往下渐深的，两层接得上
func _load_sea() -> void:
	var key: String = Game.cur_sea()["key"]
	var dir := D + key + "/"
	for n in SEA_LAYERS:
		var s: Sprite2D = _layers[n]
		s.texture = load(dir + n + ".png")
		s.region_rect = Rect2(s.region_rect.position.x, 0, Game.view_w, s.texture.get_height())
	lms.clear()
	var lm_path := dir + "lm.png"
	while ResourceLoader.exists(lm_path):
		lms.append(load(lm_path))
		lm_path = dir + "lm%d.png" % (lms.size() + 1)
	lm_back.visible = false
	lm_front.visible = false
	landmark = lm_front if Game.cur_sea().get("lm_front", false) else lm_back
	sea.setup(load(dir + "sea.png"), HZ + 40)
	sea.bottom = Game.view_h
	mid_props.tile_w = mid_wall.texture.get_width()
	mid_props.items.clear()
	for it in MID_PROPS.get(key, []):
		mid_props.items.append([load(D + "props/" + it[0] + ".png"), it[1], it[2]])
	mid_props.queue_redraw()


## 循环层的可见宽度跟窗口走（天空左右一样，也当循环层铺）
func _fit_width() -> void:
	for s in _loops:
		var r: Rect2 = s.region_rect
		r.size.x = Game.view_w
		s.region_rect = r
	sea.bottom = Game.view_h
	sea.queue_redraw()


func _scroll(s: Sprite2D, px: float) -> void:
	var r := s.region_rect
	r.position.x = -floor(px)       # 景物往右退
	s.region_rect = r


func _layout() -> void:
	var t := Game.voyage_time()
	_scroll(clouds, t * BASE * SP["clouds"])
	var far_px := t * BASE * SP["far"]
	_scroll(far, far_px)
	for s in [mid_wall, mid_water]:
		_scroll(s, t * BASE * SP["mid"])
	mid_props.set_offset(t * BASE * SP["mid"])
	sea.set_offset(t * BASE, _clock)
	# 地标（亚洲是富士山）：每段航程开头、或刚从海图开进来，LANDMARK_AT 秒后从左边远处迎面出现，随远景层往右退
	landmark.texture = lms[int(Game.voyage["leg"]) % lms.size()]
	var tl := minf(t, _in_sea)
	var fx := -landmark.texture.get_width() + (tl - Items.LANDMARK_AT) * BASE * SP["far"]
	landmark.visible = tl >= Items.LANDMARK_AT and fx < float(Game.view_w)
	landmark.position = Vector2(floor(fx), LM_BOTTOM - landmark.texture.get_height())
	var sw := ship.texture.get_width()
	var sh := ship.texture.get_height()
	var bob := int(round(1.6 * sin(_clock * 1.3) + 0.6 * sin(_clock * 2.9)))   # 大浪慢起伏叠一点小碎浪
	var drift := int(round(6.0 * sin(_clock * 0.35)))
	ship.position = Vector2((Game.view_w - sw) / 2 + drift, SHIP_BOTTOM - sh + bob)
	waterline.place(ship.position.x, sw, _clock)
	wake.place(ship.position.x, sw, _clock)
	smoke.origin = ship.position + CHIMNEY
	sun.self_modulate = Color.WHITE * (1.0 + 0.06 * sin(_clock * 0.9))
	sun.self_modulate.a = 1.0


## 换了洲：换上这个洲的整套景，重新从左边迎来当地地标
func _on_sea_changed() -> void:
	_in_sea = 0.0
	_load_sea()


func _process(delta: float) -> void:
	_clock += delta
	_in_sea += delta
	_layout()
	var tgt := 1.0 if Game.is_night() else 0.0
	_night_k = move_toward(_night_k, tgt, delta * 0.5)
	var col := Color(1, 1, 1).lerp(Color(0.5, 0.55, 0.85), _night_k)
	for s in [sky, clouds, birds, lm_back, lm_front, far, mid_wall, sea, mid_water, mid_props, wake, ship, smoke, waterline, floats_layer]:
		s.modulate = col
	sun.modulate.a = 1.0 - _night_k
	if not visible or peek:
		return
	_float_t -= delta
	if _float_t <= 0.0:
		_float_t = Items.float_interval(int(Game.voyage["eng"]))
		spawn_float()


# ---------------- 漂浮物 ----------------
func spawn_float(kind := "") -> Node2D:
	if kind == "":
		var ks := Items.float_kinds(Game.cur_sea()["key"])
		kind = ks[randi() % ks.size()]
	var f := FloatItem.new()
	f.kind = kind
	f.font = Kit.font()
	f.pos_f = Vector2(-24.0, randf_range(218.0, 232.0) + Game.view_h - Game.VIEW_H)   # 船底下面的开阔海面
	f.speed = BASE * SP["near"] * randf_range(0.75, 0.9)
	f.phase = randf() * TAU
	floats_layer.add_child(f)
	return f


func _unhandled_input(event: InputEvent) -> void:
	if not visible or peek:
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
	var kind := "crate"
	var pos_f := Vector2.ZERO
	var speed := 60.0
	var phase := 0.0
	var t := 0.0
	var font: Font

	func _process(delta: float) -> void:
		t += delta
		pos_f.x += speed * delta
		if pos_f.x > Game.view_w + 20.0:
			queue_free()
			return
		position = Vector2(round(pos_f.x), round(pos_f.y + sin(t * 2.4 + phase) * 1.5))
		queue_redraw()

	func hit(p: Vector2) -> bool:
		var sz := tex().get_size()
		return Rect2(position + Vector2(-sz.x / 2 - 4, -sz.y - 20), Vector2(sz.x + 8, sz.y + 24)).has_point(p)

	var _tex: Texture2D        # 必须自己持有：资源缓存是弱引用，只在 _draw 里临时 load 会被释放、画成白块

	func tex() -> Texture2D:
		if _tex == null:
			_tex = load("res://assets/voyage/props/%s.png" % kind)
		return _tex

	func _draw() -> void:
		var tx := tex()
		draw_texture(tx, Vector2(-floor(tx.get_width() / 2.0), -tx.get_height()))
		# 小牌子
		var label := "漂浮物"
		var w := int(font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x) + 6
		var y := -tx.get_height() - 17 + (1 if fmod(t, 1.0) < 0.5 else 0)
		var r := Rect2(-w / 2, y, w, 14)
		draw_rect(r, INK)
		draw_rect(r.grow(-1), Color8(246, 231, 196))
		draw_rect(Rect2(-1, y + 14, 3, 1), INK)
		draw_rect(Rect2(0, y + 15, 1, 1), INK)
		draw_string(font, Vector2(-w / 2 + 3, y + 11), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color8(74, 44, 23))


## 开阔海面：海平线下到画面底，颜色从中景水面底色往下渐深，水面上有一道道反光短线；
## 越靠下（越近）的反光卷得越快，从中景速度过渡到近景速度。
## 每条带再左右荡一点（越近荡得越大），水面上撒一批一明一灭的粼光，跟着水流走。
class SeaFill extends Node2D:
	const GLINTS := 70           # 粼光个数（按一张海面贴图的宽度撒，随贴图循环）
	const MID_SP := 0.5          # 顶上（远处）跟中景一样慢
	const NEAR_SP := 1.2         # 底下（近处）跟近浪一样快
	const BAND := 4              # 每 4 行一条，按深度各自卷动，出透视感
	var tex: Texture2D
	var rows: Array = []         # 每行平均色（吃水线、画面比贴图高时补底用）
	var top := 130
	var bottom := 290
	var off := 0.0
	var clock := 0.0
	var glints: Array = []       # [x, y, 相位, 周期]

	func setup(t: Texture2D, y0: int) -> void:
		tex = t
		top = y0
		rows.clear()
		glints.clear()
		var rng := RandomNumberGenerator.new()
		rng.seed = 20261207
		for i in GLINTS:
			glints.append([rng.randi_range(0, t.get_width() - 1), rng.randi_range(2, t.get_height() - 3), rng.randf() * TAU, rng.randf_range(1.6, 3.4)])
		var img := t.get_image()
		if img.is_compressed():
			img.decompress()
		for y in img.get_height():
			var c := Color(0, 0, 0, 0)
			for x in range(0, img.get_width(), 2):
				c += img.get_pixel(x, y)
			rows.append(c / ceilf(img.get_width() / 2.0))

	func set_offset(px: float, t: float) -> void:
		off = px
		clock = t
		queue_redraw()

	## 第 y 行（贴图坐标）此刻往左卷了多少像素：水流 + 左右荡
	func shift_at(y: int) -> int:
		var k := float(y) / tex.get_height()
		var sway := (0.6 + 2.0 * k) * sin(clock * 1.1 + y * 0.21)
		return int(off * lerpf(MID_SP, NEAR_SP, k) - sway)

	func color_at(y: int) -> Color:
		return rows[clampi(y - top, 0, rows.size() - 1)]

	func _draw() -> void:
		var th := tex.get_height()
		var tw := tex.get_width()
		var vw := Game.view_w
		for y in range(0, th, BAND):
			var sx := posmod(-shift_at(y), tw)
			var hh := mini(BAND, th - y)
			var x := -sx
			while x < vw:
				draw_texture_rect_region(tex, Rect2(x, top + y, tw, hh), Rect2(0, y, tw, hh))
				x += tw
		if bottom > top + th:
			draw_rect(Rect2(0, top + th, vw, bottom - top - th), rows[-1])
		for g in glints:
			var a := sin(clock * TAU / float(g[3]) + float(g[2]))
			if a < 0.55:
				continue
			var gy := int(g[1])
			var gw := 3 if a > 0.9 else 2
			var col: Color = rows[gy].lightened(0.55 if a > 0.9 else 0.3)
			var gx := posmod(int(g[0]) + shift_at(gy - gy % BAND), tw)
			while gx < vw:
				draw_rect(Rect2(gx, top + gy, gw, 1), col)
				gx += tw


## 吃水线：船图底边是平切的，盖几行海水色在船底上，让船“泡”在水里，上沿一圈浪花随时间闪动
class Waterline extends Node2D:
	const DEPTH := 6
	var sea: SeaFill
	var x0 := 0.0
	var w := 0
	var t := 0.0

	func place(x: float, width: int, clock: float) -> void:
		x0 = x
		w = width
		t = clock
		queue_redraw()

	func _draw() -> void:
		var y0 := SHIP_BOTTOM - DEPTH
		for y in range(y0, SHIP_BOTTOM + 2):
			draw_rect(Rect2(x0 - 6, y, w + 12, 1), sea.color_at(y))
		var foam := sea.color_at(y0).lightened(0.45)
		var ph := int(t * 6.0)
		for x in range(-6, w + 6, 3):
			if (x / 3 + ph) % 4 != 0:
				draw_rect(Rect2(x0 + x, y0 - 1, 2, 1), foam)
		for x in [-8, -10, w + 7, w + 9]:
			draw_rect(Rect2(x0 + x, y0 + 1 + (ph + x) % 2, 2, 1), foam)


## 船头浪花和船尾尾迹：船向左开，船头（左）顶起一小堆白沫，船尾（右）拖出几道往后退、越远越淡的白线
class Wake extends Node2D:
	var sea: SeaFill
	var x0 := 0.0
	var w := 0
	var t := 0.0

	func place(x: float, width: int, clock: float) -> void:
		x0 = x
		w = width
		t = clock
		queue_redraw()

	func _draw() -> void:
		var y0 := SHIP_BOTTOM - 4
		var foam := sea.color_at(y0).lightened(0.6)
		# 船尾尾迹：三道线，一段一段往右漂
		for row in 4:
			var y := y0 + row * 3
			var ph := fmod(t * (22.0 - row * 4.0) + row * 7.0, 14.0)
			var x := ph
			while x < 90.0 + row * 20.0:
				var k := 1.0 - x / (90.0 + row * 20.0)
				var c := foam
				c.a = 0.95 * k
				draw_rect(Rect2(x0 + w + 4 + int(x), y + int(round(sin(t * 2.0 + x * 0.2))), 3 + int(8 * k), 1), c)
				x += 14.0
		# 船头浪花：几颗白沫往左上蹦起再落下
		for i in 9:
			var p := fmod(t * 1.3 + i * 0.111, 1.0)
			var c2 := foam
			c2.a = 1.0 - p * p
			draw_rect(Rect2(x0 + 6 - int(p * (10 + i * 2)), y0 + 2 - int(sin(p * PI) * (4 + i % 4)), 2, 2), c2)
		for i in 4:
			if (int(t * 5.0) + i) % 3 != 0:
				draw_rect(Rect2(x0 - 4 + i * 4, y0 + 2 + i % 2, 3, 1), foam)


## 烟囱的烟：一小团一小团往上冒，被风带着往船尾（右）飘，越飘越大越淡
class Smoke extends Node2D:
	var origin := Vector2.ZERO
	var puffs: Array = []      # [位置, 已过秒数, 寿命, 摆动相位]
	var _t := 0.0

	func _process(delta: float) -> void:
		_t -= delta
		if _t <= 0.0:
			_t = randf_range(0.26, 0.42)
			puffs.append([origin + Vector2(randf_range(-1, 1), 0), 0.0, randf_range(2.8, 3.8), randf() * TAU])
		for p in puffs:
			p[1] += delta
			var k: float = p[1] / p[2]
			p[0] += Vector2(3.0 + 11.0 * k + sin(p[1] * 2.0 + p[3]) * 2.0, -9.0 + 3.0 * k) * delta
		puffs = puffs.filter(func(p): return p[1] < p[2])
		queue_redraw()

	func _draw() -> void:
		for p in puffs:
			var k: float = p[1] / p[2]
			var sz := 3 + int(k * 6.0)
			var c := Color8(250, 240, 232)
			c.a = 0.92 * sqrt(1.0 - k)
			var at := Vector2(round(p[0].x - sz / 2.0), round(p[0].y - sz / 2.0))
			draw_rect(Rect2(at + Vector2(1, 0), Vector2(sz - 2, sz)), c)
			draw_rect(Rect2(at + Vector2(0, 1), Vector2(sz, sz - 2)), c)


## 天上的海鸟：隔一阵飞过一小群，远远的剪影，扇两下滑一下
class Birds extends Node2D:
	const INK := Color8(70, 48, 92)
	var flock: Array = []      # [位置, 速度, 扇翅相位]
	var _t := 3.0

	func _process(delta: float) -> void:
		_t -= delta
		if _t <= 0.0:
			_t = randf_range(9.0, 20.0)
			var dir := -1.0 if randf() < 0.7 else 1.0
			var x := Game.view_w + 10.0 if dir < 0 else -10.0
			var y := randf_range(10.0, 60.0)
			var sp := randf_range(16.0, 26.0) * dir
			for i in randi_range(2, 4):
				flock.append([Vector2(x - dir * i * randf_range(9.0, 14.0), y + i * randf_range(-5.0, 5.0)), sp, randf() * TAU])
		for b in flock:
			b[0].x += b[1] * delta
			b[0].y += sin(b[2] * 0.3) * 2.0 * delta
			b[2] += delta * 7.0
		flock = flock.filter(func(b): return b[0].x > -40.0 and b[0].x < Game.view_w + 40.0)
		queue_redraw()

	func _draw() -> void:
		for b in flock:
			var x := int(round(b[0].x))
			var y := int(round(b[0].y))
			var s := sin(b[2])
			var up := -1 if s > 0.3 else (1 if s < -0.5 else 0)    # 翅尖抬起 / 放平 / 压下
			draw_rect(Rect2(x, y, 2, 1), INK)
			draw_rect(Rect2(x - 2, y + up, 2, 1), INK)
			draw_rect(Rect2(x + 2, y + up, 2, 1), INK)
			if up != 0:
				draw_rect(Rect2(x - 3, y + up * 2, 1, 1), INK)
				draw_rect(Rect2(x + 4, y + up * 2, 1, 1), INK)


## 一层里的固定物件：按层宽循环，跟着层卷动（景物往右退）
class PropStrip extends Node2D:
	var tile_w := 960
	var items: Array = []      # [贴图, x, 底边 y]
	var off := 0

	func set_offset(px: float) -> void:
		var o := int(floor(px)) % tile_w
		if o != off:
			off = o
			queue_redraw()

	func _draw() -> void:
		var vw := Game.view_w
		for it in items:
			var tx: Texture2D = it[0]
			var x := posmod(int(it[1]) + off, tile_w)
			while x - tile_w + tx.get_width() > 0:
				x -= tile_w
			while x < vw:
				draw_texture(tx, Vector2(x, int(it[2]) - tx.get_height()))
				x += tile_w
