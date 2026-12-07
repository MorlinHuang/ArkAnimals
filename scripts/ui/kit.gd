extends RefCounted
## 界面工具：统一像素风（木框 1 格深描边 + 奶油底、绿=选中、14 格图标、缝合像素字体不抗锯齿）。
## 素材在 assets/kit/ui、assets/kit/icons（云桌面 tools/mk_godot_kit.py 导出）。

const INK := Color8(59, 35, 20)
const TXT := Color8(74, 44, 23)
const CREAM := Color8(246, 231, 196)
const CREAM_D := Color8(222, 199, 152)
const GREEN := Color8(63, 107, 58)
const GREEN_L := Color8(96, 146, 80)
const GOLD := Color8(236, 186, 64)
const RED := Color8(214, 72, 72)
const ORANGE := Color8(230, 140, 50)
const MUTED := Color8(140, 112, 86)

const HEART := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
const STAR := ["00100", "01110", "11111", "01110", "01010"]


static func tex_box(name: String, margin: int, pad_x: int, pad_y: int) -> StyleBoxTexture:
	var s := StyleBoxTexture.new()
	s.texture = load("res://assets/kit/ui/%s.png" % name)
	s.texture_margin_left = margin
	s.texture_margin_right = margin
	s.texture_margin_top = margin
	s.texture_margin_bottom = margin
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func font() -> FontFile:
	var f: FontFile = load("res://assets/kit/font/fusion-pixel-12px-proportional-zh_hans.otf.woff2")
	f.antialiasing = TextServer.FONT_ANTIALIASING_NONE
	f.hinting = TextServer.HINTING_NONE
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	f.generate_mipmaps = false
	return f


static func make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 12
	t.set_stylebox("normal", "Button", tex_box("btn", 4, 5, 3))
	t.set_stylebox("hover", "Button", tex_box("btn_hover", 4, 5, 3))
	t.set_stylebox("pressed", "Button", tex_box("btn_sel", 4, 5, 3))
	t.set_stylebox("hover_pressed", "Button", tex_box("btn_sel", 4, 5, 3))
	t.set_stylebox("disabled", "Button", tex_box("btn_off", 4, 5, 3))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", TXT)
	t.set_color("font_hover_color", "Button", TXT)
	t.set_color("font_focus_color", "Button", TXT)
	t.set_color("font_pressed_color", "Button", CREAM)
	t.set_color("font_hover_pressed_color", "Button", CREAM)
	t.set_color("font_disabled_color", "Button", Color8(236, 226, 206))
	t.set_constant("h_separation", "Button", 3)
	t.set_stylebox("panel", "PanelContainer", tex_box("panel", 5, 7, 6))
	t.set_color("font_color", "Label", TXT)
	t.set_constant("line_spacing", "Label", 0)
	t.set_constant("separation", "HBoxContainer", 3)
	t.set_constant("separation", "VBoxContainer", 3)
	t.set_constant("h_separation", "GridContainer", 3)
	t.set_constant("v_separation", "GridContainer", 3)
	t.set_stylebox("normal", "LineEdit", tex_box("slot", 1, 3, 2))
	t.set_stylebox("focus", "LineEdit", tex_box("slot_sel", 1, 3, 2))
	t.set_color("font_color", "LineEdit", TXT)
	t.set_color("caret_color", "LineEdit", TXT)
	t.set_stylebox("panel", "TooltipPanel", tex_box("chip", 1, 3, 2))
	t.set_color("font_color", "TooltipLabel", TXT)
	# 滚动条：细木条
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM_D
	sb.content_margin_left = 2
	sb.content_margin_right = 2
	var gr := StyleBoxFlat.new()
	gr.bg_color = Color8(166, 108, 54)
	gr.content_margin_left = 2
	gr.content_margin_right = 2
	t.set_stylebox("scroll", "VScrollBar", sb)
	t.set_stylebox("grabber", "VScrollBar", gr)
	t.set_stylebox("grabber_highlight", "VScrollBar", gr)
	t.set_stylebox("grabber_pressed", "VScrollBar", gr)
	return t


static func icon(name: String) -> Texture2D:
	return load("res://assets/kit/icons/%s.png" % name)


