extends "res://scripts/ui/panel_base.gd"
## 船舱面板：10 间舱两列卡片。当前舱绿色、已开放奶油色、未解锁灰色带价格。点卡片切舱，可改名、扩容。

var cards: GridContainer
var info: VBoxContainer


func _title() -> String:
	return "船舱"


func _icon() -> String:
	return "door"


func _build_body(v: VBoxContainer) -> void:
	cards = GridContainer.new()
	cards.columns = 2
	cards.add_theme_constant_override("h_separation", 10)
	cards.add_theme_constant_override("v_separation", 3)
	v.add_child(cards)
	info = VBoxContainer.new()
	info.add_theme_constant_override("separation", 1)
	v.add_child(info)


func _fill() -> void:
	clear(cards)
	clear(info)
	for i in Game.cabins.size():
		var c: Dictionary = Game.cabins[i]
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 2)
		cards.add_child(h)
		var b := Kit.btn("", "door" if c["open"] else "lock", 182, 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		h.add_child(b)
		if c["open"]:
			b.toggle_mode = true
			b.button_pressed = i == Game.cur_cabin
			var n := Game.cabin_animals(i).size()
			b.text = "%d号 %s  %d/%d  %d只" % [i + 1, c["name"], Game.used_capacity(i), Game.cabin_cap(i), n]
			b.tooltip_text = "当前所在船舱" if i == Game.cur_cabin else "点一下切到这间舱"
			b.pressed.connect(_on_card.bind(i))
			var r := Kit.btn("改名", "", 60, 20)
			r.pressed.connect(_on_rename.bind(i))
			h.add_child(r)
		else:
			b.disabled = true
			b.text = "%d号舱  未解锁" % [i + 1]
			var u := Kit.hot(Kit.btn(Items.fmt(Items.CABIN_PRICE[i]), "", 60, 20))
			u.add_theme_stylebox_override("normal", Kit.tex_box("btn_hot", 2, 3))
			u.tooltip_text = "解锁要 %s 金币" % Items.fmt(Items.CABIN_PRICE[i])
			if i in Items.CABIN_BY_VOYAGE:
				u.tooltip_text += "，或者航行满 %d 段免费送" % Items.CABIN_GIFT_LEGS[Items.CABIN_BY_VOYAGE.find(i)]
			u.pressed.connect(_on_unlock.bind(i))
			h.add_child(u)
	var cap := Game.cabin_cap(Game.cur_cabin)
	var h2 := row(info)
	h2.add_child(Kit.label("%d号舱 容量 %d/%d" % [Game.cur_cabin + 1, Game.used_capacity(), cap]))
	if cap < Items.CABIN_CAP_MAX:
		h2.add_child(Kit.label("· 扩容 +%d：" % Items.CABIN_CAP_STEP))
		coin_row(Game.cap_price(), h2)
		button("扩容", _on_expand, h2, true)
	else:
		h2.add_child(Kit.label("· 已扩到最大", Kit.MUTED))
	button("全部收回仓库", _on_recall_all, h2)
	line("2～5 号舱：航行每到一个新航区免费送一间（约 30 分钟一段），也可先用金币解锁", Kit.MUTED, info)


func _on_card(i: int) -> void:
	if i == Game.cur_cabin:
		_fill()
		return
	Game.switch_cabin(i)
	toast("来到 %d号舱 · %s" % [i + 1, Game.cabin()["name"]])


func _on_rename(i: int) -> void:
	hud.ask_name("给 %d号舱 起个名字（最多 6 字）" % [i + 1], Game.cabins[i]["name"], func(t): Game.rename_cabin(i, t))


func _on_unlock(i: int) -> void:
	if Game.unlock_cabin(i):
		toast("%d号舱 解锁了！" % [i + 1])
	else:
		toast("金币不够，解锁要 %s" % Items.fmt(Items.CABIN_PRICE[i]))


func _on_expand() -> void:
	if Game.expand_cabin():
		toast("扩容成功，容量 %d" % Game.cabin_cap(Game.cur_cabin))
	else:
		toast("金币不够，扩容要 %s" % Items.fmt(Game.cap_price()))


func _on_recall_all() -> void:
	if Game.cabin_animals().is_empty():
		toast("这间舱没有动物")
	else:
		Game.recall_all()
		toast("全部收回仓库了")
