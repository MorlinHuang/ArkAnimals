extends Node
## 存档与模拟（自动加载名 Game）。
## 动物 = 一条记录 {uid,id,name,stars,cabin(-1=仓库),full,mood,sick,stored,pets[],poop_t,x,y}
## 舱室 = {name,open,cap_lv,bg,floor,decor[{did,id,x,y,flip}],poops[{x,y}],bowls[{food,x,y,left}],coins[{x,y,v,uid,n}]}
## 每秒结算一次：饱腹下降、心情趋向目标值、产金（攒够一枚就从动物身上掉到地板，点了才进账）、到点拉便便、按概率生病、航行前进。
## 只有放在船舱里的动物产金；stored = 还没攒够一枚的零头。

const Items := preload("res://scripts/items.gd")

signal coins_changed
signal cabin_changed        # 当前舱的内容变了（动物进出、装饰、背景、便便、食盆）
signal cabins_changed       # 舱室列表变了（解锁、改名、扩容）
signal animals_changed      # 动物记录变了（领养、放入、收回、改名）
signal inventory_changed    # 食物、装饰库存、已购背景地面变了
signal poop_added(cabin_idx: int, p: Dictionary)
signal coin_dropped(cabin_idx: int, c: Dictionary, fresh: bool)   # fresh=false 表示并进了已有的一堆
signal view_resized         # 窗口宽高变了（view_w / screen_w / view_h 已更新）
signal voyage_changed       # 航程、升级等级变了
signal sea_changed          # 换了海域（世界海图上起航）
signal voyage_arrived(sea: String, cabin_idx: int, reward: Dictionary)   # 到达新航区；cabin_idx=顺带免费解锁的舱（-1 没有）；reward={coins, animal(动物记录或空字典)}

var save_path := "user://save.json"
const VIEW_H := 290           # 画面逻辑高度（三档窗口 = 这张画面整倍放大 1/2/3 倍）
var view_w := 960             # 房间（世界）逻辑宽度 = 最小倍数时一屏的宽度；放大后只看到其中一段（main.gd 维护）
var screen_w := 960           # 此刻窗口里看得到的逻辑宽度，界面按它贴边；最小 960（main.gd 维护）
var view_h := VIEW_H          # 画面逻辑高度：窗口高出整倍数时多出来的部分（main.gd 维护）
var time_scale := 1.0          # 自测加速用；正式游戏为 1
var force_night := -1          # -1 跟随电脑时间；0 白天；1 夜晚（自测用）

var coins: int = Items.START_COINS
var cur_cabin: int = 0
var cabins: Array = []
var animals: Array = []
var food: Dictionary = {}
var food_unlocked: Dictionary = {}
var cur_food := "carrot"
var owned_bg: Array = [0]
var owned_floor: Array = [0]
var decor_stock: Dictionary = {}
var registered: Dictionary = {}
var adopt_count: Dictionary = {}
var test_all_species := false
var test_infinite_coins := false  # 测试用：true 时金币钉在 TEST_COINS，花了不减
const TEST_COINS := 99999999
var voyage: Dictionary = {}   # {leg 第几段航区, dist 本段已航行秒数, eng, radar, luck 升级等级}
var _next_uid: int = 1
var _next_did: int = 1
var _tick := 0.0
var _sick_tick := 0.0
var _save_tick := 0.0
var pos_of: Callable          # 由船舱画面提供：uid -> 动物当前位置（不在画面里的返回 null）


func _ready() -> void:
	load_save()
	if test_infinite_coins:
		coins = TEST_COINS


# ================= 查询 =================
func cabin() -> Dictionary:
	return cabins[cur_cabin]


func cabin_cap(i: int) -> int:
	return Items.CABIN_CAP0 + Items.CABIN_CAP_STEP * int(cabins[i]["cap_lv"])


func used_capacity(i := -1) -> int:
	if i < 0:
		i = cur_cabin
	var s := 0
	for e in animals:
		if int(e["cabin"]) == i:
			s += int(AnimalDB.by_id[e["id"]]["cost"])
	return s


