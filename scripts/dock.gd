extends Node
## 贴底（自动加载名 Dock，排在最前面）：窗口一出现就铺满屏幕可用宽度、贴在任务栏上方，之后一直守着。
##   放在自动加载最前面，是为了在加载素材之前就摆好位置。引擎启动到这里之前还有一秒多，
##   所以工程设置里把窗口初始位置定在屏幕外（display/window/size/initial_position），不在屏幕中间露面。
##   每秒核对一次：分辨率、缩放比例、任务栏变了，或窗口被系统挪走，就重新贴回去。
##   自测（--autotest）不守位置，自测脚本要自己改窗口大小。
##   从编辑器运行且开着“内嵌游戏”时，窗口归编辑器管，贴不了底：要在编辑器“游戏”页签里关掉内嵌。

const VIEW_W := 960
const VIEW_H := 290
const CFG := "user://window.cfg"

var scale := 2
var live := false            # 正式运行：开机就贴底并一直守着
var _t := 0.0


func _enter_tree() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--autotest="):
			return
	if Engine.is_embedded_in_editor():
		push_warning("游戏被内嵌在编辑器里，无法贴到屏幕底部。请在编辑器顶部“游戏”页签的菜单里关掉“下次运行时内嵌游戏”。")
		return
	live = true
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		scale = int(cf.get_value("window", "scale", scale))
	var win := get_window()
	win.borderless = true
	win.current_screen = DisplayServer.get_primary_screen()   # 工程设置里窗口初始位置在屏幕外，先落到主屏再贴底
	apply(scale)


func _screen() -> Rect2i:
	return DisplayServer.screen_get_usable_rect(get_window().current_screen)


## 三档：窗口高度 = 290 × 1/2/3，受屏幕大小限制
func min_scale() -> int:
	return 1


func max_scale() -> int:
	var r := _screen()
	return clampi(mini(r.size.x / VIEW_W, r.size.y / VIEW_H), 1, 3)


## 房间的逻辑宽度 = 最小一档（1 倍）时一屏的宽度。放大后窗口只看到其中一段，左右不会超出这个范围
func world_w() -> int:
	return maxi(VIEW_W, _screen().size.x)


## 窗口应该在的位置：所在屏幕的可用区域（不含任务栏）底部，左右铺满
func target() -> Rect2i:
	var r := _screen()
	var h := VIEW_H * scale
	return Rect2i(r.position.x, r.end.y - h, r.size.x, h)


func apply(s: int) -> int:
	scale = clampi(s, min_scale(), max_scale())
	var win := get_window()
	if win.mode != Window.MODE_WINDOWED:
		win.mode = Window.MODE_WINDOWED
	var t := target()
	win.size = t.size
	win.position = t.position
	return scale


func _process(delta: float) -> void:
	if not live:
		return
	_t += delta
	if _t < 1.0:
		return
	_t = 0.0
	var win := get_window()
	if win.mode != Window.MODE_WINDOWED or Rect2i(win.position, win.size) != target():
		apply(scale)
