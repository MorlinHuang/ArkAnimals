extends CanvasLayer
## 界面（按 UI 示意 + 统一像素版效果图），两个画面共用右侧主页签、弹出面板、提示条：
## 动物（船舱）：左上舱名牌（舱室心情）、右上快捷工具（喂食/抚摸/锁定）、右下功能栏、点动物的信息气泡、装饰工具条。
## 航行：左上海域名牌 + 航程条、右下 金币/升级/仓库/设置、打捞成功框。
## 左下绿色一键切换钮：船舱里写「主界面」去航行，航行里写「回船舱」。

const Kit := preload("res://scripts/ui/kit.gd")
const Items := preload("res://scripts/items.gd")
const PanelCabins := preload("res://scripts/ui/panel_cabins.gd")
const PanelStore := preload("res://scripts/ui/panel_store.gd")
const PanelEco := preload("res://scripts/ui/panel_eco.gd")
const PanelUpgrade := preload("res://scripts/ui/panel_upgrade.gd")
const PanelWorld := preload("res://scripts/ui/panel_world.gd")
const PanelBook := preload("res://scripts/ui/panel_book.gd")
const PanelSettings := preload("res://scripts/ui/panel_settings.gd")

const PANEL_POS := Vector2(372, 4)
const PANEL_SIZE := Vector2(528, 196)

var cabin
var voyage
var desk                     # 桌宠窗口（main 建好后赋值，设置页用）
var view := "cabin"          # cabin 船舱 / voyage 航行
var root: Control
var plate: PanelContainer
var plate_name: Label
var plate_hearts: Array = []
var tools: HBoxContainer
var tabs_box: VBoxContainer
var b_feed: Button
var b_pet: Button
var b_lock: Button
var hint: PanelContainer
var hint_icon: TextureRect
var hint_label: Label
var cap_btn: Button
var cap_plus: Button
var coin_btn: Button
var bottom: HBoxContainer
var panels: Dictionary = {}
var cur_panel := ""
var bubble: PanelContainer
var bub_name: Label
var bub_stars
var bub_mood
var bub_full
var bub_store: Label
var bub_sick: HBoxContainer
var bub_cure: Button
var bubble_animal = null
var _bub_t := 0.0
var decor_bar: PanelContainer
var decor_sel = null
var dialog: PanelContainer
var dialog_title: Label
var dialog_edit: LineEdit
var _dialog_cb: Callable
var toast: PanelContainer
var toast_label: Label
var _toast_t := 0.0
var heart_full: Texture2D
var heart_empty: Texture2D
var tab_btns: Dictionary = {}
var switch_btn: Button
var vplate: PanelContainer
var vplate_name: Label
var vplate_bar
var vplate_pct: Label
var vbottom: HBoxContainer
var vcoin_btn: Button
var catch_box: PanelContainer
var catch_row: HBoxContainer


func _ready() -> void:
	heart_full = Kit.heart_tex(true)
	heart_empty = Kit.heart_tex(false)
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = Kit.make_theme()
	add_child(root)
	_build_plate()
	_build_tools()
	_build_tabs()
	_build_bottom()
	_build_voyage_ui()
	_build_bubble()
	_build_decor_bar()
	_build_dialog()
	_build_toast()
	Game.coins_changed.connect(_refresh_counts)
	Game.cabin_changed.connect(_refresh_counts)
	Game.cabins_changed.connect(_refresh_counts)
	Game.animals_changed.connect(_refresh_counts)
	Game.inventory_changed.connect(_refresh_hint)
	Game.voyage_arrived.connect(_on_arrived)
	_refresh_counts()


## 右侧的东西按 960 宽的稿子定位，窗口更宽时整体跟着右边走
func _rx(x: float) -> float:
	return x + Game.screen_w - 960