func cabin_animals(i := -1) -> Array:
	if i < 0:
		i = cur_cabin
	return animals.filter(func(e): return int(e["cabin"]) == i)


func can_place(e: Dictionary, i := -1) -> bool:
	if i < 0:
		i = cur_cabin
	if int(e["cabin"]) == i:
		return false
	return cabin_animals(i).size() < Items.CABIN_MAX_ANIMALS and used_capacity(i) + int(AnimalDB.by_id[e["id"]]["cost"]) <= cabin_cap(i)


## 全船（所有舱里的动物）当前每分钟产金
func fleet_rate() -> float:
	var s := 0.0
	for e in animals:
		if int(e["cabin"]) >= 0:
			s += rate_per_min(e)
	return s


func find(uid: int) -> Dictionary:
	for e in animals:
		if int(e["uid"]) == uid:
			return e
	return {}


func rate_per_min(e: Dictionary) -> float:
	var a: Dictionary = AnimalDB.by_id[e["id"]]
	var r: float = Items.BASE_PER_MIN[int(a["tier"])] * Items.STAR_MULT[int(e["stars"])]
	r *= 0.5 + float(e["mood"]) / 100.0
	if float(e["full"]) <= 0.0:
		r *= 0.5
	if e["sick"]:
		r = 0.0
	return r


## 攒够多少掉一枚：约 2 分钟的产量（按心情中等、不饿不病算）
func drop_unit(e: Dictionary) -> int:
	var a: Dictionary = AnimalDB.by_id[e["id"]]
	return maxi(2, int(ceil(Items.BASE_PER_MIN[int(a["tier"])] * Items.STAR_MULT[int(e["stars"])] * Items.COIN_DROP_MINUTES)))


## 这只动物掉在地上还没捡的金币
func floor_coins_of(e: Dictionary) -> int:
	var s := 0
	var uid := int(e["uid"])
	for c in cabins:
		for p in c["coins"]:
			if int(p["uid"]) == uid:
				s += int(p["v"])
	return s


func store_cap(e: Dictionary) -> int:
	var a: Dictionary = AnimalDB.by_id[e["id"]]
	var r: float = Items.BASE_PER_MIN[int(a["tier"])] * Items.STAR_MULT[int(e["stars"])] * 1.5
	return maxi(10, int(r * Items.STORE_MINUTES))


func is_night() -> bool:
	if force_night >= 0:
		return force_night == 1
	var h: int = Time.get_datetime_dict_from_system()["hour"]
	return h >= 23 or h < 7


func adopt_price(id: String) -> int:
	var base: int = Items.ADOPT_PRICE[int(AnimalDB.by_id[id]["tier"])]
	var p := float(base) * pow(1.5, int(adopt_count.get(id, 0)))
	return int(round(p / 10.0)) * 10


func can_adopt(id: String) -> bool:
	return test_all_species or AnimalDB.by_id[id]["continent"] == "萌宠" or registered.has(id)


func cap_price(i := -1) -> int:
	if i < 0:
		i = cur_cabin
	return Items.CABIN_CAP_PRICE0 * int(pow(2, int(cabins[i]["cap_lv"])))


## 心情目标值：基础 60，按喜好的背景/地面/装饰、同类作伴、便便、饥饿、生病加减
func mood_target(e: Dictionary) -> float:
	var i := int(e["cabin"])
	if i < 0:
		return float(e["mood"])
	var c: Dictionary = cabins[i]
	var a: Dictionary = AnimalDB.by_id[e["id"]]
	var t := 60.0
	if Items.env_liked(Items.BGS[int(c["bg"])], a["continent"]):
		t += 15.0
	if Items.env_liked(Items.FLOORS[int(c["floor"])], a["continent"]):
		t += 10.0
	var lk := Items.like(e["id"])
	var ht := Items.hate(e["id"])
	var has_like := false
	var has_hate := false
	for d in c["decor"]:
		has_like = has_like or d["id"] == lk
		has_hate = has_hate or d["id"] == ht
	if has_like:
		t += 20.0
	if has_hate:
		t -= 20.0
	for o in animals:
		if o != e and int(o["cabin"]) == i and o["id"] == e["id"]:
			t += 10.0
			break
	t -= minf(10.0, 2.0 * c["poops"].size())
	if float(e["full"]) < 20.0:
		t -= 20.0
	if e["sick"]:
		t -= 20.0
	return clampf(t, 0.0, 100.0)


