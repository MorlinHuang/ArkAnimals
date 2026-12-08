extends RefCounted
## 静态配置：食物、背景、地面、装饰、动物食性与喜好、价格与数值。（策划案 v1 第 4～7 节，数值可直接改这里）

# ---------- 数值 ----------
const STAR_MULT: Array[float] = [1.0, 1.0, 1.3, 1.7, 2.2, 3.0, 4.0, 6.0]   # 下标=星级（1～7）
const STAR_WEIGHT: Array[float] = [0.0, 50.0, 30.0, 13.0, 5.0, 1.5, 0.4, 0.1]
const BASE_PER_MIN: Array[float] = [0.0, 1.0, 2.0, 3.5, 5.0, 8.0]          # 下标=体型档
const ADOPT_PRICE: Array[int] = [0, 120, 300, 720, 1800, 4300]             # 下标=体型档，同种每买一只 ×1.5
const STORE_MINUTES := 120.0      # 地上没捡的金币上限 = 每分钟产金 × 1.5 × 120，满了就停产
const COIN_DROP_MINUTES := 2.0    # 攒够约 2 分钟的产量掉一枚金币到地上
const COIN_PILES_PER_ANIMAL := 6  # 每只动物地上最多 6 堆，再掉就并进已有的堆
const HUNGER_PER_HOUR := 10.0
const MOOD_DRIFT_PER_MIN := 2.0
const PET_MOOD := 5.0
const PET_MAX_PER_10MIN := 3
const POOP_MIN_S := 20.0 * 60.0
const POOP_MAX_S := 40.0 * 60.0
const POOP_MAX_PER_CABIN := 12
const CABIN_CAP0 := 60
const CABIN_CAP_STEP := 10
const CABIN_CAP_MAX := 120
const CABIN_CAP_PRICE0 := 2000
## 10 间舱：2～5 号航行到达新航区时免费送（也可先用金币解锁），6～10 号用金币
const CABIN_PRICE: Array[int] = [0, 2000, 5000, 12000, 25000, 55000, 120000, 260000, 560000, 1200000]
const CABIN_BY_VOYAGE := [1, 2, 3, 4]

# ---------- 航行 ----------
const LEG_SECONDS := 1800.0       # 一段航区 30 分钟（游戏开着就一直在开，关着也算，最多补 24 小时）
## 世界海图：极地冰化、海面上涨，五大洲都被淹掉一圈。每个洲一片航区、一种主题色。
## 亚洲是起点（免费）；其他四洲首次前往要付金币，之后免费来回。
## key 是素材目录名 assets/voyage/<key>/，也是存档里记的航区名；open=false 的洲海图上能看到但去不了（现在五洲都画好了）。
## pos = 名牌中心在海图（440×230）上的位置
const SEAS := [
	{"key": "asia", "name": "亚洲", "col": Color8(236, 112, 120), "open": true, "pos": Vector2(318, 80), "price": 0, "see": "富士山、长城、樱花"},
	{"key": "europe", "name": "欧洲", "col": Color8(150, 124, 220), "open": true, "pos": Vector2(214, 32), "price": 5000, "see": "风车、城堡、运河"},
	{"key": "africa", "name": "非洲", "col": Color8(240, 190, 72), "open": true, "pos": Vector2(196, 122), "price": 15000, "see": "被淹的撒哈拉、金字塔、金合欢树"},
	{"key": "america", "name": "美洲", "col": Color8(110, 170, 90), "open": true, "pos": Vector2(92, 92), "price": 40000, "see": "雨林、神庙、海盗港"},
	{"key": "oceania", "name": "澳洲", "col": Color8(204, 100, 70), "open": true, "pos": Vector2(372, 146), "price": 80000, "see": "红土巨石、珊瑚礁、桉树"},
]
const START_SEA := "asia"


static func sea(key: String) -> Dictionary:
	for s in SEAS:
		if s["key"] == key:
			return s
	return {}


const LANDMARK_AT := 40.0         # 每段航程开头、或刚开进一个洲 40 秒后，当地地标从左边远处迎面出现
const FLOAT_KINDS := {"crate": "木箱", "barrel": "浮桶", "bottle": "漂流瓶"}
const QUALITY := [["白色", Color8(236, 226, 206)], ["绿色", Color8(96, 146, 80)], ["蓝色", Color8(80, 130, 200)],
	["紫色", Color8(150, 90, 190)], ["橙色", Color8(230, 140, 50)]]
