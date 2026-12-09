extends Node2D
## 船舱里的一只动物。原点在脚底中心。数据记录 e 与 Game.animals 里是同一个字典。
## 动作：待机/走路/去吃饭/吃饭/睡觉/生病/离开。
## 走路播帧图集（assets/kit/walk，57 种都有；水里游的同样播帧，另加上下浮动），缺图集的用静态图每步上下 1 格代替；吃饭暂用静态图代替（草图）。
## 待机动作（assets/kit/idle）：站着时随机做小动作、招牌行为，或换成休息姿势歇一会儿；夜里睡觉用休息姿势。没有素材的照旧用静态图。
## 撒娇动作（assets/kit/cute/<id>）：被点到、被摸到时立即播一遍，原来在做的事（走路、吃饭、发呆）先停住，播完接着做；
##   正在播时再点只冒爱心不重播；睡着、生病时或没有素材的，照旧原地小跳一下。
## 静态图和走路帧按贴图原大显示（AnimalDB.ART_SCALE），占地是逻辑尺寸 w×h。

enum S { IDLE, WALK, TO_FOOD, EAT, SLEEP, SICK, LEAVE, CUTE }   # CUTE 只在 _process 里当“停住”用，state 不会等于它

const Items := preload("res://scripts/items.gd")
const ICON_PLUS := preload("res://assets/kit/icons/plus.png")

var e: Dictionary
var uid: int
var data: Dictionary
var cabin
var spr: Sprite2D
var state: S = S.IDLE
var target := Vector2.ZERO
var timer := 0.0
var speed := 16.0
var face_left := true
var swim := false
var w := 0
var h := 0
var tw := 0
var th := 0
var pos_f := Vector2.ZERO
var anim_t := 0.0
var hop_t := -1.0
var _fade_in := 0.0
var rush := 1.0
var moving_left := true
var walk: Dictionary = {}
var idle: Dictionary = {}
var act: Dictionary = {}   # 正在播的待机动作，空 = 没在播
var act_t := 0.0
var act_phase := 0        # 0 正放 1 保持休息姿势 2 倒放回站姿
var act_hold := 0.0
var act_i := 0
var cute: Dictionary = {}  # 撒娇动作图集，空 = 没有素材
var cute_t := -1.0        # 撒娇播到第几秒，负数 = 没在播
var shown: Dictionary = {} # 此刻画的是哪个图集的哪一帧（点击判定用），空 = 静态图
var shown_i := 0
var bowl = null          # 正在去吃/正在吃的食盆
var _zzz_t := 0.0
var _crumb_t := 0.0


func setup(_e: Dictionary, _cabin) -> void:
	e = _e
	uid = int(e["uid"])
	data = AnimalDB.by_id[e["id"]]
	cabin = _cabin
	w = data["w"]
	h = data["h"]
	tw = data["tw"]
	th = data["th"]
	speed = data["speed"] * randf_range(0.85, 1.15)
	face_left = data["face"] == "left"
	swim = data["move"] == "swim"
	walk = AnimalDB.walk(e["id"])
	idle = AnimalDB.idle(e["id"])
	cute = AnimalDB.cute(e["id"])


func _ready() -> void:
	spr = Sprite2D.new()
	spr.centered = false
	add_child(spr)
	_show_static()
	anim_t = randf() * 2.0


# ---------------- 外部调用 ----------------
func place_random() -> void:
	pos_f = cabin.random_floor_point(w / 2)
	pos_f.y = maxf(pos_f.y, _top_y())
	position = pos_f.round()
	moving_left = randf() < 0.5
	_decide()


func enter_from_door() -> void:
	pos_f = Vector2(cabin.door_x, randi_range(int(_top_y()), cabin.FLOOR_BOT))
	position = pos_f.round()
	modulate.a = 0.0
	_fade_in = 0.4
	cabin.spawn_fx("sparkle", pos_f + Vector2(0, -h / 2))
	rush = 4.0
	_walk_to(cabin.random_floor_point(w / 2), S.WALK)


func leave() -> void:
	rush = 3.0
	bowl = null
	_walk_to(Vector2(cabin.door_x, pos_f.y), S.LEAVE)