func _on_view_resized() -> void:
	tools.position.x = _rx(900 - 3 * 24 - 4)
	tabs_box.position.x = _rx(904)
	for p in panels.values():
		p.position.x = _rx(PANEL_POS.x + PANEL_SIZE.x - p.panel_size.x)
	switch_btn.position.y = Game.view_h - 24
	if dialog.visible:
		dialog.position.x = round(_rx(PANEL_POS.x + PANEL_SIZE.x / 2) - dialog.size.x / 2)
	_refresh_counts()


func bind(_cabin, _voyage) -> void:
	Game.view_resized.connect(_on_view_resized)
	cabin = _cabin
	voyage = _voyage
	Game.sea_changed.connect(_refresh_voyage)      # 换洲当下就换名牌，不等定时刷新
	cabin.animal_clicked.connect(_on_animal_clicked)
	cabin.decor_clicked.connect(_on_decor_clicked)
	cabin.message.connect(show_toast)
	voyage.float_salvaged.connect(_on_salvaged)
	voyage.message.connect(show_toast)
	show_view("cabin")


# ---------------- 舱名牌 ----------------
func _build_plate() -> void:
	var p := PanelContainer.new()
	p.position = Vector2(4, 4)
	root.add_child(p)
	plate = p
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	p.add_child(v)
	plate_name = Kit.label()
	v.add_child(plate_name)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	v.add_child(h)
	h.add_child(Kit.label("心情"))
	for i in 5:
		var t := TextureRect.new()
		t.texture = heart_full
		t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		t.custom_minimum_size = Vector2(8, 12)
		h.add_child(t)
		plate_hearts.append(t)


# ---------------- 右上快捷工具 ----------------
func _build_tools() -> void:
	tools = HBoxContainer.new()
	tools.add_theme_constant_override("separation", 2)
	root.add_child(tools)
	b_feed = Kit.btn("", "bowl", 24, 22)
	b_feed.toggle_mode = true
	b_feed.tooltip_text = "喂食：点地板放下当前食物"
	b_feed.toggled.connect(_on_mode.bind("feed"))
	tools.add_child(b_feed)
	b_pet = Kit.btn("", "hearthand", 24, 22)
	b_pet.toggle_mode = true
	b_pet.tooltip_text = "抚摸：按住鼠标在动物身上来回划"
	b_pet.toggled.connect(_on_mode.bind("pet"))
	tools.add_child(b_pet)
	b_lock = Kit.btn("", "lock", 24, 22)
	b_lock.toggle_mode = true
	b_lock.tooltip_text = "锁定：船舱不响应点击，防误触"
	b_lock.toggled.connect(_on_lock)
	tools.add_child(b_lock)
	tools.position = Vector2(_rx(900 - 3 * 24 - 4), 4)
	# 模式提示
	hint = Kit.chip_panel()
	hint.visible = false
	root.add_child(hint)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	hint.add_child(h)
	hint_icon = TextureRect.new()
	hint_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	hint_icon.custom_minimum_size = Vector2(16, 14)
	h.add_child(hint_icon)
	hint_label = Kit.label()
	h.add_child(hint_label)


func _on_mode(on: bool, m: String) -> void:
	if on:
		(b_pet if m == "feed" else b_feed).set_pressed_no_signal(false)
		cabin.set_mode(m)
	elif cabin.mode == m:
		cabin.set_mode("normal")
	_refresh_hint()


func _on_lock(on: bool) -> void:
	cabin.locked = on
	if on:
		_on_animal_clicked(null)
	show_toast("船舱已锁定" if on else "已解锁")


func _refresh_hint() -> void:
	if cabin == null:
		return
	var m: String = cabin.mode
	hint.visible = m != "normal" and cur_panel == "" and view == "cabin"
	if m == "feed":
		var f: Dictionary = Items.FOODS[Game.cur_food]
		hint_icon.texture = load("res://assets/kit/food/%s.png" % Game.cur_food)
		hint_label.text = "点地板放 %s（剩 %d）" % [f["name"], int(Game.food.get(Game.cur_food, 0))]
	elif m == "pet":
		hint_icon.texture = Kit.icon("hearthand")
		hint_label.text = "按住鼠标在动物身上来回划"
	hint.reset_size()
	hint.position = Vector2(_rx(900 - 4 - hint.size.x), 28)


