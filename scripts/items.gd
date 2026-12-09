extends RefCounted
## 静态配置：食物、背景、地面、装饰、动物食性与喜好、价格与数值。（策划案 v1 第 4～7 节，数值可直接改这里）
## 数值的来由和各节点预计时间见 docs/方舟动物_数值设计_v0.1.md

# ---------- 数值 ----------
const STAR_MULT: Array[float] = [1.0, 1.0, 1.3, 1.7, 2.2, 3.0, 4.0, 6.0]   # 下标=星级（1～7）
const STAR_WEIGHT: Array[float] = [0.0, 50.0, 30.0, 13.0, 5.0, 1.5, 0.4, 0.1]
const BASE_PER_MIN: Array[float] = [0.0, 4.0, 7.0, 11.0, 17.0, 28.0]       # 下标=体型档
const START_COINS := 200          # 开局金币：够马上领养一只小型萌宠
const TIER_WEIGHT: Array[float] = [0.0, 5.0, 4.0, 3.0, 2.0, 1.0]           # 打捞、到达送动物时各体型档的权重：越大的越难遇到
const ADOPT_PRICE: Array[int] = [0, 120, 300, 720, 1800, 4300]             # 下标=体型档，同种每买一只 ×1.5
const STORE_MINUTES := 120.0      # 地上没捡的金币上限 = 每分钟产金 × 1.5 × 120，满了就停产
const COIN_DROP_MINUTES := 2.0    # 攒够约 2 分钟的产量掉一枚金币到地上
const COIN_PILES_PER_ANIMAL := 6  # 每只动物地上最多 6 堆，再掉就并进已有的堆
const HUNGER_PER_HOUR := 10.0
const MOOD_DRIFT_PER_MIN := 2.0
const PET_MOOD := 5.0
const PET_MAX_PER_10MIN := 3
const POOP_MIN_S := 40.0 * 60.0
const POOP_MAX_S := 80.0 * 60.0
const POOP_MAX_PER_CABIN := 12
const SICK_HUNGRY_PER_MIN := 0.01     # 饱腹低于 10 时，每分钟生病概率
const SICK_DIRTY_POOPS := 8           # 舱里便便到这么多算脏
const SICK_DIRTY_PER_MIN := 0.001     # 舱里脏时，每只动物每分钟生病概率
const CABIN_CAP0 := 60
const CABIN_CAP_STEP := 10
const CABIN_CAP_MAX := 120
const CABIN_CAP_PRICE0 := 5000        # 扩容价，每扩一次翻倍
const CABIN_MAX_ANIMALS := 40         # 一间舱最多住多少只（和容量格数分开算，防止全是小动物挤满画面）
## 10 间舱：2～5 号航行满第 1 / 3 / 6 / 10 段时免费送（也可先用金币解锁），6～10 号用金币
const CABIN_PRICE: Array[int] = [0, 3000, 10000, 30000, 80000, 200000, 450000, 900000, 1800000, 4000000]
const CABIN_BY_VOYAGE := [1, 2, 3, 4]
const CABIN_GIFT_LEGS := [1, 3, 6, 10]    # 和 CABIN_BY_VOYAGE 一一对应：航行满几段送这间舱

