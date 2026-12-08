using System;
using System.Runtime.InteropServices;
using Godot;

/// <summary>
/// 窗口鼠标穿透（Windows）：给窗口加上「分层 + 穿透」两个扩展样式，鼠标事件直接落到后面的程序上。
/// 引擎自带的 WINDOW_FLAG_MOUSE_PASSTHROUGH 在 Windows 上只给本进程自己的窗口让路，点不到别的程序，所以这里直接改系统样式。
/// 由 desk_window.gd 在窗口变淡 / 恢复时调用。
/// </summary>
public partial class WinPass : RefCounted
{
    private const int GwlExStyle = -20;
    private const long WsExLayered = 0x80000;
    private const long WsExTransparent = 0x20;
    private const uint LwaAlpha = 2;

    [DllImport("user32.dll", EntryPoint = "GetWindowLongPtrW")]
    private static extern IntPtr GetWindowLongPtr(IntPtr hWnd, int index);

    [DllImport("user32.dll", EntryPoint = "SetWindowLongPtrW")]
    private static extern IntPtr SetWindowLongPtr(IntPtr hWnd, int index, IntPtr value);

    [DllImport("user32.dll")]
    private static extern bool SetLayeredWindowAttributes(IntPtr hWnd, uint key, byte alpha, uint flags);

    public void Set(long hwnd, bool on)
    {
        var h = new IntPtr(hwnd);
        long ex = GetWindowLongPtr(h, GwlExStyle).ToInt64();
        ex = on ? ex | WsExLayered | WsExTransparent : ex & ~(WsExLayered | WsExTransparent);
        SetWindowLongPtr(h, GwlExStyle, new IntPtr(ex));
        if (on)
        {
            SetLayeredWindowAttributes(h, 0, 255, LwaAlpha);   // 分层窗口要给一次整体不透明度才会显示；画面本身的淡由游戏自己画
        }
    }
}