func pet() -> void:
	cabin.spawn_fx("heart", pos_f + Vector2(0, -h - 4))
	if cute.is_empty() or state in [S.SLEEP, S.SICK, S.LEAVE]:
		hop_t = 0.0
	elif cute_t < 0.0:
		act = {}          # 正在做的待机动作直接收掉，撒娇从站姿开始
		cute_t = 0.0
		_show_frame(cute, 0)


## 房间变窄了：站在新右墙外面的挪回来；正往门口走的改走新门的位置
func fit_room() -> void:
	if state == S.LEAVE:
		target.x = cabin.door_x
		return
	var lim: float = cabin.x_max - w / 2
	pos_f.x = minf(pos_f.x, lim)
	target.x = minf(target.x, lim)


## 舱里放了新食盆：饿的、醒着的马上过去
func notice_food() -> void:
	if state in [S.IDLE, S.WALK] and not e["sick"] and float(e["full"]) < 80.0:
		_decide()


func head_pos() -> Vector2:
	return pos_f + Vector2(0, -h + spr.position.y)


## 点中的是不是此刻画出来的那一帧的不透明像素（走路、待机、撒娇时按当前帧算，不按静态图）
func hit_test(p: Vector2) -> bool:
	var k := 1.0 / AnimalDB.ART_SCALE
	var lx := int(floor((p.x - position.x) * k))
	var ly := int(floor((p.y - position.y - spr.position.y) * k))
	if shown.is_empty():
		var px := lx + tw / 2
		if moving_left != face_left:
			px = tw - 1 - px
		return AnimalDB.opaque_at(e["id"], px, ly + th)
	var r: Rect2 = shown["frames"][shown_i][0]
	var fx := lx - int(spr.offset.x)
	if spr.flip_h:
		fx = int(r.size.x) - 1 - fx
	return AnimalDB.frame_opaque_at(shown, shown_i, fx, ly - int(spr.offset.y))


# ---------------- 状态 ----------------
func _decide() -> void:
	bowl = null
	act = {}
	if e["sick"]:
		state = S.SICK
		timer = 2.0
		_show_static()
		return
	if Game.is_night() and randf() < 0.85:
		state = S.SLEEP
		timer = randf_range(20.0, 60.0)
		_show_static()
		if idle.has("jing"):
			_start_act("jing", 1e9)
		return
	if float(e["full"]) < 80.0:
		var b = _find_bowl()
		if b != null:
			bowl = b
			var side := -1.0 if pos_f.x < float(b["x"]) else 1.0
			var t := Vector2(float(b["x"]) + side * (w / 2 + 3), float(b["y"]) + randi_range(-1, 1))
			t.x = clamp(t.x, cabin.X_MIN + w / 2, cabin.x_max - w / 2)
			rush = 1.6
			_walk_to(t, S.TO_FOOD)
			return
	state = S.IDLE
	timer = randf_range(1.5, 5.0)
	_show_static()
	_pick_idle_act()


func _find_bowl():
	var best = null
	var bd := 1e9
	for b in Game.cabin()["bowls"]:
		if float(b["left"]) > 0.0 and Items.can_eat(e["id"], b["food"]):
			var d: float = abs(float(b["x"]) - pos_f.x)
			if d < bd:
				bd = d
				best = b
	return best


func _walk_to(t: Vector2, st: S) -> void:
	act = {}
	state = st
	target = Vector2(t.x, maxf(t.y, _top_y()))
	moving_left = t.x < pos_f.x


## 脚底最靠里能站到哪：个子高的不能站太靠墙，否则头顶出画面
func _top_y() -> float:
	return clampf(float(h + 6), float(cabin.FLOOR_TOP), float(cabin.FLOOR_BOT))


func _wander() -> void:
	if randf() < 0.7:
		var dx := randf_range(40.0, 260.0) * (-1.0 if randf() < 0.5 else 1.0)
		var t: Vector2 = cabin.random_floor_point(w / 2)
		t.x = clamp(pos_f.x + dx, cabin.X_MIN + w / 2, cabin.x_max - w / 2)
		_walk_to(t, S.WALK)
	else:
		moving_left = randf() < 0.5
		_decide()


# ---------------- 画面 ----------------
func _show_static() -> void:
	if spr == null:
		return
	shown = {}
	spr.texture = AnimalDB.tex(e["id"])
	spr.region_enabled = false
	spr.scale = Vector2.ONE * AnimalDB.ART_SCALE
	spr.offset = Vector2(-(tw / 2), -th)
	spr.flip_h = moving_left != face_left