# ---------------- 右侧主页签 ----------------
func _build_tabs() -> void:
	var v := VBoxContainer.new()
	tabs_box = v
	v.add_theme_constant_override("separation", 2)
	v.position = Vector2(_rx(904), 4)
	root.add_child(v)
	for pair in [["wheel", "航行"], ["paw", "动物"], ["map", "世界"], ["book", "图鉴"]]:
		var b := Kit.btn(pair[1], pair[0], 52, 22)
		b.toggle_mode = true
		b.button_pressed = pair[1] == "动物"
		b.pressed.connect(_on_tab.bind(pair[1]))
		v.add_child(b)
		tab_btns[pair[1]] = b


func _on_tab(name: String) -> void:
	match name:
		"航行":
			show_view("voyage")
		"动物":
			show_view("cabin")
		"世界":
			open_panel("" if cur_panel == "world" else "world")
		"图鉴":
			open_panel("" if cur_panel == "book" else "book")


func _sync_tabs() -> void:
	tab_btns["航行"].set_pressed_no_signal(view == "voyage")
	tab_btns["动物"].set_pressed_no_signal(view == "cabin")
	tab_btns["世界"].set_pressed_no_signal(cur_panel == "world")
	tab_btns["图鉴"].set_pressed_no_signal(cur_panel == "book")


## 切换画面：船舱 ↔ 航行
func show_view(v: String) -> void:
	view = v
	open_panel("")
	if v == "voyage":
		b_feed.button_pressed = false
		b_pet.button_pressed = false
		_on_animal_clicked(null)
	else:
		catch_box.visible = false
	cabin.visible = v == "cabin"
	voyage.peek = v == "cabin"       # 航行画面一直画着：船舱视图时垫在后面，从窗里透出去
	plate.visible = v == "cabin"
	bottom.visible = v == "cabin"
	vplate.visible = v == "voyage"
	vbottom.visible = v == "voyage"
	tools.visible = v == "cabin"
	switch_btn.text = "回船舱" if v == "voyage" else "主界面"
	switch_btn.icon = Kit.icon("door" if v == "voyage" else "wheel")
	switch_btn.tooltip_text = "回到动物船舱" if v == "voyage" else "去航行主界面"
	_sync_tabs()
	_refresh_counts()


# ---------------- 右下功能栏 ----------------
func _build_bottom() -> void:
	bottom = HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 2)
	root.add_child(bottom)
	cap_btn = Kit.btn("", "house", 0, 22)
	cap_btn.tooltip_text = "当前船舱的容量"
	cap_btn.pressed.connect(func(): open_panel("cabins"))
	bottom.add_child(cap_btn)
	cap_plus = Kit.btn("", "plus", 22, 22)
	cap_plus.pressed.connect(_on_expand)
	bottom.add_child(cap_plus)
	coin_btn = Kit.dark(Kit.btn("", "coin", 0, 22))
	coin_btn.tooltip_text = "金币"
	bottom.add_child(coin_btn)
	for t in [["door", "船舱", "cabins"], ["crate", "仓库", "store"], ["sprout", "生态", "eco"], ["gear", "设置", "settings"]]:
		var b := Kit.btn(t[1], t[0], 0, 22)
		b.pressed.connect(_on_bottom.bind(t[2]))
		bottom.add_child(b)