# ---------- 航行 ----------
const LEG_SECONDS := 1800.0       # 一段航区 30 分钟（游戏开着就一直在开；关着时最多开到下一个航区就停下等你）
const ARRIVE_BONUS_MINUTES := 5.0 # 每到达一段，奖励全船这么多分钟的产金
const ARRIVE_BONUS_MIN := 50      # 到达奖励保底
const ARRIVE_ANIMAL_EVERY := 2    # 每到达几段，送一只当前洲还没登记过的动物
const SALVAGE_MINUTES := 0.1      # 一个漂浮物的金币 = 全船这么多分钟的产金（再乘品质倍率，上下浮动三成）
const SALVAGE_MIN := 10           # 漂浮物金币保底
const QUALITY_MULT: Array[float] = [1.0, 1.5, 2.5, 4.0, 7.0]   # 白 绿 蓝 紫 橙
## 世界海图：极地冰化、海面上涨，五大洲都被淹掉一圈。每个洲一片航区、一种主题色。
## 亚洲是起点（免费）；其他四洲首次前往要付金币，之后免费来回。
## key 是素材目录名 assets/voyage/<key>/，也是存档里记的航区名；open=false 的洲海图上能看到但去不了（现在五洲都画好了）。
## pos = 名牌中心在海图（440×230）上的位置
const SEAS := [
	{"key": "asia", "name": "亚洲", "col": Color8(236, 112, 120), "open": true, "pos": Vector2(318, 80), "price": 0, "see": "富士山、长城、樱花"},
	{"key": "europe", "name": "欧洲", "col": Color8(150, 124, 220), "open": true, "pos": Vector2(214, 32), "price": 8000, "see": "阿尔卑斯雪山、铁塔、风车", "lm_front": true},
	{"key": "africa", "name": "非洲", "col": Color8(240, 190, 72), "open": true, "pos": Vector2(196, 122), "price": 150000, "see": "乞力马扎罗山、金字塔、狮身人面像", "lm_front": true},
	{"key": "america", "name": "美洲", "col": Color8(110, 170, 90), "open": true, "pos": Vector2(92, 92), "price": 800000, "see": "安第斯雪山、自由女神、玛雅神庙", "lm_front": true},
	{"key": "oceania", "name": "澳洲", "col": Color8(204, 100, 70), "open": true, "pos": Vector2(372, 146), "price": 3000000, "see": "乌鲁鲁巨岩、歌剧院、珊瑚礁", "lm_front": true},
]
const START_SEA := "asia"


static func sea(key: String) -> Dictionary:
	for s in SEAS:
		if s["key"] == key:
			return s
	return {}


const LANDMARK_AT := 40.0         # 每段航程开头、或刚开进一个洲 40 秒后，当地地标从左边远处迎面出现
## 漂浮物的样子（图在 assets/voyage/props/）。SEA_FLOATS 里有的洲漂自己那几样，没有的漂通用三样
const FLOAT_KINDS := {"crate": "木箱", "barrel": "浮桶", "bottle": "漂流瓶",
	"cask": "酒桶", "violin": "琴盒", "bread": "面包篮", "umbrella": "雨伞",
	"pot": "陶罐", "drum": "手鼓", "sack": "香料袋", "basket": "草编篮",
	"banana": "香蕉", "guitar": "吉他", "cowboy": "牛仔帽", "corn": "玉米筐",
	"surf": "冲浪板", "boomerang": "回旋镖", "coconut": "椰子", "bushhat": "丛林帽"}
const COMMON_FLOATS := ["crate", "barrel", "bottle"]
const SEA_FLOATS := {
	"europe": ["cask", "violin", "bread", "umbrella"],
	"africa": ["pot", "drum", "sack", "basket"],
	"america": ["banana", "guitar", "cowboy", "corn"],
	"oceania": ["surf", "boomerang", "coconut", "bushhat"],
}
const QUALITY := [["白色", Color8(236, 226, 206)], ["绿色", Color8(96, 146, 80)], ["蓝色", Color8(80, 130, 200)],
	["紫色", Color8(150, 90, 190)], ["橙色", Color8(230, 140, 50)]]
## 方舟升级（原表三项）：价格 = price0 × mul^(等级-1)
const UPGRADES := {
	"eng":   {"name": "方舟引擎", "icon": "wheel", "max": 10, "price0": 1000, "mul": 2.5, "what": "发现漂浮物间隔"},
	"radar": {"name": "方舟雷达", "icon": "net", "max": 5, "price0": 10000, "mul": 6.0, "what": "漂浮物品质上限"},
	"luck":  {"name": "方舟运气", "icon": "sprout", "max": 8, "price0": 20000, "mul": 3.0, "what": "额外发现概率"},
}
const UPGRADE_ORDER := ["eng", "radar", "luck"]


static func float_kinds(sea_key: String) -> Array:
	return SEA_FLOATS.get(sea_key, COMMON_FLOATS)


static func float_interval(eng: int) -> float:
	return maxf(12.0, 30.0 - 2.0 * float(eng - 1))


