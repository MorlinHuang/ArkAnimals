extends Node2D
## 小像素特效：heart 抚摸爱心 / sparkle 进出门闪光 / zzz 睡觉 / crumb 吃东西碎屑 / coin 收金币 +n

const ICON_COIN := preload("res://assets/kit/icons/coin.png")

var kind := "heart"
var t := 0.0
var life := 0.8
var parts: Array = []
var text := ""
var font: Font

const HEART := ["0110110", "1111111", "1111111", "0111110", "0011100", "0001000"]
const ZED := ["1111", "0010", "0100", "1111"]


func setup(_kind: String, at: Vector2, _text := "") -> void:
	kind = _kind
	text = _text
	position = at.round()
	match kind:
		"sparkle":
			life = 0.5
			for i in 8:
				var a := TAU * i / 8.0
				parts.append(Vector2(cos(a), sin(a)))
		"zzz":
			life = 1.6
		"crumb":
			life = 0.5
			for i in 4:
				parts.append(Vector2(randf_range(-6, 6), randf_range(-8, -3)))
		"coin":
			life = 1.0
			font = load("res://assets/kit/font/fusion-pixel-12px-proportional-zh_hans.otf.woff2")


func _process(delta: float) -> void:
	t += delta
	if t >= life:
		queue_free()
		return
	queue_redraw()


func _px(rows: Array, ox: int, oy: int, col: Color) -> void:
	for r in rows.size():
		for c in rows[r].length():
			if rows[r][c] == "1":
				draw_rect(Rect2(ox + c, oy + r, 1, 1), col)


func _draw() -> void:
	var k := t / life
	match kind:
		"heart":
			var y := -int(k * 12.0)
			_px(HEART, -3, y - 3, Color(0.93, 0.27, 0.38, 1.0 - k * k))
			draw_rect(Rect2(-2, y - 2, 1, 1), Color(1, 1, 1, 1.0 - k))
		"sparkle":
			for d in parts:
				var p: Vector2 = (d * (4.0 + k * 14.0)).round()
				draw_rect(Rect2(p.x, p.y, 1, 1), Color(1.0, 0.95, 0.6, 1.0 - k))
				if k < 0.5:
					draw_rect(Rect2(p.x - 1, p.y, 3, 1), Color(1, 1, 0.85, 0.6 - k))
		"zzz":
			var a := 1.0 - k
			_px(ZED, int(k * 6.0), -int(k * 12.0), Color(0.95, 0.97, 1.0, a))
			if k > 0.3:
				_px(["111", "010", "111"], int(k * 6.0) + 5, -int(k * 12.0) - 5, Color(0.95, 0.97, 1.0, a * 0.8))
		"crumb":
			for d in parts:
				var p: Vector2 = (d * (0.4 + k)).round() + Vector2(0, int(k * k * 8.0))
				draw_rect(Rect2(p.x, p.y, 1, 1), Color(0.85, 0.65, 0.35, 1.0 - k))
		"coin":
			var y := -int(k * 14.0)
			var a := 1.0 if k < 0.6 else (1.0 - k) / 0.4
			draw_texture(ICON_COIN, Vector2(-16, y - 11), Color(1, 1, 1, a))
			draw_string_outline(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 2, Color(0.23, 0.14, 0.08, a))
			draw_string(font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1.0, 0.86, 0.3, a))
