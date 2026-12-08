extends PanelContainer
## 弹出面板的公共骨架：标题 + 子页签 + 关闭；默认身体 = 左边筛选行和格子网格、右边详情。
## 数据变了（Game 信号）才整页重建，并保住滚动位置和选中项；每秒的 tick() 只刷动态数值，不重建，免得点击落空。

const Kit := preload("res://scripts/ui/kit.gd")
const Items := preload("res://scripts/items.gd")

var hud
var panel_size := Vector2(528, 196)   # 子类可改；面板贴右侧页签左边放
var title_plaque: PanelContainer
var subs: Dictionary = {}
var sub := ""
var body: HBoxContainer
var filter_row: HBoxContainer
var scroll: ScrollContainer
var grid: GridContainer
var detail: VBoxContainer
var live: Array = []            # 每秒执行的刷新回调
var _slot_group: ButtonGroup
var _dirty := false


# ---- 子类覆盖 ----
func _title() -> String:
	return ""


func _icon() -> String:         # 标题牌上的图标
	return ""


func _subs() -> Array:          # [[键, 文字, 图标], ...]
	return []


func _fill() -> void:           # 重建网格和详情
	pass


func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 2)
	v.add_child(head)
	var sg := ButtonGroup.new()
	for s in _subs():
		var b := Kit.btn(s[1], s[2], 0, 18)
		b.toggle_mode = true
		b.button_group = sg
		b.pressed.connect(func():
			show_sub(s[0])
			refresh())
		subs[s[0]] = b
		head.add_child(b)
	if _subs().is_empty():
		head.custom_minimum_size.y = 8     # 给标题牌让出位置
	_build_body(v)
	_build_title()
	if _subs().size() > 0:
		show_sub(_subs()[0][0])
	for sig in [Game.coins_changed, Game.animals_changed, Game.inventory_changed, Game.cabins_changed, Game.cabin_changed]:
		sig.connect(_mark_dirty)
	visibility_changed.connect(func():
		if visible and _dirty:
			refresh())


## 标题牌压在上框中间、圆形关闭钮压在右上角（照设计稿）。
## 面板本身是容器、会把子节点铺满，所以挂在一个不占位的层上自己摆位置。
func _build_title() -> void:
	var over := Control.new()
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.top_level = true
	add_child(over)
	title_plaque = Kit.plaque(_title(), _icon())
	over.add_child(title_plaque)
	var x := Kit.close_btn()
	x.pressed.connect(func(): hud.open_panel(""))
	over.add_child(x)
	var place := func():
		over.global_position = global_position
		var ps := title_plaque.get_combined_minimum_size()
		title_plaque.size = ps
		title_plaque.position = Vector2(round((size.x - ps.x) / 2.0), -4)
		x.position = Vector2(size.x - 13, -4)
	place.call()
	item_rect_changed.connect(place)


func _build_body(v: VBoxContainer) -> void:
	body = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 3)
	v.add_child(body)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 262
	left.add_theme_constant_override("separation", 2)
	body.add_child(left)
	filter_row = HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 1)
	left.add_child(filter_row)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	scroll.add_child(grid)
	var dp := Kit.chip_panel()
	dp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dp.clip_contents = true
	body.add_child(dp)
	detail = VBoxContainer.new()
	detail.add_theme_constant_override("separation", 1)
	dp.add_child(detail)


func show_sub(k: String) -> void:
	sub = k
	if subs.has(k):
		subs[k].set_pressed_no_signal(true)


func _mark_dirty() -> void:
	_dirty = true
	if visible:
		_refresh_later.call_deferred()


func _refresh_later() -> void:
	if _dirty and visible:
		refresh()


func refresh() -> void:
	_dirty = false
	live.clear()
	var sv := scroll.scroll_vertical if scroll else 0
	_fill()
	if scroll:
		await get_tree().process_frame
		scroll.scroll_vertical = sv


func tick() -> void:
	for cb in live:
		cb.call()


# ---- 帮手 ----
static func clear(n: Node) -> void:
	for c in n.get_children():
		n.remove_child(c)
		c.queue_free()


func new_grid(cols: int) -> void:
	clear(grid)
	grid.columns = cols
	_slot_group = ButtonGroup.new()
	_slot_group.allow_unpress = false


## 网格里的一格：图标在上，可选角标小方块（颜色）、数量字
func add_slot(w: int, h: int, tex: Texture2D, selected: bool, cb: Callable, tip := "") -> Button:
	var b := Kit.slot(w, h)
	b.button_group = _slot_group
	b.icon = tex
	b.tooltip_text = tip
	b.button_pressed = selected
	b.pressed.connect(cb)
	grid.add_child(b)
	return b


static func corner(b: Control, col: Color) -> void:
	var r := ColorRect.new()
	r.color = col
	r.size = Vector2(4, 4)
	r.position = Vector2(b.custom_minimum_size.x - 6, 2)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(r)


func filters(items: Array, cur: String, cb: Callable) -> void:
	clear(filter_row)
	var g := ButtonGroup.new()
	for it in items:
		var b := Kit.btn(it, "", 0, 20)
		b.toggle_mode = true
		b.button_group = g
		b.button_pressed = it == cur
		for st in [["normal", "btn"], ["hover", "btn_hover"], ["pressed", "btn_sel"], ["hover_pressed", "btn_sel"]]:
			b.add_theme_stylebox_override(st[0], Kit.tex_box(st[1], 3, 3))
		b.pressed.connect(cb.bind(it))
		filter_row.add_child(b)


func line(text: String, col := Kit.TXT, parent: Node = null) -> Label:
	var l := Kit.label(text, col)
	l.clip_text = true
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	(parent if parent else detail).add_child(l)
	return l


func row(parent: Node = null) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	(parent if parent else detail).add_child(h)
	return h


func pic(tex: Texture2D, parent: Node, min_size := Vector2.ZERO) -> TextureRect:
	var t := TextureRect.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.custom_minimum_size = min_size
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(t)
	return t


func button(text: String, cb: Callable, parent: Node = null, is_hot := false, icon_name := "") -> Button:
	var b := Kit.btn(text, icon_name, 0, 18)
	if is_hot:
		Kit.hot(b)
	b.pressed.connect(cb)
	(parent if parent else detail).add_child(b)
	return b


func spacer(h := 2) -> void:
	var c := Control.new()
	c.custom_minimum_size.y = h
	detail.add_child(c)


func coin_row(price: int, parent: Node = null) -> HBoxContainer:
	var h := row(parent)
	pic(Kit.icon("coin"), h)
	h.add_child(Kit.label(Items.fmt(price), Kit.TXT if Game.coins >= price else Kit.RED))
	return h


func toast(msg: String) -> void:
	hud.show_toast(msg)
