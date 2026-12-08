extends "res://scripts/ui/panel_base.gd"
## 仓库面板，三个子页：
## 动物 = 已领养的动物（放入当前舱 / 收回仓库 / 改名）；领养 = 动物商店；食物 = 食物商店（买、解锁、设为投喂）。

const CONTS := ["全部", "萌宠", "亚洲", "欧洲", "非洲", "美洲", "澳洲"]

var cont := "全部"
var sel_uid := -1
var sel_species := ""
var sel_food := ""


func _title() -> String:
	return "仓库"


func _icon() -> String:
	return "crate"


func _subs() -> Array:
	return [["mine", "动物", "paw"], ["shop", "领养", "hearthand"], ["food", "食物", "carrot"]]


func _fill() -> void:
	clear(detail)
	match sub:
		"mine":
			_fill_mine()
		"shop":
			_fill_shop()
		"food":
			_fill_food()


func _on_cont(c: String) -> void:
	cont = c
	refresh()


# ================= 动物（已领养） =================
func _owned() -> Array:
	var list: Array = Game.animals.filter(func(e): return cont == "全部" or AnimalDB.by_id[e["id"]]["continent"] == cont)
	# 在当前舱的排前面，其次别的舱，最后仓库
	list.sort_custom(func(a, b):
		var ka := _place_key(a)
		var kb := _place_key(b)
		if ka != kb:
			return ka < kb
		return int(a["uid"]) < int(b["uid"]))
	return list


func _place_key(e: Dictionary) -> int:
	var c := int(e["cabin"])
	if c == Game.cur_cabin:
		return 0
	return 1 if c >= 0 else 2


func _fill_mine() -> void:
	filters(CONTS, cont, _on_cont)
	new_grid(7)
	var list := _owned()
	if not list.any(func(e): return int(e["uid"]) == sel_uid):
		sel_uid = int(list[0]["uid"]) if list.size() > 0 else -1
	for e in list:
		var uid := int(e["uid"])
		var b := add_slot(34, 34, AnimalDB.thumb(e["id"]), uid == sel_uid, _on_pick_mine.bind(uid), e["name"])
		var st = Kit.Stars.new(int(e["stars"]), 4)
		st.position = Vector2(3, 27)
		b.add_child(st)
		var c := int(e["cabin"])
		if c == Game.cur_cabin:
			corner(b, Kit.GREEN_L)
		elif c >= 0:
			corner(b, Kit.GOLD)
		if e["sick"]:
			var s := ColorRect.new()
			s.color = Kit.RED
			s.size = Vector2(4, 4)
			s.position = Vector2(2, 2)
			s.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(s)
	if list.is_empty():
		line("还没有动物。" if cont == "全部" else "%s 还没有动物。" % cont, Kit.MUTED)
		button("去领养", _go_shop, null, true, "hearthand")
		return
	_detail_mine(Game.find(sel_uid))


func _go_shop() -> void:
	show_sub("shop")
	refresh()


func _on_pick_mine(uid: int) -> void:
	sel_uid = uid
	clear(detail)
	live.clear()
	_detail_mine(Game.find(uid))


func _detail_mine(e: Dictionary) -> void:
	if e.is_empty():
		return
	var a: Dictionary = AnimalDB.by_id[e["id"]]
	var top := row()
	pic(AnimalDB.thumb(e["id"]), top, Vector2(28, 28))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 1)
	tv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(tv)
	var nr := row(tv)
	var nl := Kit.label(e["name"])
	nr.add_child(nl)
	if e["name"] != a["name"]:
		nr.add_child(Kit.label("（%s）" % a["name"], Kit.MUTED))
	tv.add_child(Kit.Stars.new(int(e["stars"])))
	var rn := Kit.btn("改名", "", 0, 16)
	rn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	rn.pressed.connect(func(): hud.ask_name("给%s起个名字（最多 6 字）" % e["name"], e["name"], func(t): Game.rename_animal(e, t)))
	top.add_child(rn)
	line("原产 %s · %s · 占 %d 格容量" % [a["continent"], Items.DIET_NAME[Items.diet(e["id"])], int(a["cost"])])
	line("喜欢 %s · 讨厌 %s" % [Items.DECORS[Items.like(e["id"])]["name"], Items.DECORS[Items.hate(e["id"])]["name"]])
	var br := row()
	br.add_child(Kit.label("心情"))
	var mb = Kit.Bar.new(58, Kit.RED)
	mb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br.add_child(mb)
	br.add_child(Kit.label("饱食"))
	var fb = Kit.Bar.new(58, Kit.ORANGE)
	fb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	br.add_child(fb)
	var hl := line("")
	var sl := line("")
	var upd := func():
		mb.set_frac(float(e["mood"]) / 100.0)
		fb.set_frac(float(e["full"]) / 100.0)
		hl.text = "健康：生病了，要喂药" if e["sick"] else "健康：很好"
		hl.add_theme_color_override("font_color", Kit.RED if e["sick"] else Kit.TXT)
		var fc := Game.floor_coins_of(e)
		if int(e["cabin"]) < 0:
			sl.text = "在仓库里不产金币，放进船舱才产"
		elif fc >= Game.store_cap(e):
			sl.text = "地上金币 %d/%d 满了，捡了才继续产" % [fc, Game.store_cap(e)]
		else:
			sl.text = "每分钟 +%.1f · 地上没捡 %d/%d" % [Game.rate_per_min(e), fc, Game.store_cap(e)]
	upd.call()
	live.append(upd)
	var c := int(e["cabin"])
	line("位置：" + ("仓库" if c < 0 else "%d号舱 · %s" % [c + 1, Game.cabins[c]["name"]]))
	var act := row()
	if c != Game.cur_cabin:
		var pb := button("放入当前船舱", _on_place.bind(e), act, true, "house")
		pb.tooltip_text = "放进 %d号舱" % [Game.cur_cabin + 1]
	if c >= 0:
		button("收回仓库", _on_recall.bind(e), act, false, "crate")
	if e["sick"]:
		button("喂药", _on_cure.bind(e), act)


