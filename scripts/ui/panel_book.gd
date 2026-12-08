extends "res://scripts/ui/panel_base.gd"
## 图鉴（右侧「图鉴」页签）：57 种动物按 萌宠 → 亚洲 → 欧洲 → 非洲 → 美洲 → 澳洲 排号。
## 救到过（Game.registered）的显示原色和资料；没救到的只显示黑影和「？？？」，并告诉玩家去哪片海能打捞到。
## 左边：洲筛选 + 格子；右边：大图、编号名字、收集情况、获得方式。

const SHADOW := Color(0.24, 0.17, 0.26)    # 没救到的剪影色（纯色，只留轮廓）
const ART_BOX := Vector2(168, 84)

var cont := "全部"
var sel := ""
var order: Array = []          # 图鉴编号顺序（AnimalDB 条目）
var cells: Dictionary = {}     # id -> 格子按钮（自测真点击用）


func _init() -> void:
	panel_size = Vector2(458, 257)


func _title() -> String:
	return "动物图鉴"


func _icon() -> String:
	return "book"


func _build_body(v: VBoxContainer) -> void:
	super._build_body(v)
	order = AnimalDB.list.duplicate()
	var idx := {}
	for i in order.size():
		idx[order[i]["id"]] = i
	order.sort_custom(func(a, b):
		var ca := AnimalDB.CONTINENTS.find(a["continent"])
		var cb := AnimalDB.CONTINENTS.find(b["continent"])
		if ca != cb:
			return ca < cb
		return idx[a["id"]] < idx[b["id"]])


func _fill() -> void:
	clear(detail)
	cells.clear()
	filters(["全部"] + Array(AnimalDB.CONTINENTS), cont, _on_cont)
	new_grid(7)
	var list := order.filter(func(a): return cont == "全部" or a["continent"] == cont)
	if sel == "" or not list.any(func(a): return a["id"] == sel):
		sel = list[0]["id"] if list.size() > 0 else ""
	for a in list:
		var id: String = a["id"]
		var got := found(id)
		var icon := AnimalDB.thumb(id) if got else AnimalDB.shadow(id, true, SHADOW)
		cells[id] = add_slot(34, 34, icon, id == sel, _on_pick.bind(id), a["name"] if got else "？？？")
	_detail()


static func found(id: String) -> bool:
	return Game.registered.has(id)


func _on_cont(c: String) -> void:
	cont = c
	refresh()


func _on_pick(id: String) -> void:
	sel = id
	clear(detail)
	_detail()


## 已收集 N/总数（筛选某洲时再带上该洲的进度）
func _progress_text() -> String:
	var n := order.filter(func(a): return found(a["id"])).size()
	var t := "已收集 %d/%d" % [n, order.size()]
	if cont != "全部":
		var cl := order.filter(func(a): return a["continent"] == cont)
		t += " · %s %d/%d" % [cont, cl.filter(func(a): return found(a["id"])).size(), cl.size()]
	return t


func _detail() -> void:
	line(_progress_text(), Kit.MUTED)
	if sel == "":
		return
	var id := sel
	var a: Dictionary = AnimalDB.by_id[id]
	var got := found(id)
	var art := TextureRect.new()
	art.texture = AnimalDB.tex(id) if got else AnimalDB.shadow(id, false, SHADOW)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	art.custom_minimum_size = ART_BOX
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	detail.add_child(art)
	var top := row()
	top.add_child(Kit.label("No.%02d" % (order.find(a) + 1), Kit.MUTED))
	top.add_child(Kit.label(a["name"] if got else "？？？"))
	line("原产 %s · %d档体型" % [a["continent"], int(a["tier"])], Kit.MUTED)
	if got:
		var mine: Array = Game.animals.filter(func(e): return e["id"] == id)
		if mine.size() > 0:
			var best := 0
			for e in mine:
				best = maxi(best, int(e["stars"]))
			var r := row()
			r.add_child(Kit.label("拥有 %d 只 · 最高" % mine.size()))
			r.add_child(Kit.label(Items.stars_text(best), Kit.GOLD))
		else:
			line("救到过，现在船上没有")
		line("喜欢 %s · 讨厌 %s" % [Items.DECORS[Items.like(id)]["name"], Items.DECORS[Items.hate(id)]["name"]])
	var how := Kit.label(_how_text(a), Kit.MUTED)
	how.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY    # 中文按字折行，窄栏里放得下两行
	how.custom_minimum_size.x = ART_BOX.x
	detail.add_child(how)
	if Game.can_adopt(id):
		spacer()
		button("去领养", _go_adopt.bind(id), null, true, "hearthand")


## 获得方式：萌宠在仓库直接领养；其他按原产洲打捞，救到一次后也能在仓库领养
func _how_text(a: Dictionary) -> String:
	if a["continent"] == "萌宠":
		return "在仓库「领养」里直接领养"
	var s := Items.sea(_sea_key(a["continent"]))
	if not s["open"]:
		return "%s航线开通后，打捞漂浮物有机会救到" % a["continent"]
	return "在%s打捞漂浮物有机会救到" % a["continent"]


static func _sea_key(cont_name: String) -> String:
	for s in Items.SEAS:
		if s["name"] == cont_name:
			return s["key"]
	return ""


func _go_adopt(id: String) -> void:
	hud.open_panel("store", "shop")
	var st = hud.panels["store"]
	st.cont = "全部"
	st.sel_species = id
	st.refresh()