## 关窗口（任务栏右键关闭、Alt+F4）时也存一次，不丢最后不到 30 秒的进度
func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		save()


# ================= 每秒结算 =================
func _process(delta: float) -> void:
	_tick += delta * time_scale
	_save_tick += delta
	while _tick >= 1.0:
		_tick -= 1.0
		_step(1.0)
	if _save_tick >= 30.0:
		_save_tick = 0.0
		save()


func _step(dt: float) -> void:
	_sail(dt)
	_sick_tick += dt
	var check_sick := _sick_tick >= 60.0
	if check_sick:
		_sick_tick = 0.0
	for e in animals:
		var i := int(e["cabin"])
		if i < 0:
			continue
		e["full"] = maxf(0.0, float(e["full"]) - Items.HUNGER_PER_HOUR * dt / 3600.0)
		var tgt := mood_target(e)
		var m := float(e["mood"])
		var step := Items.MOOD_DRIFT_PER_MIN * dt / 60.0
		e["mood"] = m + clampf(tgt - m, -step, step)
		_produce(e, rate_per_min(e) * dt / 60.0)
		e["poop_t"] = float(e["poop_t"]) - dt
		if float(e["poop_t"]) <= 0.0:
			e["poop_t"] = randf_range(Items.POOP_MIN_S, Items.POOP_MAX_S)
			_poop(e)
		if check_sick and not e["sick"]:
			var p := 0.0
			if float(e["full"]) < 10.0:
				p += Items.SICK_HUNGRY_PER_MIN
			if cabins[i]["poops"].size() >= Items.SICK_DIRTY_POOPS:
				p += Items.SICK_DIRTY_PER_MIN
			if randf() < p:
				e["sick"] = true
				if i == cur_cabin:
					cabin_changed.emit()


## 产金：零头攒够一枚就掉到地上；地上没捡的到上限就停产
func _produce(e: Dictionary, amount: float) -> void:
	var room := float(store_cap(e) - floor_coins_of(e))
	var s := minf(float(e["stored"]) + amount, maxf(room, 0.0))
	var unit := drop_unit(e)
	while s >= float(unit):
		s -= float(unit)
		_drop_coin(e, unit)
	e["stored"] = s


func _drop_coin(e: Dictionary, v: int) -> void:
	var i := int(e["cabin"])
	var c: Dictionary = cabins[i]
	var uid := int(e["uid"])
	var mine: Array = c["coins"].filter(func(p): return int(p["uid"]) == uid)
	if mine.size() >= Items.COIN_PILES_PER_ANIMAL:
		var p: Dictionary = mine[randi() % mine.size()]
		p["v"] = int(p["v"]) + v
		p["n"] = mini(3, int(p["n"]) + 1)
		coin_dropped.emit(i, p, false)
		return
	var pos = null
	if i == cur_cabin and pos_of.is_valid():
		pos = pos_of.call(uid)
	if pos == null:
		pos = Vector2(randi_range(40, 860), randi_range(Items.FLOOR_TOP, Items.FLOOR_BOT))
	var p := {"x": clampi(int(pos.x) + randi_range(-6, 6), 8, view_w - 8), "y": clampi(int(pos.y) + randi_range(0, 2), Items.FLOOR_TOP, Items.FLOOR_BOT),
		"v": v, "uid": uid, "n": 1}
	c["coins"].append(p)
	coin_dropped.emit(i, p, true)


