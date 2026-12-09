extends Node
## 桌宠窗口：无边框长条，宽铺满屏幕可用区域、贴在任务栏上方，可置顶。
##   画面倍数（鼠标滚轮或设置页切换）决定窗口高度 = 290 × 倍数，范围见 dock.gd。
##   置顶默认关：关着时就是一个普通窗口，点别的窗口会被盖住，也不会变淡。
##   置顶开着时，鼠标移开 FADE_AFTER 秒后整窗变淡（可在设置里关掉）。变淡期间鼠标点得穿，能直接操作后面的桌面和窗口；
##   想回来用，把鼠标停在窗口范围里 WAKE_HOVER 秒不按键就恢复（路过、在后面点东西拖东西都不会唤回）。
##   开机自启写当前用户的 Run 注册表项，只在导出的正式包里可用（编辑器里跑的是 Godot 本体，不能写进去）。
## 设置存 user://window.cfg 的 [window] 段。
##
## 变淡的做法：场景（船舱+航行）包在一个 CanvasGroup 里整体合成后再降透明度，界面根节点单独降透明度，
## 窗口只在变淡期间打开逐像素透明和鼠标穿透，平时是普通不透明窗口。
## 鼠标穿透走 scripts/WinPass.cs 改系统窗口样式（工程因此带一个 C# 项目 NewArkAnimals.csproj，要先构建）。

signal changed

const CFG := "user://window.cfg"
const FADE_AFTER := 3.0      # 鼠标移开几秒后开始变淡
const FADE_ALPHA := 0.35     # 变淡后的不透明度
const FADE_SPEED := 2.5      # 每秒变化的不透明度
const WAKE_HOVER := 0.8      # 变淡后鼠标在窗口范围里停多久算“要回来用”
const RUN_KEY := "HKCU\\Software\\Microsoft\\Windows\\CurrentVersion\\Run"
const RUN_NAME := "ArkAnimals"

var scale := 2
var on_top := false
var fade := true
var world: CanvasGroup       # 场景层（main 建好后交过来）
var ui: Control              # 界面根节点
var alpha := 1.0
var _away := 0.0
var _hover := 0.0
var _pass := false           # 鼠标穿透开着（= 正在变淡或已变淡）
var _pass_api: RefCounted    # 系统级鼠标穿透，只在 Windows 的真实窗口上有
var _live := true            # false = 自测：不改真实窗口的边框/置顶、不变淡、不写设置文件


func setup(world_node: CanvasGroup, ui_root: Control, live: bool) -> void:
	world = world_node
	ui = ui_root
	_live = live
	var cf := ConfigFile.new()
	if cf.load(CFG) == OK:
		scale = int(cf.get_value("window", "scale", scale))
		on_top = bool(cf.get_value("window", "top", on_top))   # 旧版的 on_top 键（默认开）不再读
		fade = bool(cf.get_value("window", "fade", fade))
	if _live and OS.get_name() == "Windows":
		_pass_api = load("res://scripts/WinPass.cs").new()
	if _live:
		var win := get_window()
		win.borderless = true
		win.always_on_top = on_top
		set_scale(scale)


func _save() -> void:
	changed.emit()
	if not _live:
		return
	var cf := ConfigFile.new()
	cf.set_value("window", "scale", scale)
	cf.set_value("window", "top", on_top)
	cf.set_value("window", "fade", fade)
	cf.save(CFG)


# ---------------- 画面倍数 ----------------
func min_scale() -> int:
	return Dock.min_scale()


func max_scale() -> int:
	return Dock.max_scale()


## 窗口的位置和大小统一交给 Dock（scripts/dock.gd）：贴屏幕底、左右铺满，并一直守着
func set_scale(s: int) -> void:
	scale = Dock.apply(s)
	_save()


# ---------------- 置顶 / 变淡 ----------------
func set_on_top(on: bool) -> void:
	on_top = on
	_away = 0.0
	if _live:
		get_window().always_on_top = on
	_save()


func set_fade(on: bool) -> void:
	fade = on
	_away = 0.0
	_save()


func _process(delta: float) -> void:
	if world == null:
		return
	var win := get_window()
	var inside := Rect2i(win.position, win.size).has_point(DisplayServer.mouse_get_position())
	var back := inside                     # 鼠标算不算“回到窗口上”
	if inside and _pass:
		_hover = 0.0 if DisplayServer.mouse_get_button_state() != 0 else _hover + delta
		back = _hover >= WAKE_HOVER
	else:
		_hover = 0.0
	_away = 0.0 if back else _away + delta
	var target := FADE_ALPHA if fade and on_top and _live and _away >= FADE_AFTER else 1.0
	if is_equal_approx(alpha, target):
		return
	if target < alpha and alpha >= 1.0:
		_transparent(true)                 # 开始变淡前先打开逐像素透明和鼠标穿透
	alpha = 1.0 if back else move_toward(alpha, target, FADE_SPEED * delta)
	world.self_modulate.a = alpha
	ui.modulate.a = alpha
	if alpha >= 1.0:
		_transparent(false)


func _transparent(on: bool) -> void:
	get_viewport().transparent_bg = on
	DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_TRANSPARENT, on, get_window().get_window_id())
	if _pass_api:    # 放在引擎改完窗口样式之后：引擎每次改标志都会把扩展样式整个重写
		_pass_api.Set(DisplayServer.window_get_native_handle(DisplayServer.WINDOW_HANDLE, get_window().get_window_id()), on)
	_pass = on


# ---------------- 开机自启（Windows 正式包） ----------------
static func autostart_supported() -> bool:
	return OS.get_name() == "Windows" and not OS.has_feature("editor")


static func autostart_on() -> bool:
	if not autostart_supported():
		return false
	return OS.execute("reg", ["query", RUN_KEY, "/v", RUN_NAME]) == 0


static func set_autostart(on: bool) -> bool:
	if not autostart_supported():
		return false
	var args := ["add", RUN_KEY, "/v", RUN_NAME, "/t", "REG_SZ", "/d", "\"%s\"" % OS.get_executable_path(), "/f"] if on \
		else ["delete", RUN_KEY, "/v", RUN_NAME, "/f"]
	return OS.execute("reg", args) == 0
