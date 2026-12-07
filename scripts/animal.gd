extends Node2D
## 船舱里的一只动物。原点在脚底中心。数据记录 e 与 Game.animals 里是同一个字典。
## 动作：待机/走路/去吃饭/吃饭/睡觉/生病/离开。
## 走路有帧图集的播帧（assets/kit/walk），没有的用静态图每步上下 1 格代替；吃饭、睡觉暂用静态图代替（草图）。

enum S { IDLE, WALK, TO_FOOD, EAT, SLEEP, SICK, LEAVE }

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
var pos_f := Vector2.ZERO
var anim_t := 0.0
var hop_t := -1.0
var _fade_in := 0.0
var rush := 1.0
var moving_left := true
var walk: Dictionary = {}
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
	speed = data["speed"] * randf_range(0.85, 1.15)
	face_left = data["face"] == "left"
	swim = data["move"] == "swim"
	walk = AnimalDB.walk(e["id"])


func _ready() -> void:
	spr = Sprite2D.new()
	spr.centered = false
	add_child(spr)
	_show_static()
	anim_t = randf() * 2.0


# ---------------- 外部调用 ----------------
func place_random() -> void:
	pos_f = cabin.random_floor_point(w / 2)
	position = pos_f.round()
	moving_left = randf() < 0.5
	_decide()


func enter_from_door() -> void:
	pos_f = Vector2(cabin.DOOR_X, randi_range(cabin.FLOOR_TOP, cabin.FLOOR_BOT))
	position = pos_f.round()
	modulate.a = 0.0
	_fade_in = 0.4
	cabin.spawn_fx("sparkle", pos_f + Vector2(0, -h / 2))
	rush = 4.0
	_walk_to(cabin.random_floor_point(w / 2), S.WALK)


func leave() -> void:
	rush = 3.0
	bowl = null
	_walk_to(Vector2(cabin.DOOR_X, pos_f.y), S.LEAVE)


func pet() -> void:
	hop_t = 0.0
	cabin.spawn_fx("heart", pos_f + Vector2(0, -h - 4))


## 舱里放了新食盆：饿的、醒着的马上过去
func notice_food() -> void:
	if state in [S.IDLE, S.WALK] and not e["sick"] and float(e["full"]) < 80.0:
		_decide()


func head_pos() -> Vector2:
	return pos_f + Vector2(0, -h + spr.position.y)


func hit_test(p: Vector2) -> bool:
	var px := int(floor(p.x - position.x + w / 2))
	var py := int(floor(p.y - position.y - spr.position.y + h))
	if spr.flip_h and not spr.region_enabled:
		px = w - 1 - px
	elif spr.region_enabled and moving_left != face_left:
		px = w - 1 - px
	return AnimalDB.opaque_at(e["id"], px, py)


# ---------------- 状态 ----------------
func _decide() -> void:
	bowl = null
	if e["sick"]:
		state = S.SICK
		timer = 2.0
		_show_static()
		return
	if Game.is_night() and randf() < 0.85:
		state = S.SLEEP
		timer = randf_range(20.0, 60.0)
		_show_static()
		return
	if float(e["full"]) < 80.0:
		var b = _find_bowl()
		if b != null:
			bowl = b
			var side := -1.0 if pos_f.x < float(b["x"]) else 1.0
			var t := Vector2(float(b["x"]) + side * (w / 2 + 3), float(b["y"]) + randi_range(-1, 1))
			t.x = clamp(t.x, cabin.X_MIN + w / 2, cabin.X_MAX - w / 2)
			rush = 1.6
			_walk_to(t, S.TO_FOOD)
			return
	state = S.IDLE
	timer = randf_range(1.5, 5.0)
	_show_static()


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
	state = st
	target = t
	moving_left = t.x < pos_f.x


func _wander() -> void:
	if randf() < 0.7:
		var dx := randf_range(40.0, 260.0) * (-1.0 if randf() < 0.5 else 1.0)
		var t: Vector2 = cabin.random_floor_point(w / 2)
		t.x = clamp(pos_f.x + dx, cabin.X_MIN + w / 2, cabin.X_MAX - w / 2)
		_walk_to(t, S.WALK)
	else:
		moving_left = randf() < 0.5
		_decide()


# ---------------- 画面 ----------------
func _show_static() -> void:
	if spr == null:
		return
	spr.texture = AnimalDB.tex(e["id"])
	spr.region_enabled = false
	spr.offset = Vector2(-(w / 2), -h)
	spr.flip_h = moving_left != face_left


func _show_walk(t: float) -> void:
	var frames: Array = walk["frames"]
	var i := int(t * float(walk["fps"])) % frames.size()
	var r: Rect2 = frames[i][0]
	var off: Vector2 = (frames[i][1] - walk["anchor"]).round()
	spr.texture = walk["tex"]
	spr.region_enabled = true
	spr.region_rect = r
	# 走路帧都是朝左画的
	if moving_left:
		spr.flip_h = false
		spr.offset = off
	else:
		spr.flip_h = true
		spr.offset = Vector2(-off.x - r.size.x, off.y)


func _process(delta: float) -> void:
	anim_t += delta
	if _fade_in > 0.0:
		_fade_in = max(0.0, _fade_in - delta)
		modulate.a = 1.0 - _fade_in / 0.4
	var bob := 0
	match state:
		S.IDLE:
			timer -= delta
			bob = -1 if fmod(anim_t, 1.8) < 0.9 else 0
			if e["sick"]:
				_decide()
			elif timer <= 0.0:
				_wander()
		S.SICK:
			bob = 1
			timer -= delta
			if not e["sick"]:
				cabin.spawn_fx("sparkle", head_pos())
				_decide()
		S.SLEEP:
			timer -= delta
			_zzz_t -= delta
			if _zzz_t <= 0.0:
				_zzz_t = 1.8
				cabin.spawn_fx("zzz", pos_f + Vector2(w / 3 * (-1 if moving_left else 1), -h + 4))
			if timer <= 0.0 or not Game.is_night() or e["sick"]:
				_decide()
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
					if walk.is_empty() or swim:
						_show_static()
						var step_len := 0.32 * 16.0 / (speed * rush)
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
