extends RefCounted
## 船舱背景加宽：窗口比 960 宽时，把 960 宽的窗景/墙面/地板图拼成窗口那么宽。
## 梯子留在最左、舱门留在最右，中间按“开间”（两根立柱之间带一扇窗的一段）往里加；
## 不够一个开间的零头，摊到各开间里窗框和立柱之间的木板上（每处多重复几列，看不出来）。
## 横梁以上（吊灯那一条）和横梁以下立柱位置不一样，所以分上下两条各自拼。
## 接缝和可重复列由云桌面 tools/cabin_wide.py 对六套墙面、地板一起算出来。

const BASE_W := 960
const SPLIT := 50                       # 这一行以上算上条
const LO_SEAM := [374, 499, 620]        # 下条：两个开间 [374,499) [499,620)，三处接缝互相能接
const UP_SEAM := [379, 503, 629]        # 上条：[379,503) 没灯，[503,629) 有灯
const LO_STRETCH := [218, 256, 352, 391, 476, 511, 596, 635, 725, 766, 850]
const UP_STRETCH := [273, 340, 440, 458, 588, 675, 704, 810]


## 输出第 x 列取原图哪一列
static func col_map(width: int, seam: Array, stretch: Array) -> PackedInt32Array:
	var extra := maxi(0, width - BASE_W)
	var bays := [[seam[0], seam[1]], [seam[1], seam[2]]]
	var seq := PackedInt32Array()
	for c in seam[2]:
		seq.append(c)
	var k := 0
	while extra >= bays[k % 2][1] - bays[k % 2][0]:
		for c in range(bays[k % 2][0], bays[k % 2][1]):
			seq.append(c)
		extra -= bays[k % 2][1] - bays[k % 2][0]
		k += 1
	for c in range(seam[2], BASE_W):
		seq.append(c)
	var spots := PackedInt32Array()
	for i in seq.size():
		if stretch.has(seq[i]):
			spots.append(i)
	var add := {}
	for j in extra:
		var i := spots[j % spots.size()]
		add[i] = int(add.get(i, 0)) + 1
	var out := PackedInt32Array()
	for i in seq.size():
		for _n in 1 + int(add.get(i, 0)):
			out.append(seq[i])
	return out


static func _blit(dst: Image, src: Image, map: PackedInt32Array, y0: int, y1: int) -> void:
	var x := 0
	while x < map.size():
		var n := 1
		while x + n < map.size() and map[x + n] == map[x] + n:
			n += 1
		dst.blit_rect(src, Rect2i(map[x], y0, n, y1 - y0), Vector2i(x, y0))
		x += n


## two_bands=true 给墙面用（上下两条各自拼），窗景和地板整张跟下条走。
## 墙面图往上加高过（top_extra 行，见云桌面 tools/wall_tall.py），上条的分界跟着往下挪。
static func widen(tex: Texture2D, width: int, two_bands: bool, top_extra := 0) -> Texture2D:
	if width <= BASE_W:
		return tex
	var src := tex.get_image()
	if src.is_compressed():
		src.decompress()
	src.convert(Image.FORMAT_RGBA8)
	var h := src.get_height()
	var dst := Image.create(width, h, false, Image.FORMAT_RGBA8)
	var lo := col_map(width, LO_SEAM, LO_STRETCH)
	if two_bands:
		_blit(dst, src, col_map(width, UP_SEAM, UP_STRETCH), 0, SPLIT + top_extra)
		_blit(dst, src, lo, SPLIT + top_extra, h)
	else:
		_blit(dst, src, lo, 0, h)
	return ImageTexture.create_from_image(dst)