static func extra_chance(luck: int) -> float:
	return 0.03 * float(luck)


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
const FLOOR_TOP := 168            # 船舱地面：动物、装饰、食盆、金币脚底能到的范围（画面 290 高，墙 160、地面 130）
const FLOOR_BOT := 282
## 墙面和地面分开买、分开用，随意搭配。like = 哪个洲的动物喜欢；"全部" = 所有动物都喜欢（高级装饰屋）。
## 1～6 号墙有窗，窗里看到的是航行画面；7～10 号是没有窗的整面景墙。图在 assets/kit/cabin/wall_<序号>.png、floor_<序号>.png
const BGS := [
	{"name": "暖木小屋", "price": 0, "like": "萌宠", "desc": "奶油色灰泥墙，黄铜圆舷窗和小壁灯"},
	{"name": "竹庭茶室", "price": 20000, "like": "亚洲", "desc": "和纸墙、月洞窗，挂着红灯笼"},
	{"name": "薰衣草花房", "price": 20000, "like": "欧洲", "desc": "淡紫条纹壁纸，白拱窗和铁艺壁灯"},
	{"name": "草原土屋", "price": 20000, "like": "非洲", "desc": "赭黄泥墙，茅草檐和粗木方窗"},
	{"name": "雨林神庙", "price": 20000, "like": "美洲", "desc": "青绿石墙，回纹带和太阳浮雕"},
	{"name": "海岸小屋", "price": 20000, "like": "澳洲", "desc": "白木板墙，百叶窗和救生圈"},
	{"name": "海底水族馆", "price": 150000, "like": "全部", "desc": "高级景墙：整面落地玻璃，外面是海底"},
	{"name": "绿洲帐篷", "price": 150000, "like": "全部", "desc": "高级景墙：沙岩拱廊外是星夜沙丘"},
	{"name": "冰砖雪屋", "price": 150000, "like": "全部", "desc": "高级景墙：整面冰砖，积雪冰凌和提灯壁龛"},
	{"name": "云端观星台", "price": 150000, "like": "全部", "desc": "高级景墙：星空下的云海和白栅栏"},
]
const FLOORS := [
	{"name": "蜂蜜木地板", "price": 0, "like": "", "desc": "暖色宽木地板"},
	{"name": "榻榻米", "price": 20000, "like": "亚洲", "desc": "淡绿草席，深绿包边"},
	{"name": "人字拼花地板", "price": 20000, "like": "欧洲", "desc": "人字纹拼花木地板"},
	{"name": "红土地面", "price": 20000, "like": "非洲", "desc": "草原上的红土地"},
	{"name": "青苔石板", "price": 20000, "like": "美洲", "desc": "长着青苔的旧石板"},
	{"name": "沙色木栈板", "price": 20000, "like": "澳洲", "desc": "海边晒白的宽木栈板"},
	{"name": "海底细沙", "price": 80000, "like": "全部", "desc": "高级地面：带波纹的浅色细沙"},
	{"name": "金色沙丘", "price": 80000, "like": "全部", "desc": "高级地面：风吹出纹路的金沙"},
	{"name": "松软雪地", "price": 80000, "like": "全部", "desc": "高级地面：踩上去松松的雪"},
	{"name": "云朵地面", "price": 80000, "like": "全部", "desc": "高级地面：粉紫色的云"},
]


