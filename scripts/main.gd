extends Node2D
## 入口：船舱内景 + 航行画面 + 界面（右侧「航行」「动物」页签或左下绿钮切换）。
## 自测：Godot.exe --path . -- --autotest=<输出目录>
##   用单独的存档开新游戏，放一批动物、装饰、食盆、便便、地上金币，逐个打开面板截图，
##   再真鼠标点：捡金币、航行页签、漂浮物、升级、回船舱，最后退出（不动正式存档）。

const Items := preload("res://scripts/items.gd")

var cabin
var voyage
var hud
var desk
var world: CanvasGroup
var cam_x := 0.0            # 窗口左边缘对着房间的哪一格（放大后房间比窗口宽）
var _zoom_want := NAN       # 滚轮缩放后镜头想去的位置，等窗口改完大小再夹进房间范围
var _auto_dir := ""


func _ready() -> void:
	randomize()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			_auto_dir = a.get_slice("=", 1)
	if _auto_dir != "":
		Game.save_path = "user://autotest_save.json"
		Game.test_infinite_coins = false
		Game.new_game()
	get_viewport().size_changed.connect(_on_resized)
	_on_resized()
	world = CanvasGroup.new()       # 船舱+航行合成一层，桌宠窗口变淡时整层一起淡
	add_child(world)
	voyage = preload("res://scripts/voyage.gd").new()     # 航行画面在下面，船舱盖在上面（船舱的窗是挖空的）
	world.add_child(voyage)
	cabin = preload("res://scripts/cabin.gd").new()
	world.add_child(cabin)
	hud = preload("res://scripts/ui/hud.gd").new()
	add_child(hud)
	desk = preload("res://scripts/desk_window.gd").new()
	add_child(desk)
	desk.setup(world, hud.root, _auto_dir == "")
	hud.desk = desk
	hud.bind(cabin, voyage)
	if _auto_dir != "":
		_autotest(_auto_dir)


## 窗口拉宽时画面跟着铺满：船舱加开间、航行背景多卷一段、界面贴边
func _on_resized() -> void:
	var sz := get_viewport().get_visible_rect().size
	var sw := maxi(960, int(sz.x))
	var w := maxi(sw, Dock.world_w()) if Dock.live else sw    # 自测不贴底，房间宽度直接跟窗口走
	var h := maxi(Game.VIEW_H, int(sz.y))
	if w != Game.view_w or h != Game.view_h or sw != Game.screen_w:
		Game.view_w = w
		Game.screen_w = sw
		Game.view_h = h
		Game.view_resized.emit()
	_set_cam(cam_x if is_nan(_zoom_want) else _zoom_want)
	_zoom_want = NAN


## 镜头左右位置：夹在房间范围里，放大后也看不到房间外面
func _set_cam(x: float) -> void:
	cam_x = clampf(round(x), 0.0, float(Game.view_w - Game.screen_w))
	if world:
		world.position.x = -cam_x


## 滚轮缩放以鼠标所在位置为中心：鼠标下面那一格，缩放前后还在鼠标下面（到了房间边就贴边）
func zoom(dir: int, mouse_x: float) -> void:
	var s0: int = desk.scale
	var s1 := clampi(s0 + dir, desk.min_scale(), desk.max_scale())
	if s1 == s0:
		return
	_zoom_want = cam_x + mouse_x - mouse_x * float(s0) / float(s1)
	desk.set_scale(s1)


func _unhandled_input(event: InputEvent) -> void:
	# 鼠标滚轮放大缩小（面板里的滚动列表会先吃掉滚轮，不会走到这里）
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		zoom(1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else -1, event.position.x)
		get_viewport().set_input_as_handled()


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


## 真发滚轮：先把档位推到底（times 次），测“到头不再变”
func _wheel(btn: int, times: int) -> void:
	for n in (times if btn == MOUSE_BUTTON_WHEEL_DOWN else 1):
		var ev := InputEventMouseButton.new()
		ev.button_index = btn
		ev.pressed = true
		ev.position = Vector2(480, 140)
		ev.global_position = ev.position
		get_viewport().push_input(ev, true)
		await get_tree().process_frame
		await get_tree().process_frame


