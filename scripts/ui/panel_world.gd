extends "res://scripts/ui/panel_base.gd"
## 世界海图（右侧「世界」页签）：被海水淹掉一圈的世界地图，五大洲各一种主题色。
## 每个洲一块名牌：小船标当前所在，没去过的下面挂价格，素材没画的洲加锁。
## 点名牌 → 左下信息条（洲名、沿途能看到什么）→「起航」/「付钱解锁并起航」。分两步，免得误点就扣钱。

const MAP_TEX := "res://assets/world/world_map.png"
const SHIP_TEX := "res://assets/world/ship_mini.png"
const MAP_SIZE := Vector2(440, 230)

var map: Control
var plates: Dictionary = {}      # 洲 key -> 名牌按钮（自测真点击用）
var info: PanelContainer
var info_title: Label
var info_see: Label
var go_btn: Button
var sel := ""
var _map_tex: Texture2D          # 贴图要自己拿住强引用
var _ship_tex: Texture2D


func _init() -> void:
	panel_size = Vector2(458, 257)


func _title() -> String:
	return "世界海图"


func _icon() -> String:
	return "map"


func _build_body(v: VBoxContainer) -> void:
	_map_tex = load(MAP_TEX)
	_ship_tex = load(SHIP_TEX)
	map = Control.new()
	map.custom_minimum_size = MAP_SIZE
	map.clip_contents = true
	v.add_child(map)
	var bg := TextureRect.new()
	bg.texture = _map_tex
	bg.mouse_filter = Control.MOUSE_FILTER_STOP     # 点空白处收起信息条
	bg.gui_input.connect(func(e):
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			_select(""))
	map.add_child(bg)
	info = PanelContainer.new()
	info.add_theme_stylebox_override("panel", Kit.tex_box("chip", 4, 3))
	info.mouse_filter = Control.MOUSE_FILTER_STOP
	var iv := VBoxContainer.new()
	iv.add_theme_constant_override("separation", 1)
	info.add_child(iv)
	info_title = Kit.label("")
	iv.add_child(info_title)
	info_see = Kit.label("", Kit.MUTED)
	iv.add_child(info_see)
	go_btn = Kit.btn("起航", "wheel", 0, 18)
	go_btn.pressed.connect(_on_go)
	iv.add_child(go_btn)
	info.visible = false
	Game.sea_changed.connect(_mark_dirty)


func _fill() -> void:
	plates.clear()
	for c in map.get_children():
		if c.has_meta("sea"):
			map.remove_child(c)
			c.queue_free()
	for s in Items.SEAS:
		_plate(s)
	if info.get_parent():
		map.remove_child(info)
	map.add_child(info)              # 信息条压在名牌上面
	_select(sel)


## 一块洲名牌：中心对准 pos；当前所在左边挂小船，没去过的下面挂价格，素材没画的加锁
func _plate(s: Dictionary) -> void:
	var k: String = s["key"]
	var opened: bool = s["open"]
	var here: bool = k == Game.voyage["sea"]
	var box := VBoxContainer.new()
	box.set_meta("sea", k)
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map.add_child(box)
	var b := Kit.btn(s["name"], "lock" if not opened else "", 0, 22)
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var sb := Kit.tex_box("plaque", 7, 3)
		if st.begins_with("hover"):
			sb.modulate_color = Color(1.12, 1.08, 1.0)
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", Kit.TXT)
	b.add_theme_color_override("font_hover_color", Kit.INK)
	b.add_theme_color_override("font_pressed_color", Kit.INK)
	b.pressed.connect(_select.bind(k))
	box.add_child(b)
	plates[k] = b
	if not Game.sea_open(k):
		var pr := PanelContainer.new()
		pr.add_theme_stylebox_override("panel", Kit.tex_box("pill_dark", 3, 0))
		pr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pr.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 1)
		pr.add_child(h)
		pic(Kit.icon("coin"), h)
		h.add_child(Kit.label(Items.fmt(int(s["price"])), Kit.CREAM if Game.coins >= int(s["price"]) else Kit.GOLD))
		box.add_child(pr)
	var ms := box.get_combined_minimum_size()
	box.size = ms
	var p: Vector2 = s["pos"]
	box.position = Vector2(clampf(round(p.x - ms.x / 2.0), 1, MAP_SIZE.x - ms.x - 1),
		clampf(round(p.y - 11), 1, MAP_SIZE.y - ms.y - 1))
	if here:
		var ship := TextureRect.new()
		ship.texture = _ship_tex
		ship.set_meta("sea", k)
		ship.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ship.position = box.position + Vector2(-_ship_tex.get_width() - 1, 6)
		if ship.position.x < 1:          # 贴左边放不下就放到右边
			ship.position.x = box.position.x + ms.x + 1
		map.add_child(ship)
		live.append(func():
			ship.position.y = box.position.y + 6 + (int(Time.get_ticks_msec() / 500) % 2))


func _select(k: String) -> void:
	sel = k
	info.visible = k != ""
	if k == "":
		return
	var s := Items.sea(k)
	var opened: bool = s["open"]
	info_title.text = s["name"]
	info_title.add_theme_color_override("font_color", Kit.TXT)
	info_see.text = "沿途：%s" % s["see"]
	go_btn.disabled = false
	go_btn.remove_theme_stylebox_override("normal")
	go_btn.remove_theme_stylebox_override("hover")
	go_btn.icon = Kit.icon("wheel")
	if not opened:
		go_btn.text = "敬请期待"
		go_btn.icon = Kit.icon("lock")
		go_btn.disabled = true
	elif k == Game.voyage["sea"]:
		go_btn.text = "正在这里航行"
		go_btn.disabled = true
	elif Game.sea_open(k):
		go_btn.text = "起航"
		Kit.hot(go_btn)
	else:
		go_btn.text = "%s 解锁并起航" % Items.fmt(int(s["price"]))
		go_btn.icon = Kit.icon("coin")
		Kit.hot(go_btn)
	info.reset_size()
	info.size = info.get_combined_minimum_size()
	info.position = Vector2(3, MAP_SIZE.y - info.size.y - 3)


func _on_go() -> void:
	if sel == "":
		return
	var k := sel
	var why := Game.sail_to(k)
	if why != "":
		toast(why)
		return
	sel = ""
	toast("起航！前往 %s" % Game.sea_name(k))
	hud.open_panel("")
	hud.show_view("voyage")