func pick_coin(p: Dictionary) -> int:
	cabin()["coins"].erase(p)
	var v := int(p["v"])
	gain(v)
	return v


func _poop(e: Dictionary) -> void:
	var i := int(e["cabin"])
	var c: Dictionary = cabins[i]
	if c["poops"].size() >= Items.POOP_MAX_PER_CABIN:
		return
	var pos = null
	if i == cur_cabin and pos_of.is_valid():
		pos = pos_of.call(int(e["uid"]))
	if pos == null:
		pos = Vector2(randi_range(40, 860), randi_range(Items.FLOOR_TOP, Items.FLOOR_BOT))
	var p := {"x": int(pos.x) + randi_range(-6, 6), "y": int(pos.y)}
	c["poops"].append(p)
	poop_added.emit(i, p)


# ================= 操作 =================
func spend(n: int) -> bool:
	if test_infinite_coins:
		coins = TEST_COINS
		coins_changed.emit()
		return true
	if coins < n:
		return false
	coins -= n
	coins_changed.emit()
	return true


func gain(n: int) -> void:
	coins = TEST_COINS if test_infinite_coins else coins + n
	coins_changed.emit()


func pet(e: Dictionary) -> bool:
	var now := Time.get_unix_time_from_system()
	var recent: Array = e["pets"].filter(func(t): return now - float(t) < 600.0)
	if recent.size() >= Items.PET_MAX_PER_10MIN:
		e["pets"] = recent
		return false
	recent.append(now)
	e["pets"] = recent
	e["mood"] = minf(100.0, float(e["mood"]) + Items.PET_MOOD)
	return true


func make_animal(id: String, stars: int) -> Dictionary:
	var e := {"uid": _next_uid, "id": id, "name": AnimalDB.by_id[id]["name"], "stars": stars, "cabin": -1,
		"full": 80.0, "mood": 60.0, "sick": false, "stored": 0.0, "pets": [],
		"poop_t": randf_range(Items.POOP_MIN_S, Items.POOP_MAX_S)}
	_next_uid += 1
	animals.append(e)
	registered[id] = true
	return e


func adopt(id: String) -> Dictionary:
	if not can_adopt(id) or not spend(adopt_price(id)):
		return {}
	adopt_count[id] = int(adopt_count.get(id, 0)) + 1
	var e := make_animal(id, Items.roll_stars())
	animals_changed.emit()
	save()
	return e


func place(e: Dictionary, i := -1) -> bool:
	if i < 0:
		i = cur_cabin
	if not can_place(e, i):
		return false
	var was := int(e["cabin"])
	e["cabin"] = i
	animals_changed.emit()
	if was == cur_cabin or i == cur_cabin:
		cabin_changed.emit()
	save()
	return true


func recall(e: Dictionary) -> void:
	var was := int(e["cabin"])
	e["cabin"] = -1
	animals_changed.emit()
	if was == cur_cabin:
		cabin_changed.emit()
	save()


func recall_all() -> void:
	for e in animals:
		if int(e["cabin"]) == cur_cabin:
			e["cabin"] = -1
	animals_changed.emit()
	cabin_changed.emit()
	save()


func rename_animal(e: Dictionary, n: String) -> void:
	e["name"] = n.strip_edges().left(6) if n.strip_edges() != "" else AnimalDB.by_id[e["id"]]["name"]
	animals_changed.emit()
	save()


func switch_cabin(i: int) -> void:
	if i == cur_cabin or not cabins[i]["open"]:
		return
	cur_cabin = i
	cabin_changed.emit()
	cabins_changed.emit()
	save()


func unlock_cabin(i: int, free := false) -> bool:
	if cabins[i]["open"] or not (free or spend(Items.CABIN_PRICE[i])):
		return false
	cabins[i]["open"] = true
	cabins_changed.emit()
	save()
	return true


func rename_cabin(i: int, n: String) -> void:
	n = n.strip_edges().left(6)
	if n == "":
		return
	cabins[i]["name"] = n
	cabins_changed.emit()
	save()


