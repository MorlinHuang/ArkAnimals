extends "res://scripts/ui/panel_base.gd"
## 生态环境面板：背景（墙面 + 窗外景色，船舱样子不变）/ 地面 / 装饰。
## 背景、地面买一次所有舱都能用，每间舱各自选用；装饰买了进库存，摆进当前舱后点它可移动 / 翻转 / 收回。

const WIN := Rect2i(137, 70, 70, 58)      # 色板截取：第一扇窗连窗框
const FLR := Rect2i(300, 187, 70, 33)     # 色板截取：一段地板
const CabinScript := preload("res://scripts/cabin.gd")

var sel_bg := -1
var sel_floor := -1
var sel_decor := ""
var _bg_sw: Dictionary = {}
var _fl_sw: Dictionary = {}


func _title() -> String:
	return "生态环境"


func _icon() -> String:
	return "sprout"


func _subs() -> Array:
	return [["bg", "背景", "sprout"], ["floor", "地面", "tools"], ["decor", "装饰", "crate"]]


func _fill() -> void:
	clear(detail)
	clear(filter_row)
	match sub:
		"bg":
			filter_row.add_child(Kit.label("只换墙面和窗外景色，每间舱各自选", Kit.MUTED))
			_fill_bg()
		"floor":
			filter_row.add_child(Kit.label("买一次所有舱都能用", Kit.MUTED))
			_fill_floor()
		"decor":
			filter_row.add_child(Kit.label("点船舱里摆好的装饰：移动 / 翻转 / 收回", Kit.MUTED))
			_fill_decor()


# ---- 色板（运行时从背景图截一块） ----
func _bg_swatch(k: int) -> Texture2D:
	if not _bg_sw.has(k):
		var view: Image = load("res://assets/kit/cabin/view_%d.png" % k).get_image()
		var wall: Image = load("res://assets/kit/cabin/wall_%d.png" % k).get_image()
		view.convert(Image.FORMAT_RGBA8)
		wall.convert(Image.FORMAT_RGBA8)
		var img := Image.create(WIN.size.x, WIN.size.y, false, Image.FORMAT_RGBA8)
		img.blit_rect(view, WIN, Vector2i.ZERO)
		img.blend_rect(wall, Rect2i(WIN.position + Vector2i(0, CabinScript.WALL_EXTRA), WIN.size), Vector2i.ZERO)   # 墙图上面加高过
		_bg_sw[k] = ImageTexture.create_from_image(img)
	return _bg_sw[k]


func _floor_swatch(k: int) -> Texture2D:
	if not _fl_sw.has(k):
		var at := AtlasTexture.new()
		at.atlas = load("res://assets/kit/cabin/floor_%d.png" % k)
		at.region = Rect2(FLR)
		_fl_sw[k] = at
	return _fl_sw[k]


func _cont_count(cont: String) -> int:
	return Game.cabin_animals().filter(func(e): return AnimalDB.by_id[e["id"]]["continent"] == cont).size()


# ================= 背景 =================
func _fill_bg() -> void:
	new_grid(3)
	if sel_bg < 0:
		sel_bg = int(Game.cabin()["bg"])
	for k in Items.BGS.size():
		var b := add_slot(74, 62, _bg_swatch(k), k == sel_bg, _on_pick_bg.bind(k), Items.BGS[k]["name"])
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		_mark_own(b, k == int(Game.cabin()["bg"]), k in Game.owned_bg)
	_detail_env(Items.BGS[sel_bg], sel_bg == int(Game.cabin()["bg"]), sel_bg in Game.owned_bg, 15)


func _on_pick_bg(k: int) -> void:
	sel_bg = k
	refresh()


# ================= 地面 =================
func _fill_floor() -> void:
	new_grid(3)
	if sel_floor < 0:
		sel_floor = int(Game.cabin()["floor"])
	for k in Items.FLOORS.size():
		var b := add_slot(74, 37, _floor_swatch(k), k == sel_floor, _on_pick_floor.bind(k), Items.FLOORS[k]["name"])
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
		_mark_own(b, k == int(Game.cabin()["floor"]), k in Game.owned_floor)
	_detail_env(Items.FLOORS[sel_floor], sel_floor == int(Game.cabin()["floor"]), sel_floor in Game.owned_floor, 10)


func _on_pick_floor(k: int) -> void:
	sel_floor = k
	refresh()


