extends Node2D
## 入口：船舱内景 + 航行画面 + 界面（右侧「航行」「动物」页签或左下绿钮切换）。
## 自测：Godot.exe --path . -- --autotest=<输出目录>
##   用单独的存档开新游戏，放一批动物、装饰、食盆、便便、地上金币，逐个打开面板截图，
##   再真鼠标点：捡金币、航行页签、漂浮物、升级、回船舱，最后退出（不动正式存档）。

const Items := preload("res://scripts/items.gd")

var cabin
var voyage
var hud
var _auto_dir := ""


func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			_auto_dir = a.get_slice("=", 1)
	if _auto_dir != "":
		Game.save_path = "user://autotest_save.json"
		Game.new_game()
	cabin = preload("res://scripts/cabin.gd").new()
	add_child(cabin)
	voyage = preload("res://scripts/voyage.gd").new()
	add_child(voyage)
	hud = preload("res://scripts/ui/hud.gd").new()
	add_child(hud)
	hud.bind(cabin, voyage)
	if _auto_dir != "":
		_autotest(_auto_dir)


func _shot(name: String) -> void:
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(_auto_dir.path_join(name))
	print("SHOT ", name)


func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout


func _click(p: Vector2) -> void:
	for down in [true, false]:
		var ev := InputEventMouseButton.new()
		ev.button_index = MOUSE_BUTTON_LEFT
		ev.pressed = down
		ev.position = p
		ev.global_position = p
		get_viewport().push_input(ev, true)
		await get_tree().process_frame


func _btn(parent: Node, text: String) -> Button:
	for b in parent.get_children():
		if b is Button and b.text == text:
			return b
	return null


func _autotest(dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(dir)
	Game.force_night = 0
	Game.coins = 500000
	Game.coins_changed.emit()
	Game.expand_cabin()
	Game.test_all_species = true
	for id in ["xiongmao", "shizi", "changjinglu", "qie", "lankongque", "ciwei"]:
		var e := Game.make_animal(id, randi_range(1, 4))
		Game.place(e)
		await _wait(0.3)
	Game.test_all_species = false
	for id in ["haitun", "banma"]:
		Game.make_animal(id, 3)
	Game.animals_changed.emit()
	Game.place_decor("nest", Vector2(120, 206))
	Game.buy_decor("bamboo")
	Game.place_decor("bamboo", Vector2(300, 200))
	Game.buy_decor("pond")
	Game.place_decor("pond", Vector2(640, 212))
	Game.unlock_food("apple")
	await _wait(4.0)
	var cats := Game.cabin_animals()
	# 地上金币：头一只掉满，第二只掉几枚
	Game._produce(cats[0], float(Game.store_cap(cats[0])))
	Game._produce(cats[1], float(Game.drop_unit(cats[1]) * 3))
	cats[2]["sick"] = true
	cats[3]["full"] = 30.0
	for i in 3:
		Game._poop(cats[i + 2])
	Game.cur_food = "carrot"
	Game.drop_bowl(Vector2(470, 208))
	Game.cabin_changed.emit()
	await _wait(2.0)
	await _shot("01_cabin.png")
	# 金币下落中途
	Game._drop_coin(cats[2], 9)
	await _wait(0.15)
	await _shot("02_coin_fall.png")
	var a = cabin.animals[int(cats[0]["uid"])]
	hud._on_animal_clicked(a)
	await _wait(0.6)
	await _shot("03_bubble.png")
	hud._on_animal_clicked(null)
	# 真点一枚地上的金币
	var cn = null
	for n in cabin.layer.get_children():
		if n.is_in_group("coin"):
			cn = n
	var before := Game.coins
	var floor_before: int = Game.cabin()["coins"].size()
	await _click(cn.position + Vector2(0, -4))
	await _wait(0.2)
	print("COIN_PICK gain=%d piles %d->%d" % [Game.coins - before, floor_before, Game.cabin()["coins"].size()])
	await _shot("04_coin_pick.png")
	for t in [["store", "shop", "05_store_shop.png"], ["store", "food", "06_store_food.png"], ["store", "mine", "07_store_mine.png"]]:
		hud.open_panel(t[0], t[1])
		await _wait(0.4)
		await _shot(t[2])
	hud.open_panel("")
	# ---- 航行：真点右侧「航行」页签 ----
	Game.voyage["dist"] = Items.FUJI_AT + 30.0
	await _click(hud.tab_btns["航行"].get_global_rect().get_center())
	await _wait(1.0)
	print("VIEW after tab=%s voyage_visible=%s cabin_visible=%s" % [hud.view, voyage.visible, cabin.visible])
	await _shot("10_voyage.png")
	var f = voyage.spawn_float("crate")
	f.pos_f.x = 140.0
	await _wait(0.5)
	await _shot("11_float.png")
	before = Game.coins
	await _click(f.position + Vector2(0, -6))
	await _wait(0.4)
	print("SALVAGE gain=%d box=%s" % [Game.coins - before, hud.catch_box.visible])
	await _shot("12_catch.png")
	hud._on_salvaged(Game.salvage(true), Vector2.ZERO)
	await _wait(0.3)
	await _shot("13_catch_extra.png")
	await _click(_btn(hud.catch_box.get_child(0), "收下").get_global_rect().get_center())
	# 真点「升级」再点引擎价格
	await _click(_btn(hud.vbottom, "升级").get_global_rect().get_center())
	await _wait(0.4)
	await _shot("14_upgrade.png")
	await _click(hud.panels["upgrade"].buy_btns["eng"].get_global_rect().get_center())
	await _wait(0.4)
	print("UPGRADE eng=%d panel=%s" % [int(Game.voyage["eng"]), hud.cur_panel])
	await _shot("15_upgrade_done.png")
	hud.open_panel("")
	Game.force_night = 1
	await _wait(4.0)
	await _shot("16_voyage_night.png")
	Game.force_night = 0
	# 到达新航区：免费送 2 号舱
	Game.voyage["dist"] = Items.LEG_SECONDS - 1.5
	await _wait(2.5)
	print("ARRIVE leg=%d sea=%s cabin2_open=%s" % [int(Game.voyage["leg"]), Game.sea_name(), Game.cabins[1]["open"]])
	await _shot("17_arrive.png")
	# 真点左下「回船舱」
	await _click(hud.switch_btn.get_global_rect().get_center())
	await _wait(0.5)
	print("VIEW after switch=%s" % hud.view)
	await _shot("18_back_cabin.png")
	print("AUTOTEST_DONE coins=%d cap=%d/%d animals=%d floor_coins=%d" % [Game.coins, Game.used_capacity(0), Game.cabin_cap(0), Game.animals.size(), Game.cabin()["coins"].size()])
	get_tree().quit()
