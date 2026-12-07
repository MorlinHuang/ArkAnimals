extends Node
## 动物配置表：data/animals.json（由云桌面 tools/build_godot_assets.py 生成）
## 走路帧图集：assets/kit/walk/<id>.png + .json（frametrim 格式：逐帧裁紧 + 偏移 + 锚点=脚底）

const CONTINENTS: Array[String] = ["萌宠", "亚洲", "欧洲", "非洲", "美洲", "澳洲"]

var list: Array = []
var by_id: Dictionary = {}
var _tex: Dictionary = {}
var _thumb: Dictionary = {}
var _img: Dictionary = {}
var _walk: Dictionary = {}


func _ready() -> void:
	var f := FileAccess.open("res://data/animals.json", FileAccess.READ)
	list = JSON.parse_string(f.get_as_text())
	for a in list:
		for k in ["tier", "cost", "w", "h"]:
			a[k] = int(a[k])
		a["speed"] = float(a["speed"])
		by_id[a["id"]] = a


func tex(id: String) -> Texture2D:
	if not _tex.has(id):
		_tex[id] = load("res://assets/animals/%s.png" % id)
	return _tex[id]


func thumb(id: String) -> Texture2D:
	if not _thumb.has(id):
		_thumb[id] = load("res://assets/thumbs/%s.png" % id)
	return _thumb[id]


## 走路动画：{tex, fps, anchor:Vector2, frames:[Rect2 区域, Vector2 偏移]}；没有素材返回空字典
func walk(id: String) -> Dictionary:
	if _walk.has(id):
		return _walk[id]
	var w := {}
	var jp := "res://assets/kit/walk/%s.json" % id
	if FileAccess.file_exists(jp):
		var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(jp))
		var frames: Array = []
		for fr in d["frames"]:
			frames.append([Rect2(fr["x"], fr["y"], fr["w"], fr["h"]), Vector2(fr["ox"], fr["oy"])])
		w = {"tex": load("res://assets/kit/walk/%s.png" % id), "fps": float(d["fps"]),
			"anchor": Vector2(d["anchor"][0], d["anchor"][1]), "frames": frames}
	_walk[id] = w
	return w


## 点击判定用：像素是否不透明
func opaque_at(id: String, px: int, py: int) -> bool:
	if not _img.has(id):
		_img[id] = tex(id).get_image()
	var img: Image = _img[id]
	if px < 0 or py < 0 or px >= img.get_width() or py >= img.get_height():
		return false
	return img.get_pixel(px, py).a > 0.5