func _show_walk(t: float) -> void:
	_show_frame(walk, int(t * float(walk["fps"])) % (walk["frames"] as Array).size())


## 图集里的一帧。帧都是朝左画的，朝右时水平翻转。
func _show_frame(a: Dictionary, i: int) -> void:
	var r: Rect2 = a["frames"][i][0]
	var off: Vector2 = (a["frames"][i][1] - a["anchor"]).round()
	shown = a
	shown_i = i
	spr.texture = a["tex"]
	spr.region_enabled = true
	spr.scale = Vector2.ONE * AnimalDB.ART_SCALE
	spr.region_rect = r
	if moving_left:
		spr.flip_h = false
		spr.offset = off
	else:
		spr.flip_h = true
		spr.offset = Vector2(-off.x - r.size.x, off.y)


# ---------------- 待机动作 ----------------
## 站着发呆时：四成做个小动作或招牌行为，两成换成休息姿势歇 6～14 秒，其余就站着
func _pick_idle_act() -> void:
	var r := randf()
	if r < 0.2 and idle.has("jing"):
		_start_act("jing", randf_range(6.0, 14.0))
	elif r < 0.6:
		var pool: Array[String] = []
		if idle.has("dong"):
			pool.append_array(["dong", "dong"])
		if idle.has("te"):
			pool.append("te")
		if not pool.is_empty():
			_start_act(pool.pick_random(), 0.0)


func _start_act(k: String, hold: float) -> void:
	act = idle[k]
	act_t = 0.0
	act_phase = 0
	act_hold = hold
	act_i = 0


## 休息姿势的最后一帧进入段；一次性动作就是最后一帧
func _act_top() -> int:
	return int(act["enter"]) if act["kind"] == "rest" else (act["frames"] as Array).size() - 1


## 让正在播的动作倒放回站姿（休息够了、天亮了）
func _act_exit() -> void:
	if act.is_empty() or act_phase == 2:
		return
	act_t = float(_act_top() - mini(act_i, _act_top())) / float(act["fps"])
	act_phase = 2


func _end_act() -> void:
	act = {}
	_show_static()
	if state == S.SLEEP:
		_decide()


func _tick_act(delta: float) -> void:
	var n: int = (act["frames"] as Array).size()
	var fps: float = act["fps"]
	var top := _act_top()
	act_t += delta
	match act_phase:
		0:
			act_i = int(act_t * fps)
			if act_i >= top:
				act_i = top
				if act["kind"] == "once":
					_end_act()
					return
				act_phase = 1 if act["kind"] == "rest" else 2
				act_t = 0.0
		1:
			# 保持段来回慢放，看起来在呼吸
			var span := n - 1 - top
			if span > 0:
				var p := int(act_t * 4.0) % (span * 2)
				act_i = top + (p if p <= span else span * 2 - p)
			act_hold -= delta
			if act_hold <= 0.0:
				act_i = top
				act_phase = 2
				act_t = 0.0
		2:
			act_i = top - int(act_t * fps)
			if act_i <= 0:
				_end_act()
				return
	_show_frame(act, act_i)


# ---------------- 撒娇 ----------------
## 播一遍撒娇帧；播完回静态图，下一帧起原来的状态接着走
func _tick_cute(delta: float) -> void:
	cute_t += delta
	var i := int(cute_t * float(cute["fps"]))
	if i >= (cute["frames"] as Array).size():
		cute_t = -1.0
		_show_static()
	else:
		_show_frame(cute, i)