func expand_cabin() -> bool:
	var c := cabin()
	if cabin_cap(cur_cabin) >= Items.CABIN_CAP_MAX or not spend(cap_price()):
		return false
	c["cap_lv"] = int(c["cap_lv"]) + 1
	cabins_changed.emit()
	cabin_changed.emit()
	save()
	return true


func remove_poop(p: Dictionary) -> int:
	cabin()["poops"].erase(p)
	var n := randi_range(1, 5)
	gain(n)
	return n


# ---- 食物 ----
func buy_food(fid: String, n: int) -> bool:
	if not food_unlocked.has(fid) or not spend(int(Items.FOODS[fid]["price"]) * n):
		return false
	food[fid] = int(food.get(fid, 0)) + n
	inventory_changed.emit()
	save()
	return true


func unlock_food(fid: String) -> bool:
	if food_unlocked.has(fid) or not spend(int(Items.FOODS[fid]["unlock"])):
		return false
	food_unlocked[fid] = true
	inventory_changed.emit()
	save()
	return true


func set_cur_food(fid: String) -> void:
	cur_food = fid
	inventory_changed.emit()


func drop_bowl(pos: Vector2) -> Dictionary:
	if cur_food == "medicine" or int(food.get(cur_food, 0)) <= 0:
		return {}
	food[cur_food] = int(food[cur_food]) - 1
	var b := {"food": cur_food, "x": int(pos.x), "y": int(pos.y), "left": float(Items.FOODS[cur_food]["fill"])}
	cabin()["bowls"].append(b)
	inventory_changed.emit()
	cabin_changed.emit()
	return b


## 动物吃一口：返回吃到的量
func eat_from(e: Dictionary, b: Dictionary) -> float:
	var take := minf(100.0 - float(e["full"]), float(b["left"]))
	if take <= 0.0:
		return 0.0
	e["full"] = float(e["full"]) + take
	b["left"] = float(b["left"]) - take
	e["mood"] = minf(100.0, float(e["mood"]) + float(Items.FOODS[b["food"]]["mood"]))
	if float(b["left"]) <= 0.01:
		cabin()["bowls"].erase(b)
		cabin_changed.emit()
	return take


func cure(e: Dictionary) -> bool:
	if not e["sick"] or int(food.get("medicine", 0)) <= 0:
		return false
	food["medicine"] = int(food["medicine"]) - 1
	e["sick"] = false
	inventory_changed.emit()
	cabin_changed.emit()
	save()
	return true


# ---- 生态环境 ----
func buy_bg(k: int) -> bool:
	if k in owned_bg or not spend(int(Items.BGS[k]["price"])):
		return false
	owned_bg.append(k)
	inventory_changed.emit()
	return true


func buy_floor(k: int) -> bool:
	if k in owned_floor or not spend(int(Items.FLOORS[k]["price"])):
		return false
	owned_floor.append(k)
	inventory_changed.emit()
	return true


func use_bg(k: int) -> void:
	if k in owned_bg:
		cabin()["bg"] = k
		cabin_changed.emit()
		save()


func use_floor(k: int) -> void:
	if k in owned_floor:
		cabin()["floor"] = k
		cabin_changed.emit()
		save()


func buy_decor(id: String) -> bool:
	if not spend(int(Items.DECORS[id]["price"])):
		return false
	decor_stock[id] = int(decor_stock.get(id, 0)) + 1
	inventory_changed.emit()
	return true


func place_decor(id: String, pos: Vector2) -> Dictionary:
	if int(decor_stock.get(id, 0)) <= 0:
		return {}
	decor_stock[id] = int(decor_stock[id]) - 1
	var d := {"did": _next_did, "id": id, "x": int(pos.x), "y": int(pos.y), "flip": false}
	_next_did += 1
	cabin()["decor"].append(d)
	inventory_changed.emit()
	cabin_changed.emit()
	save()
	return d