func _mark_own(b: Button, using: bool, owned: bool) -> void:
	if using:
		corner(b, Kit.GREEN_L)
	elif not owned:
		var l := TextureRect.new()
		l.texture = Kit.icon("lock")
		l.position = Vector2(b.custom_minimum_size.x - 16, b.custom_minimum_size.y - 16)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(l)


func _detail_env(it: Dictionary, using: bool, owned: bool, bonus: int) -> void:
	line(it["name"])
	line(it["desc"], Kit.MUTED)
	var like: String = it["like"]
	if like != "":
		line("%s动物喜欢：心情 +%d" % [like, bonus])
		line("本舱有 %d 只%s动物" % [_cont_count(like), like], Kit.MUTED)
	else:
		line("没有特别喜欢它的动物", Kit.MUTED)
	spacer(4)
	var r := row()
	if using:
		r.add_child(Kit.label("本舱正在使用", Kit.GREEN))
	elif owned:
		button("使用", _on_use, r, true)
	else:
		r.add_child(Kit.label("价格"))
		coin_row(int(it["price"]), r)
		button("购买并使用", _on_buy_env, r, true)


func _on_use() -> void:
	if sub == "bg":
		Game.use_bg(sel_bg)
	else:
		Game.use_floor(sel_floor)


func _on_buy_env() -> void:
	var ok: bool = Game.buy_bg(sel_bg) if sub == "bg" else Game.buy_floor(sel_floor)
	if not ok:
		toast("金币不够")
		return
	_on_use()
	toast("买好了，换上啦")


# ================= 装饰 =================
func _fill_decor() -> void:
	new_grid(4)
	if sel_decor == "":
		sel_decor = Items.DECOR_ORDER[0]
	for id in Items.DECOR_ORDER:
		var b := add_slot(52, 58, load("res://assets/kit/decor/%s.png" % id), id == sel_decor, _on_pick_decor.bind(id), Items.DECORS[id]["name"])
		b.vertical_icon_alignment = VERTICAL_ALIGNMENT_BOTTOM
		var n := int(Game.decor_stock.get(id, 0))
		if n > 0:
			var l := Kit.label("×%d" % n)
			l.position = Vector2(2, 0)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(l)
		if _placed(id) > 0:
			corner(b, Kit.GREEN_L)
	_detail_decor()


func _placed(id: String) -> int:
	return Game.cabin()["decor"].filter(func(d): return d["id"] == id).size()


func _on_pick_decor(id: String) -> void:
	sel_decor = id
	clear(detail)
	_detail_decor()


func _detail_decor() -> void:
	var id := sel_decor
	var it: Dictionary = Items.DECORS[id]
	line(it["name"])
	line(it["desc"], Kit.MUTED)
	line("库存 %d 个 · 本舱已摆 %d 个" % [int(Game.decor_stock.get(id, 0)), _placed(id)])
	var likes: Array = []
	var hates: Array = []
	for e in Game.cabin_animals():
		if Items.like(e["id"]) == id:
			likes.append(e["name"])
		if Items.hate(e["id"]) == id:
			hates.append(e["name"])
	line("本舱喜欢它：" + ("、".join(likes) if likes.size() > 0 else "无") + "（心情 +20）")
	line("本舱讨厌它：" + ("、".join(hates) if hates.size() > 0 else "无") + "（心情 -20）", Kit.RED if hates.size() > 0 else Kit.MUTED)
	spacer(4)
	var r := row()
	r.add_child(Kit.label("价格"))
	coin_row(int(it["price"]), r)
	button("购买", _on_buy_decor, r, true)
	var r2 := row()
	var p := button("摆进船舱", _on_place_decor, r2, false, "plus")
	p.disabled = int(Game.decor_stock.get(id, 0)) <= 0


func _on_buy_decor() -> void:
	if Game.buy_decor(sel_decor):
		toast("买了%s，点「摆进船舱」" % Items.DECORS[sel_decor]["name"])
	else:
		toast("金币不够")


func _on_place_decor() -> void:
	# 放在面板左边露出来的地板上，接着进入移动，鼠标点一下放下
	var at: Vector2 = hud.cabin.random_floor_point(30)
	at.x = randf_range(60.0, 320.0)
	var d := Game.place_decor(sel_decor, at)
	if d.is_empty():
		return
	for n in hud.cabin.layer.get_children():
		if n.is_in_group("decor") and n.get_meta("d") == d:
			hud.cabin.start_move_decor(n)
	toast("移动鼠标摆位置，在船舱里点一下放下")