# ---------------- 航行画面的界面 ----------------
func _build_voyage_ui() -> void:
	# 左下一键切换（绿底）
	switch_btn = Kit.btn("主界面", "wheel", 0, 22)
	for st in ["normal", "hover"]:
		switch_btn.add_theme_stylebox_override(st, Kit.tex_box("btn_sel", 5, 3))
	switch_btn.add_theme_color_override("font_color", Kit.CREAM)
	switch_btn.add_theme_color_override("font_hover_color", Kit.CREAM)
	switch_btn.position = Vector2(4, Game.view_h - 24)
	switch_btn.pressed.connect(func(): show_view("cabin" if view == "voyage" else "voyage"))
	root.add_child(switch_btn)
	# 左上海域名牌 + 航程
	vplate = PanelContainer.new()
	vplate.position = Vector2(4, 4)
	root.add_child(vplate)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	vplate.add_child(v)
	vplate_name = Kit.label()
	v.add_child(vplate_name)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 3)
	v.add_child(h)
	h.add_child(Kit.label("航程"))
	vplate_bar = Kit.Bar.new(60, Kit.GREEN_L)
	vplate_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(vplate_bar)
	vplate_pct = Kit.label()
	h.add_child(vplate_pct)
	vplate.tooltip_text = "每段航区约 30 分钟；到达新航区免费送一间船舱（2～5 号）"
	# 右下：金币 / 升级 / 仓库 / 设置
	vbottom = HBoxContainer.new()
	vbottom.add_theme_constant_override("separation", 2)
	root.add_child(vbottom)
	vcoin_btn = Kit.dark(Kit.btn("", "coin", 0, 22))
	vcoin_btn.tooltip_text = "金币"
	vbottom.add_child(vcoin_btn)
	for t in [["tools", "升级", "upgrade"], ["crate", "仓库", "store"], ["gear", "设置", "settings"]]:
		var b := Kit.btn(t[1], t[0], 0, 22)
		b.pressed.connect(_on_bottom.bind(t[2]))
		vbottom.add_child(b)
	# 打捞成功框（照设计稿 03：左边弹出，金币格 + 额外奖励格 + 收下）
	catch_box = PanelContainer.new()
	catch_box.visible = false
	root.add_child(catch_box)
	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 3)
	catch_box.add_child(cv)
	var ct := Kit.label("打捞成功！")
	ct.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(ct)
	catch_row = HBoxContainer.new()
	catch_row.add_theme_constant_override("separation", 3)
	catch_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.add_child(catch_row)
	var ok := Kit.btn("收下", "", 0, 20)
	for st in ["normal", "hover"]:
		ok.add_theme_stylebox_override(st, Kit.tex_box("btn_sel", 5, 3))
	ok.add_theme_color_override("font_color", Kit.CREAM)
	ok.add_theme_color_override("font_hover_color", Kit.CREAM)
	ok.pressed.connect(func(): catch_box.visible = false)
	cv.add_child(ok)


func _catch_cell(tex: Texture2D, text: String, tag := "", tag_col: Color = Color8(236, 186, 64)) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.tex_box("slot", 3, 2))
	p.custom_minimum_size = Vector2(52, 44)
	catch_row.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var t := TextureRect.new()
	t.texture = tex
	t.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	t.custom_minimum_size = Vector2(0, 26)
	if tex.get_width() > 46 or tex.get_height() > 26:      # 比格子大的图缩进格子里
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		t.custom_minimum_size = Vector2(46, 26)
	v.add_child(t)
	var l := Kit.label(text)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(l)
	if tag != "":
		var g := Kit.label(tag, tag_col)
		g.position = Vector2(-1, -2)
		t.add_child(g)


func _on_salvaged(r: Dictionary, _at: Vector2) -> void:
	for c in catch_row.get_children():
		catch_row.remove_child(c)
		c.queue_free()
	var q: Array = Items.QUALITY[int(r["q"])]
	_catch_cell(Kit.icon("coin"), "+%d" % int(r["coins"]), q[0] if int(r["q"]) > 0 else "", q[1])
	var ex: Dictionary = r["extra"]
	match ex.get("type", ""):
		"animal":
			var e: Dictionary = ex["e"]
			_catch_cell(AnimalDB.thumb(e["id"]), "%s %d★" % [e["name"], int(e["stars"])], "新" if ex["new"] else "")
			show_toast("救到了%s！在仓库-动物里放进船舱" % e["name"])
		"food":
			_catch_cell(load("res://assets/kit/food/%s.png" % ex["id"]), "%s×%d" % [Items.FOODS[ex["id"]]["name"], int(ex["n"])])
		"decor":
			_catch_cell(load("res://assets/kit/decor/%s.png" % ex["id"]), Items.DECORS[ex["id"]]["name"])
	catch_box.visible = true
	catch_box.reset_size()
	catch_box.position = Vector2(150, round((Game.view_h - catch_box.get_combined_minimum_size().y) / 2) - 10)
	catch_box.move_to_front()