func store_decor(d: Dictionary) -> void:
	cabin()["decor"].erase(d)
	decor_stock[d["id"]] = int(decor_stock.get(d["id"], 0)) + 1
	inventory_changed.emit()
	cabin_changed.emit()
	save()


func decor_moved() -> void:
	save()


# ================= 航行 =================
func cur_sea() -> Dictionary:
	return Items.sea(voyage["sea"])


func sea_name(key := "") -> String:
	return Items.sea(voyage["sea"] if key == "" else key)["name"]


func sea_open(key: String) -> bool:
	return voyage["seas"].has(key)


## 世界海图上点「起航」：没去过的洲先付钱解锁；航程进度照旧累计（换航区不清零）。返回空串=成功，否则是原因
func sail_to(key: String) -> String:
	var s := Items.sea(key)
	if not s["open"]:
		return "%s的航线还在绘制中，敬请期待" % s["name"]
	if key == voyage["sea"]:
		return "已经在%s了" % s["name"]
	if not sea_open(key):
		if not spend(int(s["price"])):
			return "金币不够，前往%s要 %s" % [s["name"], Items.fmt(int(s["price"]))]
		voyage["seas"].append(key)
	voyage["sea"] = key
	sea_changed.emit()
	voyage_changed.emit()
	save()
	return ""


func voyage_progress() -> float:
	return clampf(float(voyage["dist"]) / Items.LEG_SECONDS, 0.0, 1.0)


## 画面卷动用的连续时钟（本段已航行秒数，含不到一秒的零头）
func voyage_time() -> float:
	return float(voyage["dist"]) + _tick


func _sail(dt: float) -> void:
	voyage["dist"] = float(voyage["dist"]) + dt
	while float(voyage["dist"]) >= Items.LEG_SECONDS:
		voyage["dist"] = float(voyage["dist"]) - Items.LEG_SECONDS
		voyage["leg"] = int(voyage["leg"]) + 1
		var gift := -1
		for k in Items.CABIN_BY_VOYAGE.size():
			var ci: int = Items.CABIN_BY_VOYAGE[k]
			if int(voyage["leg"]) >= int(Items.CABIN_GIFT_LEGS[k]) and not cabins[ci]["open"]:
				unlock_cabin(ci, true)
				gift = ci
				break
		voyage_arrived.emit(sea_name(), gift, _arrive_reward())
	voyage_changed.emit()


## 到达奖励：一笔金币（全船几分钟的产金）；每隔几段再送一只当前洲还没登记过的动物，放进仓库
func _arrive_reward() -> Dictionary:
	var bonus := maxi(Items.ARRIVE_BONUS_MIN, int(round(fleet_rate() * Items.ARRIVE_BONUS_MINUTES / 10.0)) * 10)
	gain(bonus)
	var out := {"coins": bonus, "animal": {}}
	if int(voyage["leg"]) % Items.ARRIVE_ANIMAL_EVERY == 0:
		var cont: String = cur_sea()["name"]
		var id := _pick_species(AnimalDB.list.filter(func(a): return a["continent"] == cont and not registered.has(a["id"])))
		if id != "":
			out["animal"] = make_animal(id, Items.roll_stars())
			animals_changed.emit()
	return out


## 按体型权重从一批种类里抽一种（越大的越难抽到）；空表返回空串
func _pick_species(pool: Array) -> String:
	var total := 0.0
	for a in pool:
		total += Items.TIER_WEIGHT[int(a["tier"])]
	var r := randf() * total
	for a in pool:
		r -= Items.TIER_WEIGHT[int(a["tier"])]
		if r <= 0.0:
			return a["id"]
	return "" if pool.is_empty() else pool[-1]["id"]


func upgrade_price(k: String) -> int:
	var p := float(Items.UPGRADES[k]["price0"]) * pow(float(Items.UPGRADES[k]["mul"]), int(voyage[k]) - 1)
	var unit := pow(10.0, floorf(log(p) / log(10.0)) - 1.0)      # 留两位有效数字：39,063 → 39,000
	return int(round(p / unit) * unit)