func _on_place(e: Dictionary) -> void:
	var need := int(AnimalDB.by_id[e["id"]]["cost"])
	if Game.place(e):
		toast("%s 走进了 %d号舱" % [e["name"], Game.cur_cabin + 1])
	elif Game.cabin_animals().size() >= Items.CABIN_MAX_ANIMALS:
		toast("当前舱住满了：一间舱最多 %d 只" % Items.CABIN_MAX_ANIMALS)
	else:
		toast("当前舱容量不够：还剩 %d 格，%s 要占 %d 格" % [Game.cabin_cap(Game.cur_cabin) - Game.used_capacity(), e["name"], need])


func _on_recall(e: Dictionary) -> void:
	Game.recall(e)
	toast("%s 回仓库了" % e["name"])


func _on_cure(e: Dictionary) -> void:
	if Game.cure(e):
		toast("%s 吃了药，好起来了" % e["name"])
	else:
		toast("没有药了，去「食物」里买")


# ================= 领养（动物商店） =================
func _fill_shop() -> void:
	filters(CONTS, cont, _on_cont)
	new_grid(7)
	var list: Array = AnimalDB.list.filter(func(a): return cont == "全部" or a["continent"] == cont)
	list = _unlocked_first(list, func(a): return Game.can_adopt(a["id"]))
	if sel_species == "" or not list.any(func(a): return a["id"] == sel_species):
		sel_species = list[0]["id"] if list.size() > 0 else ""
	for a in list:
		var id: String = a["id"]
		var ok := Game.can_adopt(id)
		var b := add_slot(34, 34, AnimalDB.thumb(id), id == sel_species, _on_pick_species.bind(id), a["name"])
		if not ok:
			b.modulate = Color(0.45, 0.42, 0.4)
		var n := Game.animals.filter(func(e): return e["id"] == id).size()
		if n > 0:
			var l := Kit.label(str(n))
			l.position = Vector2(26, 20)
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(l)
	_detail_shop()


## 能买的排前面，同一组里保持原顺序（sort_custom 不稳定，所以按原下标比）
static func _unlocked_first(list: Array, ok: Callable) -> Array:
	var idx := {}
	for i in list.size():
		idx[list[i]] = i
	var out := list.duplicate()
	out.sort_custom(func(a, b):
		var ka: bool = ok.call(a)
		var kb: bool = ok.call(b)
		if ka != kb:
			return ka
		return idx[a] < idx[b])
	return out


func _on_pick_species(id: String) -> void:
	sel_species = id
	clear(detail)
	_detail_shop()


func _detail_shop() -> void:
	if sel_species == "":
		return
	var id := sel_species
	var a: Dictionary = AnimalDB.by_id[id]
	var top := row()
	pic(AnimalDB.thumb(id), top, Vector2(28, 28))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	top.add_child(tv)
	tv.add_child(Kit.label(a["name"]))
	tv.add_child(Kit.label("原产 %s · %d档体型" % [a["continent"], int(a["tier"])], Kit.MUTED))
	line("占 %d 格容量 · %s · 1星每分 +%s" % [int(a["cost"]), Items.DIET_NAME[Items.diet(id)], str(Items.BASE_PER_MIN[int(a["tier"])])])
	line("喜欢 %s · 讨厌 %s" % [Items.DECORS[Items.like(id)]["name"], Items.DECORS[Items.hate(id)]["name"]])
	line("星级随机，最高 7 星，星越高产金越多", Kit.MUTED)
	var n := Game.animals.filter(func(e): return e["id"] == id).size()
	line("已领养 %d 只（每多一只价格 ×1.5）" % n if n > 0 else "还没领养过")
	spacer()
	if Game.can_adopt(id):
		var r := row()
		r.add_child(Kit.label("领养价"))
		coin_row(Game.adopt_price(id), r)
		button("领养", _on_adopt.bind(id), r, true, "hearthand")
	else:
		line("航行救到后可领养", Kit.MUTED)
	spacer()
	var t := Kit.btn("测试：全部可领养", "", 0, 16)
	t.toggle_mode = true
	t.button_pressed = Game.test_all_species
	t.toggled.connect(func(on):
		Game.test_all_species = on
		refresh())
	detail.add_child(t)