## 方舟升级（原表三项）：价格 = price0 × 2^(等级-1)
const UPGRADES := {
	"eng":   {"name": "方舟引擎", "icon": "wheel", "max": 10, "price0": 500, "what": "发现漂浮物间隔"},
	"radar": {"name": "方舟雷达", "icon": "net", "max": 5, "price0": 2500, "what": "漂浮物品质上限"},
	"luck":  {"name": "方舟运气", "icon": "sprout", "max": 8, "price0": 8000, "what": "额外发现概率"},
}
const UPGRADE_ORDER := ["eng", "radar", "luck"]


static func float_interval(eng: int) -> float:
	return maxf(12.0, 30.0 - 2.0 * float(eng - 1))


static func extra_chance(luck: int) -> float:
	return 0.05 * float(luck)


static func upgrade_text(k: String, lv: int) -> String:
	match k:
		"eng":
			return "%d秒" % int(float_interval(lv))
		"radar":
			return QUALITY[lv - 1][0]
		_:
			return "%d%%" % int(round(extra_chance(lv) * 100.0))

# ---------- 食物 ----------
## kind：草 / 肉 / 杂 / 鱼 / 药
const FOODS := {
	"carrot":    {"name": "胡萝卜", "kind": "草", "fill": 30, "mood": 0, "price": 20, "unlock": 0},
	"hay":       {"name": "干草", "kind": "草", "fill": 40, "mood": 0, "price": 30, "unlock": 0},
	"apple":     {"name": "苹果", "kind": "草", "fill": 40, "mood": 5, "price": 60, "unlock": 2000},
	"shoot":     {"name": "竹笋", "kind": "草", "fill": 40, "mood": 5, "price": 60, "unlock": 2000},
	"meat":      {"name": "肉块", "kind": "肉", "fill": 30, "mood": 0, "price": 40, "unlock": 0},
	"drumstick": {"name": "鸡腿", "kind": "肉", "fill": 40, "mood": 5, "price": 80, "unlock": 3000},
	"fish":      {"name": "小鱼", "kind": "鱼", "fill": 30, "mood": 0, "price": 30, "unlock": 0},
	"krill":     {"name": "磷虾", "kind": "鱼", "fill": 40, "mood": 5, "price": 70, "unlock": 3000},
	"berry":     {"name": "浆果", "kind": "杂", "fill": 30, "mood": 0, "price": 30, "unlock": 0},
	"kibble":    {"name": "混合饲料", "kind": "杂", "fill": 30, "mood": 0, "price": 25, "unlock": 0},
	"medicine":  {"name": "药", "kind": "药", "fill": 0, "mood": 0, "price": 300, "unlock": 0},
}
const FOOD_ORDER := ["carrot", "hay", "apple", "shoot", "meat", "drumstick", "fish", "krill", "berry", "kibble", "medicine"]
const KIND_DESC := {"草": "植食动物", "肉": "肉食动物", "杂": "杂食和植食、肉食动物", "鱼": "吃鱼虾的动物", "药": "生病的动物"}

## 动物食性：草 / 肉 / 杂 / 鱼
const DIET := {
	"tuzi": "草", "longmao": "草", "tuboshu": "草", "feijiu": "草", "xiaoxiongmao": "草", "xiongmao": "草",
	"banma": "草", "changjinglu": "草", "feizhouxiang": "草", "yazhouxiang": "草", "baixiniu": "草", "hema": "草",
	"lu": "草", "tuolu": "草", "meizhouyeniu": "草", "yangtuo": "草", "malaimo": "草", "daishu": "草",
	"daixiong": "草", "shudaixiong": "草", "xianggui": "草",
	"shizi": "肉", "hu": "肉", "liebao": "肉", "huilang": "肉", "sheli": "肉", "jindiao": "肉", "cangxiao": "肉",
	"duanwene": "肉", "mao": "肉", "huangshulang": "肉",
	"qie": "鱼", "haibao": "鱼", "haitun": "鱼", "aohaishi": "鱼", "haixiang": "鱼", "tihu": "鱼", "xiaochouyu": "鱼",
	"zhangyu": "鱼", "dandinghe": "鱼", "huolieniao": "鱼", "yazuishou": "鱼",
}
const DIET_NAME := {"草": "植食", "肉": "肉食", "杂": "杂食", "鱼": "鱼虾"}