func _on_arrived(sea: String, gift: int, reward: Dictionary) -> void:
	var msg := "到达 %s！金币 +%s" % [sea, Items.fmt(int(reward["coins"]))]
	if gift >= 0:
		msg += "，送你一间 %d号舱" % (gift + 1)
	if not reward["animal"].is_empty():
		msg += "，岸边救起一只%s（在仓库里）" % AnimalDB.by_id[reward["animal"]["id"]]["name"]
	show_toast(msg)


func _refresh_voyage() -> void:
	vplate_name.text = Game.sea_name()
	var k := Game.voyage_progress()
	vplate_bar.set_frac(k)
	vplate_pct.text = "%d%%" % int(k * 100.0)
	vcoin_btn.text = Items.fmt(Game.coins)
	vbottom.reset_size()
	vbottom.position = Vector2(_rx(956) - vbottom.get_combined_minimum_size().x, Game.view_h - 24)


func _on_bottom(p: String) -> void:
	open_panel("" if cur_panel == p else p)


func _on_expand() -> void:
	var cap := Game.cabin_cap(Game.cur_cabin)
	if cap >= Items.CABIN_CAP_MAX:
		show_toast("这间舱已经扩到最大 %d" % cap)
	elif Game.expand_cabin():
		show_toast("扩容成功，容量 %d" % Game.cabin_cap(Game.cur_cabin))
	else:
		show_toast("金币不够，扩容要 %s" % Items.fmt(Game.cap_price()))


func _refresh_counts() -> void:
	var c: Dictionary = Game.cabin()
	plate_name.text = "%d号舱 · %s" % [Game.cur_cabin + 1, c["name"]]
	var list := Game.cabin_animals()
	var avg := 0.0
	for e in list:
		avg += float(e["mood"])
	avg = avg / list.size() if list.size() > 0 else 0.0
	var n := int(round(avg / 20.0))
	for i in 5:
		plate_hearts[i].texture = heart_full if i < n else heart_empty
	cap_btn.text = "容量 %d/%d" % [Game.used_capacity(), Game.cabin_cap(Game.cur_cabin)]
	cap_plus.tooltip_text = "扩容 +%d：%s 金币" % [Items.CABIN_CAP_STEP, Items.fmt(Game.cap_price())]
	cap_plus.disabled = Game.cabin_cap(Game.cur_cabin) >= Items.CABIN_CAP_MAX
	coin_btn.text = Items.fmt(Game.coins)
	_refresh_voyage()
	bottom.reset_size()
	bottom.position = Vector2(_rx(956) - bottom.get_combined_minimum_size().x, Game.view_h - 24)
	_refresh_hint()


# ---------------- 弹出面板 ----------------
func open_panel(name: String, sub := "") -> void:
	if name != "" and not panels.has(name):
		var p
		match name:
			"cabins":
				p = PanelCabins.new()
			"store":
				p = PanelStore.new()
			"eco":
				p = PanelEco.new()
			"upgrade":
				p = PanelUpgrade.new()
			"world":
				p = PanelWorld.new()
			"book":
				p = PanelBook.new()
			"settings":
				p = PanelSettings.new()
		p.hud = self
		p.position = Vector2(_rx(PANEL_POS.x + PANEL_SIZE.x - p.panel_size.x), PANEL_POS.y)
		p.custom_minimum_size = p.panel_size
		p.size = p.panel_size
		root.add_child(p)
		p.build()
		panels[name] = p
	cur_panel = name
	for k in panels:
		panels[k].visible = k == name
	if name != "":
		if sub != "":
			panels[name].show_sub(sub)
		panels[name].refresh()
	tools.visible = name == "" and view == "cabin"
	cabin.eco_edit = name == "eco"
	if name != "eco":
		_on_decor_clicked(null)
	_refresh_hint()
	if tab_btns.has("世界"):
		_sync_tabs()