static func btn(text: String, icon_name := "", w := 0, h := 18) -> Button:
	var b := Button.new()
	b.text = text
	if icon_name != "":
		b.icon = icon(icon_name)
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


## 橙色按钮：购买 / 确认
static func hot(b: Button) -> Button:
	b.add_theme_stylebox_override("normal", tex_box("btn_hot", 4, 5, 3))
	b.add_theme_stylebox_override("hover", tex_box("btn_hover", 4, 5, 3))
	return b


## 小格子按钮（网格里的动物/食物/装饰）
static func slot(w: int, h: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(w, h)
	b.focus_mode = Control.FOCUS_NONE
	b.toggle_mode = true
	b.add_theme_stylebox_override("normal", tex_box("slot", 1, 1, 1))
	b.add_theme_stylebox_override("hover", tex_box("slot_hover", 1, 1, 1))
	b.add_theme_stylebox_override("pressed", tex_box("slot_sel", 1, 1, 1))
	b.add_theme_stylebox_override("hover_pressed", tex_box("slot_sel", 1, 1, 1))
	b.add_theme_stylebox_override("disabled", tex_box("slot", 1, 1, 1))
	b.add_theme_color_override("font_pressed_color", TXT)
	b.add_theme_color_override("font_hover_pressed_color", TXT)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	return b


static func label(text := "", col := TXT) -> Label:
	var l := Label.new()
	l.text = text
	if col != TXT:
		l.add_theme_color_override("font_color", col)
	return l


static func chip_panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", tex_box("chip", 1, 3, 2))
	return p


static func pattern_tex(rows: Array, col: Color, edge := Color(0, 0, 0, 0)) -> ImageTexture:
	var hgt := rows.size()
	var wid: int = rows[0].length()
	var img := Image.create(wid, hgt, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in hgt:
		for x in wid:
			if rows[y][x] == "1":
				img.set_pixel(x, y, col)
	return ImageTexture.create_from_image(img)


static func heart_tex(full: bool) -> ImageTexture:
	if full:
		return pattern_tex(HEART, RED)
	# 空心：只留外圈
	var rows: Array = []
	for y in HEART.size():
		var s := ""
		for x in HEART[y].length():
			var on: bool = HEART[y][x] == "1"
			var inner := on
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx: int = x + d.x
				var ny: int = y + d.y
				if nx < 0 or ny < 0 or ny >= HEART.size() or nx >= HEART[ny].length() or HEART[ny][nx] != "1":
					inner = false
			s += "1" if on and not inner else "0"
		rows.append(s)
	return pattern_tex(rows, Color8(160, 110, 100))


static func star_tex(on := true) -> ImageTexture:
	return pattern_tex(STAR, GOLD if on else CREAM_D)


## 状态条：深描边 + 底色 + 进度色
class Bar extends Control:
	var frac := 0.0
	var col := Color8(96, 146, 80)

	func _init(w := 60, c := Color8(96, 146, 80)) -> void:
		custom_minimum_size = Vector2(w, 5)
		col = c
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_frac(f: float) -> void:
		frac = clampf(f, 0.0, 1.0)
		queue_redraw()

	func _draw() -> void:
		var w := int(size.x)
		var y := int((size.y - 5) / 2)
		draw_rect(Rect2(0, y, w, 5), Color8(59, 35, 20))
		draw_rect(Rect2(1, y + 1, w - 2, 3), Color8(222, 199, 152))
		var fw := int((w - 2) * frac)
		if fw > 0:
			draw_rect(Rect2(1, y + 1, fw, 3), col)


## 一排星星（1～7 星）
class Stars extends Control:
	var n := 1
	var step := 6
	var tex_on: Texture2D

	func _init(_n := 1, _step := 6) -> void:
		tex_on = load("res://scripts/ui/kit.gd").star_tex(true)
		step = _step
		set_n(_n)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_n(_n: int) -> void:
		n = _n
		custom_minimum_size = Vector2(n * step + 5 - step, 5)
		queue_redraw()

	func _draw() -> void:
		var y := int((size.y - 5) / 2)
		for i in n:
			draw_texture(tex_on, Vector2(i * step, y))