func _on_adopt(id: String) -> void:
	var price := Game.adopt_price(id)
	var e := Game.adopt(id)
	if e.is_empty():
		toast("金币不够，领养要 %s" % Items.fmt(price))
		return
	toast("领养了 %s · %d星！在「动物」页里放进船舱" % [e["name"], int(e["stars"])])


# ================= 食物（食物商店） =================
func _fill_food() -> void:
	clear(filter_row)
	filter_row.add_child(Kit.label("投喂：点右上角的碗，再点地板放下", Kit.MUTED))
	new_grid(5)
	if sel_food == "":
		sel_food = Game.cur_food
	var order := _unlocked_first(Items.FOOD_ORDER, func(fid): return Game.food_unlocked.has(fid))
	for fid in order:
		var f: Dictionary = Items.FOODS[fid]
		var unlocked: bool = Game.food_unlocked.has(fid)
		var b := add_slot(50, 38, load("res://assets/kit/food/%s.png" % fid), fid == sel_food, _on_pick_food.bind(fid), f["name"])
		# 左上：库存（未解锁画锁）；下面一行：金币 + 单价（未解锁是解锁价）
		if unlocked:
			var n := Kit.label("×%d" % int(Game.food.get(fid, 0)))
			n.position = Vector2(2, 0)
			n.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(n)
		else:
			var lk := TextureRect.new()
			lk.texture = Kit.icon("lock")
			lk.position = Vector2(1, 1)
			lk.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(lk)
			b.self_modulate = Color(0.75, 0.7, 0.65)
		var pr := HBoxContainer.new()
		pr.add_theme_constant_override("separation", 1)
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var ci := TextureRect.new()
		ci.texture = Kit.icon("coin")
		ci.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr.add_child(ci)
		var price := int(f["price"]) if unlocked else int(f["unlock"])
		var pl := Kit.label(Items.fmt(price), Kit.TXT if Game.coins >= price else Kit.RED)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr.add_child(pl)
		b.add_child(pr)
		pr.reset_size()
		pr.position = Vector2(round((50 - pr.get_combined_minimum_size().x) / 2), 22)
		if fid == Game.cur_food:
			corner(b, Kit.GREEN_L)
	_detail_food()


func _on_pick_food(fid: String) -> void:
	sel_food = fid
	clear(detail)
	_detail_food()


func _detail_food() -> void:
	var fid := sel_food
	var f: Dictionary = Items.FOODS[fid]
	var unlocked: bool = Game.food_unlocked.has(fid)
	var top := row()
	pic(load("res://assets/kit/food/%s.png" % fid), top, Vector2(20, 20))
	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 0)
	top.add_child(tv)
	tv.add_child(Kit.label(f["name"] + ("（当前投喂）" if fid == Game.cur_food else "")))
	tv.add_child(Kit.label("适合：" + Items.KIND_DESC[f["kind"]], Kit.MUTED))
	if fid == "medicine":
		line("治好生病的动物。点生病动物的气泡里「喂药」")
	else:
		line("饱食 +%d" % int(f["fill"]) + (" · 心情 +%d" % int(f["mood"]) if int(f["mood"]) > 0 else ""))
		line("一盆够吃 %d 点饱食，吃完盆就消失" % int(f["fill"]), Kit.MUTED)
	if unlocked:
		line("库存 %d 份" % int(Game.food.get(fid, 0)))
		var r := row()
		r.add_child(Kit.label("单价"))
		coin_row(int(f["price"]), r)
		button("买1", _on_buy.bind(fid, 1), r, true)
		button("买5", _on_buy.bind(fid, 5), r, true)
		if fid != "medicine":
			var r2 := row()
			var s := button("设为投喂", _on_set_food.bind(fid), r2, false, "bowl")
			s.disabled = fid == Game.cur_food
	else:
		line("还没解锁", Kit.MUTED)
		var r := row()
		r.add_child(Kit.label("解锁"))
		coin_row(int(f["unlock"]), r)
		button("解锁", _on_unlock.bind(fid), r, true, "lock")


func _on_buy(fid: String, n: int) -> void:
	if Game.buy_food(fid, n):
		toast("买了 %d 份%s" % [n, Items.FOODS[fid]["name"]])
	else:
		toast("金币不够")


func _on_unlock(fid: String) -> void:
	if Game.unlock_food(fid):
		toast("解锁了%s" % Items.FOODS[fid]["name"])
	else:
		toast("金币不够，解锁要 %s" % Items.fmt(int(Items.FOODS[fid]["unlock"])))


func _on_set_food(fid: String) -> void:
	Game.set_cur_food(fid)
	toast("投喂改成%s，点右上角的碗再点地板" % Items.FOODS[fid]["name"])
