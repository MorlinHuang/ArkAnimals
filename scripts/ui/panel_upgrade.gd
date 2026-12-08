extends "res://scripts/ui/panel_base.gd"
## 方舟升级（航行画面里点「升级」）：引擎 / 雷达 / 运气三张卡，照 UI 设计稿 02_航行_方舟升级。

var cards: HBoxContainer
var buy_btns: Dictionary = {}    # 升级键 -> 价格按钮（自测真点击用）


func _init() -> void:
	panel_size = Vector2(440, 128)


func _title() -> String:
	return "方舟升级"


func _icon() -> String:
	return "tools"


func _build_body(v: VBoxContainer) -> void:
	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 4)
	cards.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(cards)
	var tip := Kit.label("点漂浮物打捞得金币，运气好还能救到动物、捞到食物和装饰", Kit.MUTED)
	v.add_child(tip)


func _fill() -> void:
	clear(cards)
	buy_btns.clear()
	for k in Items.UPGRADE_ORDER:
		_card(k)


func _card(k: String) -> void:
	var u: Dictionary = Items.UPGRADES[k]
	var lv := int(Game.voyage[k])
	var maxed := lv >= int(u["max"])
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", Kit.tex_box("chip", 4, 4))
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cards.add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	p.add_child(v)
	var ic := TextureRect.new()
	ic.texture = Kit.icon(u["icon"])
	ic.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	ic.custom_minimum_size = Vector2(0, 18)
	v.add_child(ic)
	var nm := Kit.label("%s Lv.%d" % [u["name"], lv])
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(nm)
	var sep := ColorRect.new()
	sep.color = Kit.CREAM_D
	sep.custom_minimum_size = Vector2(0, 1)
	v.add_child(sep)
	var w := Kit.label(u["what"], Kit.MUTED)
	w.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(w)
	var cur := Items.upgrade_text(k, lv)
	var eff := Kit.label(cur + " → " + Items.upgrade_text(k, lv + 1) if not maxed else cur + "（满级）")
	eff.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(eff)
	var fill := Control.new()
	fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(fill)
	if maxed:
		var b := Kit.btn("已满级", "", 0, 20)
		b.disabled = true
		v.add_child(b)
	else:
		var price := Game.upgrade_price(k)
		var b := Kit.btn(Items.fmt(price), "coin", 0, 20)
		b.add_theme_stylebox_override("normal", Kit.tex_box("btn_sel", 5, 3))
		b.add_theme_color_override("font_color", Kit.CREAM if Game.coins >= price else Kit.GOLD)
		b.tooltip_text = "升级要 %s 金币" % Items.fmt(price)
		b.pressed.connect(_on_up.bind(k))
		v.add_child(b)
		buy_btns[k] = b


func _on_up(k: String) -> void:
	if Game.upgrade(k):
		toast("%s 升到 Lv.%d" % [Items.UPGRADES[k]["name"], int(Game.voyage[k])])
	else:
		toast("金币不够，升级要 %s" % Items.fmt(Game.upgrade_price(k)))