# ---------- 生态环境 ----------
## 背景 = 墙面颜色 + 窗外景色（只换这两样，保持船舱样子）
const BGS := [
	{"name": "原木晚霞", "price": 0, "like": "非洲", "desc": "原木舱壁，窗外是晚霞海面"},
	{"name": "白漆晴空", "price": 20000, "like": "萌宠", "desc": "白漆舱壁，窗外是晴天海面"},
	{"name": "胡桃星夜", "price": 20000, "like": "欧洲", "desc": "胡桃木舱壁，窗外是星空和月亮"},
	{"name": "雾蓝极光", "price": 20000, "like": "美洲", "desc": "雾蓝舱壁，窗外是极光和冰山"},
	{"name": "薄荷椰岛", "price": 20000, "like": "澳洲", "desc": "薄荷绿舱壁，窗外是椰子小岛"},
	{"name": "樱粉晨曦", "price": 20000, "like": "亚洲", "desc": "樱粉舱壁，窗外是清晨的粉色海面"},
]
const FLOORS := [
	{"name": "原木地板", "price": 0, "like": "", "desc": "船上原本的木地板"},
	{"name": "白橡地板", "price": 20000, "like": "萌宠", "desc": "浅色白橡木地板"},
	{"name": "胡桃地板", "price": 20000, "like": "欧洲", "desc": "深色胡桃木地板"},
	{"name": "竹席", "price": 20000, "like": "亚洲", "desc": "清凉的竹席"},
	{"name": "沙色地毯", "price": 20000, "like": "非洲", "desc": "像草原沙地一样的地毯"},
	{"name": "青石地面", "price": 20000, "like": "美洲", "desc": "凉爽的青石板"},
]
const DECORS := {
	"bamboo": {"name": "竹丛", "price": 1500, "desc": "熊猫和小熊猫最爱"},
	"baobab": {"name": "猴面包树", "price": 2000, "desc": "非洲原产的大树"},
	"pond":   {"name": "小水池", "price": 2500, "desc": "喜水动物最爱"},
	"nest":   {"name": "稻草窝", "price": 800, "desc": "萌宠喜欢窝在里面"},
	"trough": {"name": "木食槽", "price": 1200, "desc": "植食动物喜欢"},
	"rocks":  {"name": "石头堆", "price": 600, "desc": "爬行动物喜欢晒太阳"},
	"cactus": {"name": "仙人掌", "price": 1000, "desc": "美洲原产的仙人掌"},
	"palm":   {"name": "椰子树", "price": 2000, "desc": "澳洲海岛的味道"},
	"bush":   {"name": "花丛", "price": 800, "desc": "开满粉色小花"},
	"pine":   {"name": "雪松", "price": 1500, "desc": "寒冷地方的动物喜欢"},
	"crates": {"name": "木箱堆", "price": 500, "desc": "船上随处可见的木箱"},
	"perch":  {"name": "栖木", "price": 1200, "desc": "鸟儿最爱站在上面"},
}
const DECOR_ORDER := ["bamboo", "baobab", "pond", "nest", "trough", "rocks", "cactus", "palm", "bush", "pine", "crates", "perch"]

const BIRDS := ["feijiu", "cangxiao", "jingangyingwu", "dandinghe", "huolieniao", "jindiao", "lankongque", "tihu"]
const WATER := ["qie", "haibao", "haitun", "aohaishi", "haixiang", "xiaochouyu", "zhangyu", "honghaigui", "yazuishou", "duanwene", "hema", "malaimo"]
const REPTILE := ["sanxi", "duanwene", "xianggui", "qiuyu"]
const LIKE_BY_CONT := {"萌宠": "nest", "亚洲": "bamboo", "欧洲": "pine", "非洲": "baobab", "美洲": "cactus", "澳洲": "palm"}
const HATE_BY_CONT := {"萌宠": "rocks", "亚洲": "cactus", "欧洲": "palm", "非洲": "pine", "美洲": "crates", "澳洲": "pine"}


static func diet(id: String) -> String:
	return DIET.get(id, "杂")


static func can_eat(animal_id: String, food_id: String) -> bool:
	var k: String = FOODS[food_id]["kind"]
	var d := diet(animal_id)
	if k == "药":
		return false
	if d == "鱼":
		return k == "鱼"
	if k == "杂":
		return true
	return k == d or d == "杂"


static func like(id: String) -> String:
	if id in BIRDS:
		return "perch"
	if id in WATER:
		return "pond"
	if id in REPTILE:
		return "rocks"
	if id == "xiongmao" or id == "xiaoxiongmao":
		return "bamboo"
	return LIKE_BY_CONT.get(AnimalDB.by_id[id]["continent"], "bush")


static func hate(id: String) -> String:
	if id in WATER:
		return "cactus"
	if id in BIRDS:
		return "crates"
	var h: String = HATE_BY_CONT.get(AnimalDB.by_id[id]["continent"], "crates")
	return "crates" if h == like(id) else h


static func stars_text(n: int) -> String:
	return "★".repeat(n)


static func roll_stars() -> int:
	var total := 0.0
	for w in STAR_WEIGHT:
		total += w
	var r := randf() * total
	for i in range(1, STAR_WEIGHT.size()):
		r -= STAR_WEIGHT[i]
		if r <= 0.0:
			return i
	return 1


static func fmt(n: int) -> String:
	# 12830 -> 12,830
	var s := str(abs(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