func _btn(parent: Node, text: String) -> Button:
	for b in parent.get_children():
		if b is Button and b.text == text:
			return b
	return null


## 撒娇：素材没到的先拿走路帧顶替。让动物朝房间中间走着，真点它身上：立即切到撒娇帧、原地停住；
## 播放中再点不重播；播完接着走。顺带验点击判定按当前帧算（帧外透明处点不中）。
func _test_cute(a) -> void:
	if a.cute.is_empty():
		var fake: Dictionary = a.walk.duplicate()
		fake["fps"] = 6.0
		a.cute = fake
	var xa: float = a.pos_f.x
	a._walk_to(Vector2(xa + (200.0 if xa < Game.view_w / 2.0 else -200.0), a.pos_f.y), a.S.WALK)
	await _wait(0.5)
	var hit := Vector2.INF
	for dy in range(-a.h + 1, 0, 2):
		for dx in range(-a.w, a.w, 2):
			var p: Vector2 = a.position + Vector2(dx, dy)
			if hit == Vector2.INF and a.hit_test(p) and cabin._pick(p) == a and cabin._pick_coin_at(p) == null:
				hit = p
	var miss: bool = a.hit_test(a.position + Vector2(0, -a.h * 3))
	var x0: float = a.pos_f.x
	await _click(cabin.to_global(hit))
	var t0: float = a.cute_t
	await _wait(0.3)
	await _shot("04_cute.png")
	var x1: float = a.pos_f.x
	await _click(cabin.to_global(hit))
	var t1: float = a.cute_t
	var n: int = (a.cute["frames"] as Array).size()
	await _wait(float(n) / float(a.cute["fps"]) + 0.4)
	print("CUTE id=%s walked_dx=%.1f hit=%s miss_outside=%s started=%s frozen_dx=%.1f replay_blocked=%s ended=%s state=%d resumed_dx=%.1f" % [
		a.e["id"], x0 - xa, hit != Vector2.INF, not miss, t0 >= 0.0, x1 - x0, t1 > 0.2, a.cute_t < 0.0, a.state, a.pos_f.x - x1])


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
	# 十套墙面、十套地面逐套换上，摆上这一套的系列装饰（挂墙的排在墙上、落地的靠里排一排），各截一张；
	# 最后一张墙和地面混搭（墙面、地面、装饰三样分开买、分开用）
	Game.owned_bg = range(Items.BGS.size())
	Game.owned_floor = range(Items.FLOORS.size())
	var old_decor: Array = Game.cabin()["decor"].duplicate()
	for k in Items.BGS.size():
		Game.use_bg(k)
		Game.use_floor(k)
		Game.cabin()["decor"].clear()
		var ids: Array = Items.DECOR_ORDER.filter(func(id): return Items.decor_set(id) == Items.DECOR_SETS[k + 1])
		var xw := 150.0
		var xf := 30.0
		for id in ids:
			var tw: float = load("res://assets/kit/decor/%s.png" % id).get_width()
			Game.decor_stock[id] = 1
			if Items.decor_on_wall(id):
				Game.place_decor(id, Vector2(xw + tw / 2.0, cabin.decor_y_range(id).x))
				xw += tw + 40.0
			else:
				Game.place_decor(id, Vector2(xf + tw / 2.0, cabin.FLOOR_TOP + 10))
				xf += tw + 14.0
		await _wait(0.3)
		print("SET %s decor=%d" % [Items.BGS[k]["name"], ids.size()])
		await _shot("01r_room_%02d.png" % k)
	hud.open_panel("eco", "decor")
	hud.panels["eco"]._on_decor_set("星")
	await _wait(0.4)
	await _shot("01v_eco_decor.png")
	hud.open_panel("")
	# 墙饰只能在墙上挪：真发鼠标移动，把一件墙饰往地面拖，y 要被拦在墙里
	var wn = null
	for n in cabin.layer.get_children():
		if n.is_in_group("decor") and Items.decor_on_wall(n.get_meta("d")["id"]):
			wn = n
	cabin.start_move_decor(wn)
	var mv := InputEventMouseMotion.new()
	mv.position = cabin.to_global(Vector2(400, 250))
	mv.global_position = mv.position
	get_viewport().push_input(mv, true)
	await get_tree().process_frame
	print("WALL_DECOR id=%s moved_to=%s wall_h=%d" % [wn.get_meta("d")["id"], wn.position, cabin.WALL_H])
	cabin.moving_decor = null
	Game.cabin()["decor"].clear()
	Game.cabin()["decor"].append_array(old_decor)
	Game.use_bg(1)
	Game.use_floor(6)
	await _wait(0.3)
	print("ROOM wall=%s floor=%s wall_tex=%s floor_y=%d..%d door_x=%d" % [Items.BGS[int(Game.cabin()["bg"])]["name"], Items.FLOORS[int(Game.cabin()["floor"])]["name"],
		cabin.bg_wall.texture.get_size(), cabin.FLOOR_TOP, cabin.FLOOR_BOT, cabin.door_x])
	await _shot("01s_room_mix.png")
	hud.open_panel("eco", "bg")
	await _wait(0.4)
	await _shot("01t_eco_wall.png")
	hud.open_panel("eco", "floor")
	await _wait(0.4)
	await _shot("01u_eco_floor.png")
	hud.open_panel("")
	Game.use_bg(0)
	Game.use_floor(0)
	await _wait(0.3)
	# 金币下落中途
	Game._drop_coin(cats[2], 9)
	await _wait(0.15)
	await _shot("02_coin_fall.png")
	var a = cabin.animals[int(cats[0]["uid"])]
	hud._on_animal_clicked(a)
	await _wait(0.6)
	await _shot("03_bubble.png")
	hud._on_animal_clicked(null)
	await _test_cute(cabin.animals[int(cats[5]["uid"])])
	# 鼠标划过一枚地上的金币就进账（挑没被左下、右下按钮挡住的）
	var cn = null
	for n in cabin.layer.get_children():
		if n.is_in_group("coin") and (cn == null or (n.position.x > 80.0 and n.position.x < 540.0)):
			cn = n
	var before := Game.coins
	var floor_before: int = Game.cabin()["coins"].size()
	var hv := InputEventMouseMotion.new()
	hv.position = cn.global_position + Vector2(0, -4)
	hv.global_position = hv.position
	get_viewport().push_input(hv, true)
	await _wait(0.2)
	print("COIN_HOVER gain=%d piles %d->%d" % [Game.coins - before, floor_before, Game.cabin()["coins"].size()])
	await _shot("04_coin_pick.png")
	for t in [["store", "shop", "05_store_shop.png"], ["store", "food", "06_store_food.png"], ["store", "mine", "07_store_mine.png"]]:
		hud.open_panel(t[0], t[1])
		await _wait(0.4)
		await _shot(t[2])
	hud.open_panel("")
	# ---- 航行：真点右侧「航行」页签 ----
	Game.voyage["dist"] = Items.LANDMARK_AT + 30.0
	await _click(hud.tab_btns["航行"].get_global_rect().get_center())
	await _wait(1.0)
	print("VIEW after tab=%s voyage_peek=%s cabin_visible=%s" % [hud.view, voyage.peek, cabin.visible])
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
	# 世界海图：真点「世界」页签 → 点欧洲（要付钱）→ 真点「解锁并起航」→ 航行画面换成欧洲的景；
	# 再把其余三洲各开一遍截图，最后回亚洲（去过的洲不再收钱）
	Game.gain(200000)
	await _click(hud.tab_btns["世界"].get_global_rect().get_center())
	await _wait(0.5)
	var wp = hud.panels["world"]
	print("WORLD open panel=%s tab=%s plates=%s" % [hud.cur_panel, hud.tab_btns["世界"].button_pressed, wp.plates.keys()])
	await _shot("17a_world.png")
	await _click(wp.plates["europe"].get_global_rect().get_center())
	await _wait(0.3)
	print("WORLD locked_cont btn=%s disabled=%s" % [wp.go_btn.text, wp.go_btn.disabled])
	await _shot("17b_world_locked.png")
	before = Game.coins
	await _click(wp.go_btn.get_global_rect().get_center())
	await _wait(0.6)
	print("WORLD sail_europe paid=%d sea=%s view=%s panel=%s" % [before - Game.coins, Game.sea_name(), hud.view, hud.cur_panel])
	for k in ["europe", "africa", "america", "oceania", "asia"]:
		before = Game.coins
		var why := "" if k == "europe" else Game.sail_to(k)
		Game.voyage["dist"] = Items.LANDMARK_AT + 30.0
		voyage._in_sea = INF
		await _wait(0.5)
		print("SEA %s why=%s paid=%d lm=%s x=%d mid_w=%d" % [k, why, before - Game.coins, voyage.landmark.visible, int(voyage.landmark.position.x), voyage.mid_wall.texture.get_width()])
		await _shot("17s_sea_%s.png" % k)
		if k != "asia":         # 四洲各有四个地标，每段航程轮一个；漂浮物是各洲自己的四样
			var leg0 := int(Game.voyage["leg"])
			var seen := {}
			for i in voyage.lms.size():
				Game.voyage["leg"] = leg0 + i
				await _wait(0.3)
				seen[voyage.landmark.texture.resource_path.get_file()] = voyage.landmark.get_index() > voyage.far.get_index()
				await _shot("17t_%s_lm%d.png" % [k, i + 1])
			Game.voyage["leg"] = leg0
			var kinds := {}
			for i in 40:
				var fl = voyage.spawn_float()
				kinds[fl.kind] = fl.tex() != null
				fl.queue_free()
			var x := 60.0
			for kd in Items.float_kinds(k):
				var fl = voyage.spawn_float(kd)
				fl.pos_f.x = x
				x += 60.0
			await _wait(0.4)
			print("LMS %s lms=%s floats=%s props=%d" % [k, seen, kinds, voyage.mid_props.items.size()])
			await _shot("17u_%s_floats.png" % k)
			for fl in voyage.floats_layer.get_children():
				fl.queue_free()
	await _click(hud.tab_btns["世界"].get_global_rect().get_center())
	await _wait(0.5)
	await _click(wp.plates["asia"].get_global_rect().get_center())
	await _wait(0.3)
	print("WORLD here btn=%s disabled=%s" % [wp.go_btn.text, wp.go_btn.disabled])
	await _shot("17c_world_here.png")
	await _click(hud.tab_btns["世界"].get_global_rect().get_center())
	await _wait(0.3)
	print("WORLD closed panel=%s" % hud.cur_panel)
	# 图鉴：真点「图鉴」页签 → 点一只救到的 → 点一只没救到的（黑影）→ 救到的萌宠点「去领养」跳到仓库
	await _click(hud.tab_btns["图鉴"].get_global_rect().get_center())
	await _wait(0.5)
	var bp = hud.panels["book"]
	print("BOOK open panel=%s tab=%s cells=%d found=%d" % [hud.cur_panel, hud.tab_btns["图鉴"].button_pressed, bp.cells.size(), Game.registered.size()])
	var got_id := ""
	var miss_id := ""
	for sp in bp.order:
		if got_id == "" and Game.registered.has(sp["id"]) and sp["continent"] != "萌宠":
			got_id = sp["id"]
		if miss_id == "" and not Game.registered.has(sp["id"]):
			miss_id = sp["id"]
	if got_id != "":
		await _click(bp.cells[got_id].get_global_rect().get_center())
		await _wait(0.3)
		print("BOOK got sel=%s" % bp.sel)
		await _shot("18a_book_got.png")
	if miss_id != "":
		await _click(bp.cells[miss_id].get_global_rect().get_center())
		await _wait(0.3)
		print("BOOK miss sel=%s tip=%s" % [bp.sel, bp.cells[miss_id].tooltip_text])
		await _shot("18b_book_miss.png")
	await _click(bp.cells["tuzi"].get_global_rect().get_center())
	await _wait(0.3)
	await _shot("18c_book_pet.png")
	var go: Button = null
	for c in bp.detail.get_children():
		if c is Button and c.text == "去领养":
			go = c
	await _click(go.get_global_rect().get_center())
	await _wait(0.4)
	print("BOOK adopt panel=%s sub=%s species=%s" % [hud.cur_panel, hud.panels["store"].sub, hud.panels["store"].sel_species])
	await _shot("18d_book_to_store.png")
	hud.open_panel("")
	await _wait(0.2)
	# 真点左下「回船舱」
	await _click(hud.switch_btn.get_global_rect().get_center())
	await _wait(0.5)
	print("VIEW after switch=%s" % hud.view)
	await _shot("18_back_cabin.png")
	# 把窗口拉宽：船舱、航行、界面都要跟着铺满
	get_window().size = Vector2i(3000, 290)
	await _wait(0.8)
	print("WIDE view_w=%d door_x=%d tabs_right=%d" % [Game.view_w, cabin.door_x, int(hud.tab_btns["航行"].get_global_rect().end.x)])
	await _shot("19_wide_cabin.png")
	hud.open_panel("store", "shop")
	await _wait(0.4)
	await _shot("20_wide_store.png")
	hud.open_panel("")
	hud.show_view("voyage")
	await _wait(0.8)
	await _shot("21_wide_voyage.png")
	get_window().size = Vector2i(960, 290)
	hud.show_view("cabin")
	await _wait(0.8)
	var far_x := 0.0
	for an in cabin.animals.values():
		far_x = maxf(far_x, an.pos_f.x)
	print("NARROW view_w=%d max_animal_x=%d" % [Game.view_w, int(far_x)])
	await _shot("22_back_narrow.png")
	# 鼠标滚轮切三档：真发滚轮事件，每档截一张（航行、船舱各一张）
	for i in 3:
		await _wheel(MOUSE_BUTTON_WHEEL_UP if i > 0 else MOUSE_BUTTON_WHEEL_DOWN, 3)
		for vw in ["voyage", "cabin"]:
			hud.show_view(vw)
			await _wait(0.8)
			print("SCALE %d win=%s view=%dx%d" % [desk.scale, get_window().size, Game.view_w, Game.view_h])
			await _shot("30_scale%d_%s.png" % [desk.scale, vw])
	# 设置页：真点右下「设置」→ 切置顶/变淡/窗口档 → 重置存档只点一下（变成确认态）→ 关面板撤销
	hud.show_view("cabin")
	await _wait(0.3)
	var set_btn: Button = null
	for b in hud.bottom.get_children():
		if b is Button and b.text == "设置":
			set_btn = b
	await _click(set_btn.get_global_rect().get_center())
	await _wait(0.4)
	var sp = hud.panels["settings"]
	print("SETTINGS open panel=%s scale=%d on_top=%s fade=%s size_disabled=%s auto_disabled=%s" % [hud.cur_panel, desk.scale, desk.on_top, desk.fade,
		sp.size_btns.map(func(b): return b.disabled), sp.auto_btns[0].disabled])
	await _shot("40_settings.png")
	await _click(sp.top_btns[1].get_global_rect().get_center())
	await _wait(0.2)
	await _click(sp.fade_btns[0].get_global_rect().get_center())
	await _wait(0.2)
	await _click(sp.size_btns[-1].get_global_rect().get_center())
	await _wait(0.6)
	print("SETTINGS set on_top=%s fade=%s scale=%d win=%s" % [desk.on_top, desk.fade, desk.scale, get_window().size])
	await _click(sp.reset_btn.get_global_rect().get_center())
	await _wait(0.2)
	print("SETTINGS reset_armed btn=%s animals=%d" % [sp.reset_btn.text, Game.animals.size()])
	await _shot("41_settings_armed.png")
	hud.open_panel("")
	await _wait(0.1)
	hud.open_panel("settings")
	await _wait(0.2)
	print("SETTINGS reopen btn=%s" % sp.reset_btn.text)
	hud.open_panel("")
	print("AUTOTEST_DONE coins=%d cap=%d/%d animals=%d floor_coins=%d" % [Game.coins, Game.used_capacity(0), Game.cabin_cap(0), Game.animals.size(), Game.cabin()["coins"].size()])
	get_tree().quit()