# ---------------- 点动物的信息气泡 ----------------
func _build_bubble() -> void:
	bubble = Kit.chip_panel()
	bubble.visible = false
	root.add_child(bubble)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 1)
	bubble.add_child(v)
	var h := HBoxContainer.new()
	v.add_child(h)
	bub_name = Kit.label()
	h.add_child(bub_name)
	bub_stars = Kit.Stars.new(1)
	h.add_child(bub_stars)
	bub_mood = _bub_row(v, "heart", Kit.RED)
	bub_full = _bub_row(v, "bowl", Kit.ORANGE)
	var hs := HBoxContainer.new()
	v.add_child(hs)
	var ti := TextureRect.new()
	ti.texture = Kit.icon("coin")
	ti.tooltip_text = "掉在地上还没捡的金币 / 上限（满了就停产）"
	hs.add_child(ti)
	bub_store = Kit.label()
	hs.add_child(bub_store)
	bub_sick = HBoxContainer.new()
	v.add_child(bub_sick)
	bub_sick.add_child(Kit.label("生病了", Kit.RED))
	bub_cure = Kit.btn("喂药", "", 0, 16)
	bub_cure.pressed.connect(_on_cure)
	bub_sick.add_child(bub_cure)
	var b := Kit.btn("收回仓库", "crate", 0, 18)
	b.pressed.connect(_on_recall)
	v.add_child(b)


func _bub_row(v: VBoxContainer, icon_name: String, col: Color):
	var h := HBoxContainer.new()
	v.add_child(h)
	var t := TextureRect.new()
	t.texture = Kit.icon(icon_name)
	h.add_child(t)
	var bar = Kit.Bar.new(56, col)
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(bar)
	return bar


func _on_recall() -> void:
	if bubble_animal and is_instance_valid(bubble_animal):
		Game.recall(bubble_animal.e)
	bubble.visible = false


func _on_cure() -> void:
	if bubble_animal and is_instance_valid(bubble_animal):
		if Game.cure(bubble_animal.e):
			show_toast("%s吃了药，好起来了" % bubble_animal.e["name"])
		else:
			show_toast("没有药了，去仓库-食物买")
	_fill_bubble()


func _on_animal_clicked(a) -> void:
	bubble_animal = a
	if a == null:
		bubble.visible = false
		return
	_fill_bubble()
	bubble.visible = true
	bubble.reset_size()
	_place_bubble()


func _fill_bubble() -> void:
	if not (bubble_animal and is_instance_valid(bubble_animal)):
		return
	var e: Dictionary = bubble_animal.e
	bub_name.text = e["name"]
	bub_stars.set_n(int(e["stars"]))
	bub_mood.set_frac(float(e["mood"]) / 100.0)
	bub_full.set_frac(float(e["full"]) / 100.0)
	bub_store.text = "地上 %d/%d" % [Game.floor_coins_of(e), Game.store_cap(e)]
	bub_sick.visible = e["sick"]
	bub_cure.text = "喂药（剩%d）" % int(Game.food.get("medicine", 0))


func _place_bubble() -> void:
	var a = bubble_animal
	var p: Vector2 = a.global_position + Vector2(-bubble.size.x / 2, -a.h - bubble.size.y - 22)
	p.x = clamp(p.x, 2, _rx(900) - bubble.size.x)
	p.y = max(p.y, 2)
	bubble.position = p.round()


# ---------------- 装饰工具条 ----------------
func _build_decor_bar() -> void:
	decor_bar = Kit.chip_panel()
	decor_bar.visible = false
	root.add_child(decor_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 2)
	decor_bar.add_child(h)
	for t in [["移动", "move"], ["翻转", "flip"], ["收回", "store"]]:
		var b := Kit.btn(t[0], "", 0, 16)
		b.pressed.connect(_on_decor_action.bind(t[1]))
		h.add_child(b)