func upgrade(k: String) -> bool:
	if int(voyage[k]) >= int(Items.UPGRADES[k]["max"]) or not spend(upgrade_price(k)):
		return false
	voyage[k] = int(voyage[k]) + 1
	voyage_changed.emit()
	save()
	return true


## 打捞一个漂浮物：金币（按雷达等级掷品质），按运气概率额外得动物 / 食物 / 装饰。
## 返回 {coins, q, extra:{type:"animal",e,new} / {type:"food",id,n} / {type:"decor",id} / {}}
func salvage(force_extra := false) -> Dictionary:
	var maxq := int(voyage["radar"]) - 1
	var q := 0
	for k in range(maxq, 0, -1):
		if randf() < 0.5 / float(k):
			q = k
			break
	var coins_got := maxi(Items.SALVAGE_MIN, int(round(fleet_rate() * Items.SALVAGE_MINUTES * randf_range(0.7, 1.3))))
	coins_got = int(round(float(coins_got) * Items.QUALITY_MULT[q]))
	gain(coins_got)
	var out := {"coins": coins_got, "q": q, "extra": {}}
	if force_extra or randf() < Items.extra_chance(int(voyage["luck"])):
		var r := randf()
		if r < 0.6:
			var cont: String = cur_sea()["name"]
			var pool: Array = AnimalDB.list.filter(func(a): return a["continent"] == cont)
			if randf() < 0.2:
				pool = AnimalDB.list.filter(func(a): return a["continent"] == "萌宠")
			var id := _pick_species(pool)
			var is_new := not registered.has(id)
			var e := make_animal(id, Items.roll_stars())
			animals_changed.emit()
			out["extra"] = {"type": "animal", "e": e, "new": is_new}
		elif r < 0.85:
			var fids: Array = Items.FOOD_ORDER.filter(func(f): return f != "medicine" and food_unlocked.has(f))
			var fid: String = fids[randi() % fids.size()]
			food[fid] = int(food.get(fid, 0)) + 3
			inventory_changed.emit()
			out["extra"] = {"type": "food", "id": fid, "n": 3}
		else:
			var did: String = Items.BASE_DECORS[randi() % Items.BASE_DECORS.size()]
			decor_stock[did] = int(decor_stock.get(did, 0)) + 1
			inventory_changed.emit()
			out["extra"] = {"type": "decor", "id": did}
	save()
	return out


# ================= 存档 =================
func new_game() -> void:
	coins = Items.START_COINS
	cur_cabin = 0
	cabins.clear()
	for i in 10:
		cabins.append({"name": "萌宠之家" if i == 0 else "%d号舱" % (i + 1), "open": i == 0, "cap_lv": 0,
			"bg": 0, "floor": 0, "decor": [], "poops": [], "bowls": [], "coins": []})
	animals.clear()
	food = {"carrot": 6, "meat": 3, "fish": 3, "kibble": 5, "medicine": 1}
	food_unlocked = {}
	for fid in Items.FOODS:
		if int(Items.FOODS[fid]["unlock"]) == 0:
			food_unlocked[fid] = true
	cur_food = "carrot"
	owned_bg = [0]
	owned_floor = [0]
	decor_stock = {"nest": 1}
	registered = {}
	adopt_count = {}
	test_all_species = false
	voyage = {"leg": 0, "dist": 0.0, "eng": 1, "radar": 1, "luck": 1, "sea": Items.START_SEA, "seas": [Items.START_SEA]}
	_next_uid = 1
	_next_did = 1
	for a in AnimalDB.list:
		if a["continent"] == "萌宠":
			registered[a["id"]] = true
	for pair in [["tuzi", 2], ["gou", 1], ["mao", 1], ["feijiu", 2], ["longmao", 1]]:
		var e := make_animal(pair[0], pair[1])
		e["cabin"] = 0
		e["stored"] = float(drop_unit(e)) * randf_range(0.3, 0.9)   # 零头预先攒了一部分：开局半分钟内就陆续掉第一枚金币


