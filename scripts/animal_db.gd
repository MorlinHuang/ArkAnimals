extends Node
## 动物配置表：data/animals.json（由云桌面 tools/build_godot_assets.py 生成）
## 动物贴图按 ART_SCALE 显示在舱里（现在是原大，和背景同样 1 格 = 1 逻辑像素）：
##   tw/th = 贴图像素；w/h = 逻辑尺寸（贴图 × ART_SCALE），走位、影子、气泡都用 w/h。
## 走路帧图集：assets/kit/walk/<id>.png + .json（frametrim 格式：逐帧裁紧 + 偏移 + 锚点=脚底）
##   走路帧和静态图一样都朝左画，显示时同样乘 ART_SCALE；锚点横坐标已对齐静态图的身体重心。
## 待机动作图集：assets/kit/idle/<id>_<jing|te|dong>.png + .json（同一格式，云桌面 tools/idle9.py 生成）
## 撒娇动作图集：assets/kit/cute/<id>.png + .json（同一格式，kind=once：从站姿做一遍回站姿）

const ART_SCALE := 1.0        # 舱里的动物按贴图原大显示（旧版缩到一半，相对房间太小）
const THUMB_SCALE := 0.5      # 界面里的缩略图仍按一半大小
const SPEED_SCALE := 2.0      # animals.json 的速度是按一半大小定的，体型翻倍后步子也翻倍
const CONTINENTS: Array[String] = ["萌宠", "亚洲", "欧洲", "非洲", "美洲", "澳洲"]

var list: Array = []
var by_id: Dictionary = {}
var _tex: Dictionary = {}
var _thumb: Dictionary = {}
var _img: Dictionary = {}
var _walk: Dictionary = {}
var _idle: Dictionary = {}
var _cute: Dictionary = {}
var _shadow: Dictionary = {}


func _ready() -> void:
	var f := FileAccess.open("res://data/animals.json", FileAccess.READ)
	list = JSON.parse_string(f.get_as_text())
	for a in list:
		for k in ["tier", "cost", "w", "h"]:
			a[k] = int(a[k])
		a["speed"] = float(a["speed"]) * SPEED_SCALE
		a["tw"] = a["w"]
		a["th"] = a["h"]
		a["w"] = int(ceil(a["tw"] * ART_SCALE))
		a["h"] = int(ceil(a["th"] * ART_SCALE))
		by_id[a["id"]] = a


func tex(id: String) -> Texture2D:
	if not _tex.has(id):
		_tex[id] = load("res://assets/animals/%s.png" % id)
	return _tex[id]


## 缩略图同样是 2 倍像素，按一半大小摆进界面
func thumb(id: String) -> Texture2D:
	if not _thumb.has(id):
		var src: Texture2D = load("res://assets/thumbs/%s.png" % id)
		var t := ImageTexture.create_from_image(src.get_image())
		t.set_size_override(Vector2i((Vector2(src.get_size()) * THUMB_SCALE).ceil()))
		_thumb[id] = t
	return _thumb[id]


## 走路动画：{tex, fps, anchor:Vector2, frames:[Rect2 区域, Vector2 偏移]}；没有素材返回空字典
func walk(id: String) -> Dictionary:
	if not _walk.has(id):
		_walk[id] = _load_anim("res://assets/kit/walk/%s" % id)
	return _walk[id]


## 待机动作：{"jing": 休息, "te": 招牌行为, "dong": 小动作}，哪类有素材就有哪个键
## 每个动画比走路多两项：kind（once 做一遍回站姿 / pingpong 正放完倒放回站姿 / rest 进入后保持）、
## enter（rest 的进入段帧数；之后到最后一帧是保持段）。锚点 = 静态图的底边中点，和静态图切换不跳。
func idle(id: String) -> Dictionary:
	if not _idle.has(id):
		var r := {}
		for k in ["jing", "te", "dong"]:
			var a := _load_anim("res://assets/kit/idle/%s_%s" % [id, k])
			if not a.is_empty():
				r[k] = a
		_idle[id] = r
	return _idle[id]


## 撒娇动作：被点到时播一遍；没有素材返回空字典
func cute(id: String) -> Dictionary:
	if not _cute.has(id):
		_cute[id] = _load_anim("res://assets/kit/cute/%s" % id)
	return _cute[id]


func _load_anim(base: String) -> Dictionary:
	if not FileAccess.file_exists(base + ".json"):
		return {}
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(base + ".json"))
	var frames: Array = []
	for fr in d["frames"]:
		frames.append([Rect2(fr["x"], fr["y"], fr["w"], fr["h"]), Vector2(fr["ox"], fr["oy"])])
	return {"tex": load(base + ".png"), "fps": float(d["fps"]),
		"anchor": Vector2(d["anchor"][0], d["anchor"][1]), "frames": frames,
		"kind": String(d.get("kind", "loop")), "enter": int(d.get("enter", 0))}


## 图鉴里没救到的动物：同一张图压成一个颜色的剪影（保留轮廓和半透明边，不露五官花纹）
## small=true 给格子用缩略图（大小同 thumb），否则给大图用（大小同 tex）
func shadow(id: String, small: bool, col: Color) -> Texture2D:
	var key := "%s/%d/%s" % [id, int(small), col.to_html()]
	if not _shadow.has(key):
		var src: Texture2D = thumb(id) if small else tex(id)
		var img := src.get_image()
		if img.is_compressed():
			img.decompress()
		img.convert(Image.FORMAT_RGBA8)
		for y in img.get_height():
			for x in img.get_width():
				var a := img.get_pixel(x, y).a
				if a > 0.0:
					img.set_pixel(x, y, Color(col, a))
		var t := ImageTexture.create_from_image(img)
		t.set_size_override(src.get_size())
		_shadow[key] = t
	return _shadow[key]


## 点击判定用：图集 a 第 i 帧里的像素（帧内坐标）是否不透明
func frame_opaque_at(a: Dictionary, i: int, fx: int, fy: int) -> bool:
	var r: Rect2 = a["frames"][i][0]
	if fx < 0 or fy < 0 or fx >= int(r.size.x) or fy >= int(r.size.y):
		return false
	if not a.has("img"):
		var img: Image = (a["tex"] as Texture2D).get_image()
		if img.is_compressed():
			img.decompress()
		a["img"] = img
	return (a["img"] as Image).get_pixel(int(r.position.x) + fx, int(r.position.y) + fy).a > 0.5


## 点击判定用：像素是否不透明
func opaque_at(id: String, px: int, py: int) -> bool:
	if not _img.has(id):
		_img[id] = tex(id).get_image()
	var img: Image = _img[id]
	if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
		return false
	return img.get_pixel(px, py).a > 0.5