func _on_decor_clicked(n) -> void:
	decor_sel = n
	decor_bar.visible = n != null
	if n:
		decor_bar.move_to_front()
		decor_bar.reset_size()
		var p: Vector2 = n.global_position + Vector2(-decor_bar.size.x / 2, n.offset.y - decor_bar.size.y - 3)
		p.x = clamp(p.x, 2, _rx(900) - decor_bar.size.x)
		p.y = max(p.y, 2)
		decor_bar.position = p.round()


func _on_decor_action(act: String) -> void:
	if decor_sel == null or not is_instance_valid(decor_sel):
		return
	var d: Dictionary = decor_sel.get_meta("d")
	match act:
		"move":
			cabin.start_move_decor(decor_sel)
			show_toast("移动鼠标摆位置，点一下放下")
		"flip":
			d["flip"] = not d["flip"]
			decor_sel.flip_h = d["flip"]
			Game.decor_moved()
		"store":
			Game.store_decor(d)
	_on_decor_clicked(null)


# ---------------- 改名框 ----------------
func _build_dialog() -> void:
	dialog = PanelContainer.new()
	dialog.visible = false
	root.add_child(dialog)
	var v := VBoxContainer.new()
	dialog.add_child(v)
	dialog_title = Kit.label()
	v.add_child(dialog_title)
	dialog_edit = LineEdit.new()
	dialog_edit.custom_minimum_size = Vector2(120, 16)
	dialog_edit.max_length = 6
	dialog_edit.text_submitted.connect(func(_t): _dialog_ok())
	v.add_child(dialog_edit)
	var h := HBoxContainer.new()
	v.add_child(h)
	var ok := Kit.hot(Kit.btn("确定", "", 50, 16))
	ok.pressed.connect(_dialog_ok)
	h.add_child(ok)
	var no := Kit.btn("取消", "", 50, 16)
	no.pressed.connect(func(): dialog.visible = false)
	h.add_child(no)


func ask_name(title: String, init: String, cb: Callable) -> void:
	dialog_title.text = title
	dialog_edit.text = init
	_dialog_cb = cb
	dialog.visible = true
	dialog.reset_size()
	dialog.position = (Vector2(_rx(PANEL_POS.x + PANEL_SIZE.x / 2), 100) - dialog.size / 2).round()
	dialog.move_to_front()
	dialog_edit.grab_focus()
	dialog_edit.select_all()


func _dialog_ok() -> void:
	dialog.visible = false
	if _dialog_cb.is_valid():
		_dialog_cb.call(dialog_edit.text)


# ---------------- 提示条 ----------------
func _build_toast() -> void:
	toast = Kit.chip_panel()
	toast.visible = false
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast.z_index = 1            # 面板是用到才建的、会排在后面，提示条要压在所有面板上面
	root.add_child(toast)
	toast_label = Kit.label()
	toast.add_child(toast_label)


func show_toast(msg: String) -> void:
	toast_label.text = msg
	toast.visible = true
	toast.reset_size()
	toast.move_to_front()
	toast.position = Vector2(round((Game.screen_w - toast.get_combined_minimum_size().x) / 2), 6)
	_toast_t = 2.4


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		if _toast_t <= 0.0:
			toast.visible = false
	if bubble.visible:
		if bubble_animal and is_instance_valid(bubble_animal) and bubble_animal.is_inside_tree() and bubble_animal.state != bubble_animal.S.LEAVE:
			_place_bubble()
			_bub_t -= delta
			if _bub_t <= 0.0:
				_bub_t = 0.25
				_fill_bubble()
		else:
			bubble.visible = false
	if decor_sel and not is_instance_valid(decor_sel):
		_on_decor_clicked(null)
	# 每秒刷一次心情和容量
	if Engine.get_process_frames() % 60 == 0:
		_refresh_counts()
		if cur_panel != "":
			panels[cur_panel].tick()