func save() -> void:
	var f := FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string(JSON.stringify({"v": 2, "art": 2, "t": Time.get_unix_time_from_system(), "coins": coins,
		"cur_cabin": cur_cabin, "cabins": cabins, "animals": animals, "food": food, "food_unlocked": food_unlocked,
		"cur_food": cur_food, "owned_bg": owned_bg, "owned_floor": owned_floor, "decor_stock": decor_stock,
		"registered": registered, "adopt_count": adopt_count, "test_all_species": test_all_species,
		"voyage": voyage, "next_uid": _next_uid, "next_did": _next_did}))


func load_save() -> void:
	new_game()
	if not FileAccess.file_exists(save_path):
		return
	var d = JSON.parse_string(FileAccess.get_file_as_string(save_path))
	if typeof(d) != TYPE_DICTIONARY or int(d.get("v", 1)) < 2:
		push_warning("旧版或损坏的存档，已按新游戏开始：%s" % save_path)
		return
	coins = int(d["coins"])
	cur_cabin = int(d["cur_cabin"])
	cabins = d["cabins"]
	for c in cabins:
		for b in c["bowls"]:
			b["left"] = float(b["left"])
		if not c.has("coins"):           # 12-05 前的 v2 档没有地上金币
			c["coins"] = []
	animals = d["animals"].filter(func(e): return AnimalDB.by_id.has(e["id"]))
	for e in animals:
		e["uid"] = int(e["uid"])
		e["stars"] = int(e["stars"])
		e["cabin"] = int(e["cabin"])
	food = d["food"]
	food_unlocked = d["food_unlocked"]
	cur_food = d["cur_food"]
	owned_bg = d["owned_bg"].map(func(x): return int(x))
	owned_floor = d["owned_floor"].map(func(x): return int(x))
	if int(d.get("art", 1)) < 2:         # 12-09 船舱换成十套新墙面、新地面：旧档里的序号按“哪个洲的动物喜欢”对到新表
		var mb := [0, 0, 2, 4, 5, 1]
		var mf := [0, 0, 2, 1, 3, 4]
		for c in cabins:
			c["bg"] = mb[int(c["bg"])]
			c["floor"] = mf[int(c["floor"])]
		var nb := {}
		for k in owned_bg:
			nb[mb[k]] = true
		owned_bg = nb.keys()
		var nf := {}
		for k in owned_floor:
			nf[mf[k]] = true
		owned_floor = nf.keys()
	decor_stock = d["decor_stock"]
	registered = d["registered"]
	adopt_count = d["adopt_count"]
	test_all_species = bool(d.get("test_all_species", false))
	if d.has("voyage"):
		var dv: Dictionary = d["voyage"]
		for k in ["leg", "eng", "radar", "luck"]:
			voyage[k] = int(dv[k])
		voyage["dist"] = float(dv["dist"])
		if dv.get("sea") is String:        # 12-07 世界海图改成按洲之前的档没有航区（或记的是亚洲海湾序号），从亚洲起步
			voyage["sea"] = dv["sea"]
			voyage["seas"] = dv["seas"]
	_next_uid = int(d["next_uid"])
	_next_did = int(d["next_did"])
	_offline(Time.get_unix_time_from_system() - float(d["t"]))


## 离线：船最多开到下一个航区就停下等你（不然睡一觉回来，按段数送的舱和动物全到手了）；船舱里的动物照常产金掉在地上（到上限停）；饱腹照常下降但最低停在 30；不拉便便、不生病
func _offline(sec: float) -> void:
	sec = clampf(sec, 0.0, 24.0 * 3600.0)
	if sec < 5.0:
		return
	_sail(minf(sec, Items.LEG_SECONDS - float(voyage["dist"])))
	for e in animals:
		if int(e["cabin"]) < 0:
			continue
		var f := float(e["full"])
		e["full"] = maxf(minf(f, 30.0), f - Items.HUNGER_PER_HOUR * sec / 3600.0)
		_produce(e, rate_per_min(e) * sec / 60.0)