func _process(delta: float) -> void:
	anim_t += delta
	if _fade_in > 0.0:
		_fade_in = max(0.0, _fade_in - delta)
		modulate.a = 1.0 - _fade_in / 0.4
	var bob := 0
	if cute_t >= 0.0:
		_tick_cute(delta)
	match (S.CUTE if cute_t >= 0.0 else state):   # 撒娇时原状态整个停住：不走、不计时、不换图
		S.IDLE:
			if act.is_empty():
				timer -= delta
				bob = -1 if fmod(anim_t, 1.8) < 0.9 else 0
			else:
				_tick_act(delta)
			if e["sick"]:
				_decide()
			elif act.is_empty() and timer <= 0.0:
				_wander()
		S.SICK:
			bob = 1
			timer -= delta
			if not e["sick"]:
				cabin.spawn_fx("sparkle", head_pos())
				_decide()
		S.SLEEP:
			timer -= delta
			if not act.is_empty():
				_tick_act(delta)   # 倒放完会自己 _decide()
			if state == S.SLEEP:
				_zzz_t -= delta
				if _zzz_t <= 0.0 and (act.is_empty() or act_phase == 1):
					_zzz_t = 1.8
					cabin.spawn_fx("zzz", pos_f + Vector2(w / 3 * (-1 if moving_left else 1), -h + 4))
				if timer <= 0.0 or not Game.is_night() or e["sick"]:
					if act.is_empty() or e["sick"]:
						_decide()
					else:
						_act_exit()
		S.EAT:
			timer -= delta
			bob = 1 if fmod(anim_t, 0.5) < 0.25 else 0
			_crumb_t -= delta
			if _crumb_t <= 0.0:
				_crumb_t = 0.6
				cabin.spawn_fx("crumb", Vector2(float(bowl["x"]), float(bowl["y"]) - 4) if bowl else pos_f)
			if bowl == null or not Game.cabin()["bowls"].has(bowl):
				_decide()
			elif timer <= 0.0:
				var got: float = Game.eat_from(e, bowl)
				if got > 0.0 and float(Items.FOODS[bowl["food"]]["mood"]) > 0.0:
					pet()
				cabin.refresh_bowls()
				_decide()
		S.WALK, S.TO_FOOD, S.LEAVE:
			if state == S.TO_FOOD and (bowl == null or not Game.cabin()["bowls"].has(bowl)):
				rush = 1.0
				_decide()
			else:
				var d := target - pos_f
				var step := speed * rush * delta
				if d.length() <= step:
					pos_f = target
					if state == S.LEAVE:
						cabin.spawn_fx("sparkle", pos_f + Vector2(0, -h / 2))
						queue_free()
						return
					rush = 1.0
					if state == S.TO_FOOD:
						state = S.EAT
						timer = 3.0
						moving_left = float(bowl["x"]) < pos_f.x
						_show_static()
					else:
						_decide()
				else:
					pos_f += d.normalized() * step
					moving_left = d.x < 0.0
					if walk.is_empty():
						_show_static()
						var step_len := 0.32 * 16.0 * AnimalDB.SPEED_SCALE / (speed * rush)
						bob = -1 if fmod(anim_t, step_len) < step_len * 0.5 else 0
					else:
						_show_walk(anim_t * clampf(rush, 1.0, 2.0))
				if state == S.LEAVE:
					modulate.a = clamp(abs(target.x - pos_f.x) / 24.0, 0.0, 1.0)
	if swim:
		bob = int(round(sin(anim_t * 2.2) * 2.0)) - 8
	if hop_t >= 0.0:
		hop_t += delta
		var k := hop_t / 0.35
		if k >= 1.0:
			hop_t = -1.0
		else:
			bob += -int(round(sin(k * PI) * 5.0))
	position = pos_f.round()
	spr.position = Vector2(0, bob)
	if state == S.SLEEP:
		spr.self_modulate = Color(0.78, 0.8, 0.95)
	elif e["sick"]:
		spr.self_modulate = Color(0.85, 0.95, 0.8)
	else:
		spr.self_modulate = Color.WHITE
	e["x"] = int(position.x)
	e["y"] = int(position.y)
	queue_redraw()


func _draw() -> void:
	# 脚下影子：三行像素椭圆
	var sw := maxi(6, int(w * 0.55))
	var c := Color(0, 0, 0, 0.22)
	draw_rect(Rect2(-sw / 2, -1, sw, 2), c)
	draw_rect(Rect2(-sw / 2 + 2, 1, sw - 4, 1), c)
	if swim:
		var r := int(max(w, h) * 0.62)
		var cy := spr.position.y - h / 2
		draw_arc(Vector2(0, cy), r, 0, TAU, 48, Color(0.75, 0.92, 1.0, 0.85), 1.0, false)
		draw_circle(Vector2(0, cy), r, Color(0.6, 0.85, 1.0, 0.12))
		draw_rect(Rect2(-r * 0.55, cy - r * 0.6, 3, 2), Color(1, 1, 1, 0.9))
	var top := spr.position.y - h
	if e["sick"]:
		draw_texture(ICON_PLUS, Vector2(-7, top - 16), Color(1.0, 0.45, 0.45))