static func env_liked(it: Dictionary, continent: String) -> bool:
	return it["like"] == continent or it["like"] == "全部"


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
	# ---- 以下是十套船舱各自的系列装饰（12-09 加）：纯摆设，不影响动物喜好。"set" = 生态面板里按哪个系列筛，
	# "wall": true 的挂在墙上，其余摆在地上。图在 assets/kit/decor/<id>.png（云桌面 scene/cabin2/tools/props.py、mkdecor.py 出）
	# 暖木小屋系列
	"home_lights": {"name": "暖光灯串", "price": 800, "desc": "暖木小屋系列 · 挂在墙上", "set": "木", "wall": true},
	"home_hangpot": {"name": "垂吊绿萝", "price": 800, "desc": "暖木小屋系列 · 挂在墙上", "set": "木", "wall": true},
	"home_shelf": {"name": "小搁板", "price": 800, "desc": "暖木小屋系列 · 挂在墙上", "set": "木", "wall": true},
	"home_bunting": {"name": "三角彩旗", "price": 800, "desc": "暖木小屋系列 · 挂在墙上", "set": "木", "wall": true},
	"home_pic_boat": {"name": "帆船小画", "price": 800, "desc": "暖木小屋系列 · 挂在墙上", "set": "木", "wall": true},
	"home_pic_hill": {"name": "山野小画", "price": 800, "desc": "暖木小屋系列 · 挂在墙上", "set": "木", "wall": true},
	"home_pic_dusk": {"name": "晚霞小画", "price": 800, "desc": "暖木小屋系列 · 挂在墙上", "set": "木", "wall": true},
	"home_stoolplant": {"name": "凳上绿植", "price": 1200, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_petbed": {"name": "宠物软垫", "price": 800, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_strawnest": {"name": "大稻草窝", "price": 800, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_basket": {"name": "格子布藤篮", "price": 1200, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_potplant": {"name": "陶盆绿植", "price": 1800, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_bowls": {"name": "双碗食台", "price": 800, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_boxes": {"name": "铆钉木箱", "price": 1200, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_cattree": {"name": "猫爬架", "price": 1800, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	"home_flowerpot": {"name": "白花盆栽", "price": 1800, "desc": "暖木小屋系列 · 摆在地上", "set": "木"},
	# 竹庭茶室系列
	"asia_scroll": {"name": "山水挂轴", "price": 800, "desc": "竹庭茶室系列 · 挂在墙上", "set": "亚", "wall": true},
	"asia_fan": {"name": "樱花折扇", "price": 800, "desc": "竹庭茶室系列 · 挂在墙上", "set": "亚", "wall": true},
	"asia_koi": {"name": "鲤鱼旗", "price": 800, "desc": "竹庭茶室系列 · 挂在墙上", "set": "亚", "wall": true},
	"asia_bamboopot": {"name": "盆栽竹", "price": 1800, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_bonsai": {"name": "松树盆景", "price": 1800, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_vase": {"name": "青花瓷瓶", "price": 1200, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_basin": {"name": "石水钵", "price": 800, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_cushion": {"name": "红坐垫", "price": 800, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_teatable": {"name": "矮茶桌", "price": 1200, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_lantern": {"name": "石灯笼", "price": 1800, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_sakura": {"name": "樱花瓶", "price": 1800, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_luckycat": {"name": "招财猫", "price": 1200, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	"asia_dome": {"name": "藤编圆窝", "price": 1200, "desc": "竹庭茶室系列 · 摆在地上", "set": "亚"},
	# 薰衣草花房系列
	"eu_oil_hill": {"name": "田园油画", "price": 800, "desc": "薰衣草花房系列 · 挂在墙上", "set": "欧", "wall": true},
	"eu_oil_coast": {"name": "海岸油画", "price": 800, "desc": "薰衣草花房系列 · 挂在墙上", "set": "欧", "wall": true},
	"eu_lavender": {"name": "薰衣草花盆", "price": 1200, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_bench": {"name": "铁艺长椅", "price": 1200, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_pouf": {"name": "红绒坐墩", "price": 800, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_rosearch": {"name": "玫瑰拱门", "price": 1800, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_teastand": {"name": "下午茶小桌", "price": 1800, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_violin": {"name": "小提琴", "price": 1200, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_clock": {"name": "落地摆钟", "price": 1800, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_windmill": {"name": "小风车", "price": 1200, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_tulips": {"name": "郁金香木箱", "price": 800, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_lamp": {"name": "铁艺路灯", "price": 1800, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	"eu_phone": {"name": "红色电话亭", "price": 1200, "desc": "薰衣草花房系列 · 摆在地上", "set": "欧"},
	# 草原土屋系列
	"af_mask1": {"name": "木雕面具", "price": 800, "desc": "草原土屋系列 · 挂在墙上", "set": "非", "wall": true},
	"af_mask2": {"name": "条纹面具", "price": 800, "desc": "草原土屋系列 · 挂在墙上", "set": "非", "wall": true},
	"af_tapestry": {"name": "几何挂毯", "price": 800, "desc": "草原土屋系列 · 挂在墙上", "set": "非", "wall": true},
	"af_beads": {"name": "珠串", "price": 800, "desc": "草原土屋系列 · 挂在墙上", "set": "非", "wall": true},
	"af_shield": {"name": "盾牌长矛", "price": 800, "desc": "草原土屋系列 · 挂在墙上", "set": "非", "wall": true},
	"af_baobabpot": {"name": "猴面包树盆栽", "price": 1800, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_drums": {"name": "手鼓", "price": 1200, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_pots": {"name": "陶罐组", "price": 1200, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_basket": {"name": "草编篮", "price": 1200, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_giraffe": {"name": "木雕长颈鹿", "price": 1800, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_acacia": {"name": "金合欢盆栽", "price": 1800, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_hut": {"name": "茅草小窝", "price": 1800, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_spice": {"name": "香料袋", "price": 800, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_oven": {"name": "泥炉", "price": 1200, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	"af_jar": {"name": "彩绘陶罐", "price": 1200, "desc": "草原土屋系列 · 摆在地上", "set": "非"},
	# 雨林神庙系列
	"am_dream": {"name": "捕梦网", "price": 800, "desc": "雨林神庙系列 · 挂在墙上", "set": "美", "wall": true},
	"am_corn": {"name": "玉米辣椒串", "price": 800, "desc": "雨林神庙系列 · 挂在墙上", "set": "美", "wall": true},
	"am_hat": {"name": "牛仔帽", "price": 800, "desc": "雨林神庙系列 · 挂在墙上", "set": "美", "wall": true},
	"am_totem": {"name": "图腾柱", "price": 1800, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_orchid": {"name": "兰花盆栽", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_cactuspot": {"name": "仙人掌盆栽", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_pyramid": {"name": "金字塔石窝", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_monstera": {"name": "龟背竹", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_guitar": {"name": "吉他", "price": 1800, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_pumpkin": {"name": "南瓜堆", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_bromeliad": {"name": "凤梨花", "price": 1800, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_moai": {"name": "摩艾石像", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_banana": {"name": "芭蕉盆栽", "price": 1800, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_tperch": {"name": "丁字栖架", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	"am_jar": {"name": "彩纹陶罐", "price": 1200, "desc": "雨林神庙系列 · 摆在地上", "set": "美"},
	# 海岸小屋系列
	"oc_boomerang": {"name": "回旋镖", "price": 800, "desc": "海岸小屋系列 · 挂在墙上", "set": "澳", "wall": true},
	"oc_roosign": {"name": "袋鼠路牌", "price": 800, "desc": "海岸小屋系列 · 挂在墙上", "set": "澳", "wall": true},
	"oc_dotart": {"name": "点画圆盘", "price": 800, "desc": "海岸小屋系列 · 挂在墙上", "set": "澳", "wall": true},
	"oc_surf": {"name": "冲浪板", "price": 1800, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_gum": {"name": "桉树盆栽", "price": 1800, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_bricks": {"name": "红砖堆", "price": 800, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_bbq": {"name": "烧烤炉", "price": 1200, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_shells": {"name": "贝壳木架", "price": 1200, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_didge": {"name": "迪吉里杜管", "price": 1800, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_stump": {"name": "树桩丛林帽", "price": 1200, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_chair": {"name": "沙滩躺椅", "price": 1200, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_bottletree": {"name": "瓶子树盆栽", "price": 1800, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_coconut": {"name": "椰子", "price": 800, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_pump": {"name": "风车水箱", "price": 1800, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	"oc_koala": {"name": "考拉石雕", "price": 1200, "desc": "海岸小屋系列 · 摆在地上", "set": "澳"},
	# 海底水族馆系列
	"sea_jelly": {"name": "水母吊灯", "price": 2400, "desc": "海底水族馆系列 · 挂在墙上", "set": "海", "wall": true},
	"sea_net": {"name": "渔网浮球", "price": 2400, "desc": "海底水族馆系列 · 挂在墙上", "set": "海", "wall": true},
	"sea_wheel": {"name": "船舵", "price": 2400, "desc": "海底水族馆系列 · 挂在墙上", "set": "海", "wall": true},
	"sea_ring": {"name": "救生圈", "price": 2400, "desc": "海底水族馆系列 · 挂在墙上", "set": "海", "wall": true},
	"sea_coral": {"name": "粉珊瑚", "price": 3600, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_weed": {"name": "海草丛", "price": 3600, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_chest": {"name": "金币宝箱", "price": 3600, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_anchor": {"name": "船锚", "price": 5400, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_shellbed": {"name": "贝壳软床", "price": 5400, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_conch": {"name": "大海螺", "price": 2400, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_helmet": {"name": "潜水头盔", "price": 3600, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_lighthouse": {"name": "小灯塔", "price": 5400, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_barrel": {"name": "木桶", "price": 3600, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_coral2": {"name": "橙珊瑚", "price": 3600, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	"sea_bottle": {"name": "漂流瓶", "price": 2400, "desc": "海底水族馆系列 · 摆在地上", "set": "海"},
	# 绿洲帐篷系列
	"des_lantern": {"name": "铜提灯", "price": 2400, "desc": "绿洲帐篷系列 · 挂在墙上", "set": "漠", "wall": true},
	"des_rug1": {"name": "红纹挂毯", "price": 2400, "desc": "绿洲帐篷系列 · 挂在墙上", "set": "漠", "wall": true},
	"des_rug2": {"name": "菱纹挂毯", "price": 2400, "desc": "绿洲帐篷系列 · 挂在墙上", "set": "漠", "wall": true},
	"des_cactus": {"name": "沙漠仙人掌", "price": 5400, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_aloe": {"name": "芦荟盆栽", "price": 5400, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_pillows": {"name": "靠垫堆", "price": 3600, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_urn": {"name": "大陶罐", "price": 5400, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_teapot": {"name": "铜茶壶", "price": 3600, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_lamp": {"name": "神灯", "price": 2400, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_datepalm": {"name": "椰枣树", "price": 7500, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_oasis": {"name": "绿洲小池", "price": 3600, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_dates": {"name": "椰枣篮", "price": 2400, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_pomegranate": {"name": "石榴篮", "price": 3600, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_hourglass": {"name": "沙漏", "price": 3600, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_jars": {"name": "陶罐堆", "price": 3600, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_hookah": {"name": "水烟壶", "price": 5400, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_stool": {"name": "折叠凳", "price": 3600, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	"des_tent": {"name": "帐篷小窝", "price": 5400, "desc": "绿洲帐篷系列 · 摆在地上", "set": "漠"},
	# 冰砖雪屋系列
	"snow_antler": {"name": "鹿角", "price": 2400, "desc": "冰砖雪屋系列 · 挂在墙上", "set": "冰", "wall": true},
	"snow_scarf": {"name": "红围巾", "price": 2400, "desc": "冰砖雪屋系列 · 挂在墙上", "set": "冰", "wall": true},
	"snow_lights": {"name": "彩灯串", "price": 2400, "desc": "冰砖雪屋系列 · 挂在墙上", "set": "冰", "wall": true},
	"snow_fish": {"name": "鱼干串", "price": 2400, "desc": "冰砖雪屋系列 · 挂在墙上", "set": "冰", "wall": true},
	"snow_snowshoes": {"name": "雪鞋", "price": 2400, "desc": "冰砖雪屋系列 · 挂在墙上", "set": "冰", "wall": true},
	"snow_sock": {"name": "圣诞袜", "price": 2400, "desc": "冰砖雪屋系列 · 挂在墙上", "set": "冰", "wall": true},
	"snow_crystal": {"name": "冰晶簇", "price": 3600, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_firpot": {"name": "雪松盆栽", "price": 5400, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_igloo": {"name": "小冰屋", "price": 3600, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_snowman": {"name": "雪人", "price": 5400, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_sled": {"name": "雪橇", "price": 3600, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_campfire": {"name": "篝火", "price": 3600, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_stove": {"name": "小铁炉", "price": 3600, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_tub": {"name": "热水木桶", "price": 3600, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_icefish": {"name": "冰钓桶", "price": 5400, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_skis": {"name": "滑雪板", "price": 5400, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	"snow_swan": {"name": "冰雕天鹅", "price": 3600, "desc": "冰砖雪屋系列 · 摆在地上", "set": "冰"},
	# 云端观星台系列
	"star_balloon": {"name": "热气球", "price": 2400, "desc": "云端观星台系列 · 挂在墙上", "set": "星", "wall": true},
	"star_sign": {"name": "星座挂牌", "price": 2400, "desc": "云端观星台系列 · 挂在墙上", "set": "星", "wall": true},
	"star_meteor": {"name": "流星挂饰", "price": 2400, "desc": "云端观星台系列 · 挂在墙上", "set": "星", "wall": true},
	"star_scope": {"name": "望远镜", "price": 5400, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_moonchair": {"name": "月亮吊椅", "price": 5400, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_cloudbed": {"name": "云朵软垫", "price": 2400, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_globe": {"name": "星球仪", "price": 5400, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_rainbow": {"name": "彩虹桥", "price": 2400, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_starlamp": {"name": "星星灯", "price": 5400, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_rocket": {"name": "小火箭", "price": 3600, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_starjar": {"name": "星星瓶", "price": 3600, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_orb": {"name": "水晶球", "price": 3600, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_cloudtree": {"name": "云朵树", "price": 3600, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_musicbox": {"name": "音乐盒", "price": 3600, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
	"star_saturn": {"name": "土星摆件", "price": 3600, "desc": "云端观星台系列 · 摆在地上", "set": "星"},
}
## 方舟上原有的 12 样：动物的喜好/讨厌只看这几样，打捞到的装饰也只出这几样
const BASE_DECORS := ["bamboo", "baobab", "pond", "nest", "trough", "rocks", "cactus", "palm", "bush", "pine", "crates", "perch"]
const DECOR_ORDER := BASE_DECORS + [
	"home_lights", "home_hangpot", "home_shelf", "home_bunting", "home_pic_boat", "home_pic_hill", "home_pic_dusk", "home_stoolplant", "home_petbed", "home_strawnest", "home_basket", "home_potplant", "home_bowls", "home_boxes", "home_cattree", "home_flowerpot",
	"asia_scroll", "asia_fan", "asia_koi", "asia_bamboopot", "asia_bonsai", "asia_vase", "asia_basin", "asia_cushion", "asia_teatable", "asia_lantern", "asia_sakura", "asia_luckycat", "asia_dome",
	"eu_oil_hill", "eu_oil_coast", "eu_lavender", "eu_bench", "eu_pouf", "eu_rosearch", "eu_teastand", "eu_violin", "eu_clock", "eu_windmill", "eu_tulips", "eu_lamp", "eu_phone",
	"af_mask1", "af_mask2", "af_tapestry", "af_beads", "af_shield", "af_baobabpot", "af_drums", "af_pots", "af_basket", "af_giraffe", "af_acacia", "af_hut", "af_spice", "af_oven", "af_jar",
	"am_dream", "am_corn", "am_hat", "am_totem", "am_orchid", "am_cactuspot", "am_pyramid", "am_monstera", "am_guitar", "am_pumpkin", "am_bromeliad", "am_moai", "am_banana", "am_tperch", "am_jar",
	"oc_boomerang", "oc_roosign", "oc_dotart", "oc_surf", "oc_gum", "oc_bricks", "oc_bbq", "oc_shells", "oc_didge", "oc_stump", "oc_chair", "oc_bottletree", "oc_coconut", "oc_pump", "oc_koala",
	"sea_jelly", "sea_net", "sea_wheel", "sea_ring", "sea_coral", "sea_weed", "sea_chest", "sea_anchor", "sea_shellbed", "sea_conch", "sea_helmet", "sea_lighthouse", "sea_barrel", "sea_coral2", "sea_bottle",
	"des_lantern", "des_rug1", "des_rug2", "des_cactus", "des_aloe", "des_pillows", "des_urn", "des_teapot", "des_lamp", "des_datepalm", "des_oasis", "des_dates", "des_pomegranate", "des_hourglass", "des_jars", "des_hookah", "des_stool", "des_tent",
	"snow_antler", "snow_scarf", "snow_lights", "snow_fish", "snow_snowshoes", "snow_sock", "snow_crystal", "snow_firpot", "snow_igloo", "snow_snowman", "snow_sled", "snow_campfire", "snow_stove", "snow_tub", "snow_icefish", "snow_skis", "snow_swan",
	"star_balloon", "star_sign", "star_meteor", "star_scope", "star_moonchair", "star_cloudbed", "star_globe", "star_rainbow", "star_starlamp", "star_rocket", "star_starjar", "star_orb", "star_cloudtree", "star_musicbox", "star_saturn",
]
## 生态面板装饰页的筛选钮：没写 "set" 的算“舟”（方舟原有）
const DECOR_SETS := ["舟", "木", "亚", "欧", "非", "美", "澳", "海", "漠", "冰", "星"]


static func decor_set(id: String) -> String:
	return DECORS[id].get("set", "舟")


static func decor_on_wall(id: String) -> bool:
	return DECORS[id].get("wall", false)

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
