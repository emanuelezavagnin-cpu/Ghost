@echo off
:: Ghost v1.1 — Un regalo da Emanuele Zavagnin · Windows, Android & iOS (Chiavi in Mano · MIT)
:: Creato e offerto in regalo da: Emanuele Zavagnin (2026)
:: License: MIT (Free & Open Source)
:: Zero API keys - 1-Click Desktop Shortcut, Android/iOS Export & GitHub Kit
chcp 65001 >nul
title Ghost - Un regalo da Emanuele Zavagnin (v1.1 · Windows, Android & iOS)
set "SELF=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -STA -Command "$c = (Get-Content -LiteralPath $env:SELF -Raw -Encoding UTF8) -split ('###PS_' + 'START###'), 2; Invoke-Expression $c[1]"
if errorlevel 1 pause
exit /b
###PS_START###

Add-Type -TypeDefinition @'
using System;
using System.Text;
using System.Runtime.InteropServices;
using System.Threading;

public class GhostWinController {
    delegate bool EnumWindowsProc(IntPtr hWnd, IntPtr lParam);

    [DllImport("user32.dll")]
    static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    [DllImport("user32.dll")]
    static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern bool BringWindowToTop(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    static extern bool IsZoomed(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern bool IsWindow(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern bool IsWindowVisible(IntPtr hWnd);

    [DllImport("user32.dll")]
    static extern bool EnumWindows(EnumWindowsProc lpEnumFunc, IntPtr lParam);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    static extern int GetClassName(IntPtr hWnd, StringBuilder lpClassName, int nMaxCount);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    static extern int GetWindowText(IntPtr hWnd, StringBuilder lpString, int nMaxCount);

    [DllImport("user32.dll", CharSet = CharSet.Auto)]
    static extern int GetWindowTextLength(IntPtr hWnd);

    [DllImport("user32.dll", SetLastError = true)]
    static extern int GetWindowLong(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll")]
    static extern uint GetWindowThreadProcessId(IntPtr hWnd, IntPtr lpdwProcessId);

    [DllImport("user32.dll")]
    static extern bool AttachThreadInput(uint idAttach, uint idAttachTo, bool fAttach);

    [DllImport("user32.dll")]
    static extern bool PostMessage(IntPtr hWnd, uint Msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll")]
    static extern bool LockWorkStation();

    [DllImport("kernel32.dll")]
    static extern uint GetCurrentThreadId();

    [DllImport("kernel32.dll")]
    static extern IntPtr GetConsoleWindow();

    [DllImport("dwmapi.dll")]
    static extern int DwmGetWindowAttribute(IntPtr hwnd, int dwAttribute, out int pvAttribute, int cbAttribute);

    const byte VK_LWIN  = 0x5B;
    const byte VK_SHIFT = 0x10;
    const byte VK_CTRL  = 0x11;
    const byte VK_MENU  = 0x12;
    const byte VK_TAB   = 0x09;
    const byte VK_LEFT  = 0x25;
    const byte VK_RIGHT = 0x27;
    const byte VK_D     = 0x44;
    const byte VK_S     = 0x53;

    const uint KEYEVENTF_EXTENDEDKEY = 0x0001;
    const uint KEYEVENTF_KEYUP       = 0x0002;
    const uint WM_CLOSE              = 0x0010;
    const int  SW_MAXIMIZE           = 3;
    const int  SW_MINIMIZE           = 6;
    const int  SW_RESTORE            = 9;
    const int  GWL_EXSTYLE           = -20;
    const int  WS_EX_TOOLWINDOW      = 0x00000080;
    const int  DWMWA_CLOAKED         = 14;

    static IntPtr lastTargetWindow = IntPtr.Zero;

    static string ReadWindowTitle(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return "";
        StringBuilder sb = new StringBuilder(512);
        GetWindowText(hWnd, sb, sb.Capacity);
        return sb.ToString();
    }

    static bool IsCloaked(IntPtr hWnd) {
        try {
            int cloaked = 0;
            int hr = DwmGetWindowAttribute(hWnd, DWMWA_CLOAKED, out cloaked, sizeof(int));
            return hr == 0 && cloaked != 0;
        } catch {
            return false;
        }
    }

    static bool IsSystemShellWindow(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return true;
        StringBuilder sb = new StringBuilder(256);
        GetClassName(hWnd, sb, sb.Capacity);
        string cls = sb.ToString();
        return cls == "Shell_TrayWnd"
            || cls == "Shell_SecondaryTrayWnd"
            || cls == "Progman"
            || cls == "WorkerW"
            || cls == "NotifyIconOverflowWindow"
            || cls == "TaskListThumbnailWnd";
    }

    static bool IsGhostWindow(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return false;
        if (hWnd == GetConsoleWindow()) return true;
        string title = ReadWindowTitle(hWnd);
        if (string.IsNullOrEmpty(title)) return false;
        return title.IndexOf("Ghost —", StringComparison.OrdinalIgnoreCase) >= 0
            || title.IndexOf("Ghost -", StringComparison.OrdinalIgnoreCase) >= 0;
    }

    static bool IsEligibleTargetWindow(IntPtr hWnd) {
        if (hWnd == IntPtr.Zero) return false;
        if (!IsWindow(hWnd) || !IsWindowVisible(hWnd)) return false;
        if (IsSystemShellWindow(hWnd) || IsGhostWindow(hWnd)) return false;
        if (IsCloaked(hWnd)) return false;
        int exStyle = GetWindowLong(hWnd, GWL_EXSTYLE);
        if ((exStyle & WS_EX_TOOLWINDOW) != 0) return false;
        if (GetWindowTextLength(hWnd) <= 0) return false;
        return true;
    }

    public static void TrackForegroundWindow() {
        IntPtr fg = GetForegroundWindow();
        if (IsEligibleTargetWindow(fg)) {
            lastTargetWindow = fg;
        }
    }

    static IntPtr FindTopZOrderTargetWindow() {
        IntPtr bestNonMinimized = IntPtr.Zero;
        IntPtr bestAny = IntPtr.Zero;
        EnumWindows(delegate(IntPtr hWnd, IntPtr lParam) {
            if (!IsEligibleTargetWindow(hWnd)) return true;
            if (bestAny == IntPtr.Zero) bestAny = hWnd;
            if (!IsIconic(hWnd)) {
                bestNonMinimized = hWnd;
                return false;
            }
            return true;
        }, IntPtr.Zero);
        return bestNonMinimized != IntPtr.Zero ? bestNonMinimized : bestAny;
    }

    static IntPtr ResolveTargetWindow() {
        IntPtr fg = GetForegroundWindow();
        if (IsEligibleTargetWindow(fg)) {
            lastTargetWindow = fg;
            return fg;
        }
        if (IsEligibleTargetWindow(lastTargetWindow)) {
            return lastTargetWindow;
        }
        lastTargetWindow = FindTopZOrderTargetWindow();
        return lastTargetWindow;
    }

    static bool FocusWindow(IntPtr target) {
        if (target == IntPtr.Zero || !IsWindow(target)) return false;
        if (IsIconic(target)) {
            ShowWindow(target, SW_RESTORE);
        }
        IntPtr fg = GetForegroundWindow();
        if (fg == target) return true;

        uint curThread = GetCurrentThreadId();
        uint fgThread = (fg != IntPtr.Zero) ? GetWindowThreadProcessId(fg, IntPtr.Zero) : 0;
        uint tgtThread = GetWindowThreadProcessId(target, IntPtr.Zero);
        bool attachedFg = false;
        bool attachedTgt = false;

        try {
            if (fgThread != 0 && fgThread != curThread) {
                attachedFg = AttachThreadInput(curThread, fgThread, true);
            }
            if (tgtThread != 0 && tgtThread != curThread && tgtThread != fgThread) {
                attachedTgt = AttachThreadInput(curThread, tgtThread, true);
            }
            BringWindowToTop(target);
            SetForegroundWindow(target);
        } finally {
            if (attachedTgt) AttachThreadInput(curThread, tgtThread, false);
            if (attachedFg) AttachThreadInput(curThread, fgThread, false);
        }
        Thread.Sleep(90);
        return GetForegroundWindow() == target;
    }

    static bool EnsureTargetFocused() {
        IntPtr target = ResolveTargetWindow();
        if (target == IntPtr.Zero) return false;
        if (GetForegroundWindow() != target) {
            FocusWindow(target);
        }
        return true;
    }

    public static string GetTargetWindowTitle() {
        IntPtr target = ResolveTargetWindow();
        if (target == IntPtr.Zero) return "";
        return ReadWindowTitle(target);
    }

    public static string GetActiveWindowTitle() {
        return GetTargetWindowTitle();
    }

    public static void WinCombo(byte vk, bool extendedKey) {
        uint flag = extendedKey ? KEYEVENTF_EXTENDEDKEY : 0;
        keybd_event(VK_LWIN, 0, KEYEVENTF_EXTENDEDKEY, UIntPtr.Zero);
        Thread.Sleep(45);
        keybd_event(vk, 0, flag, UIntPtr.Zero);
        Thread.Sleep(65);
        keybd_event(vk, 0, flag | KEYEVENTF_KEYUP, UIntPtr.Zero);
        Thread.Sleep(45);
        keybd_event(VK_LWIN, 0, KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP, UIntPtr.Zero);
    }

    public static bool CtrlCombo(byte vk) {
        if (!EnsureTargetFocused()) return false;
        keybd_event(VK_CTRL, 0, 0, UIntPtr.Zero);
        Thread.Sleep(40);
        keybd_event(vk, 0, 0, UIntPtr.Zero);
        Thread.Sleep(60);
        keybd_event(vk, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
        Thread.Sleep(40);
        keybd_event(VK_CTRL, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
        return true;
    }

    public static void SendKey(byte vk, int repeat, bool extendedKey = false) {
        uint flag = extendedKey ? KEYEVENTF_EXTENDEDKEY : 0;
        for (int i = 0; i < repeat; i++) {
            keybd_event(vk, 0, flag, UIntPtr.Zero);
            Thread.Sleep(35);
            keybd_event(vk, 0, flag | KEYEVENTF_KEYUP, UIntPtr.Zero);
            Thread.Sleep(35);
        }
    }

    public static void OpenSlot(int digit) {
        if (digit < 0 || digit > 9) return;
        WinCombo((byte)(0x30 + digit), false);
    }

    public static void ShowDesktop() { WinCombo(VK_D, false); }
    public static void TaskView()    { WinCombo(VK_TAB, false); }

    public static bool SnapLeft() {
        if (!EnsureTargetFocused()) return false;
        WinCombo(VK_LEFT, true);
        return true;
    }

    public static bool SnapRight() {
        if (!EnsureTargetFocused()) return false;
        WinCombo(VK_RIGHT, true);
        return true;
    }

    public static void SwitchWindow() {
        IntPtr fg = GetForegroundWindow();
        if (IsGhostWindow(fg)) {
            IntPtr target = ResolveTargetWindow();
            if (target != IntPtr.Zero) {
                FocusWindow(target);
                return;
            }
        }
        keybd_event(VK_MENU, 0, 0, UIntPtr.Zero);
        Thread.Sleep(45);
        keybd_event(VK_TAB, 0, 0, UIntPtr.Zero);
        Thread.Sleep(65);
        keybd_event(VK_TAB, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
        Thread.Sleep(45);
        keybd_event(VK_MENU, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
    }

    public static void Screenshot() {
        keybd_event(VK_LWIN, 0, KEYEVENTF_EXTENDEDKEY, UIntPtr.Zero);
        Thread.Sleep(35);
        keybd_event(VK_SHIFT, 0, 0, UIntPtr.Zero);
        Thread.Sleep(35);
        keybd_event(VK_S, 0, 0, UIntPtr.Zero);
        Thread.Sleep(65);
        keybd_event(VK_S, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
        Thread.Sleep(35);
        keybd_event(VK_SHIFT, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
        Thread.Sleep(35);
        keybd_event(VK_LWIN, 0, KEYEVENTF_EXTENDEDKEY | KEYEVENTF_KEYUP, UIntPtr.Zero);
    }

    public static bool MinimizeActive() {
        IntPtr target = ResolveTargetWindow();
        if (target == IntPtr.Zero) return false;
        return ShowWindow(target, SW_MINIMIZE);
    }

    public static bool ToggleMaximizeActive() {
        IntPtr target = ResolveTargetWindow();
        if (target == IntPtr.Zero) return false;
        bool wasZoomed = IsZoomed(target);
        FocusWindow(target);
        return ShowWindow(target, wasZoomed ? SW_RESTORE : SW_MAXIMIZE);
    }

    public static bool CloseActive() {
        IntPtr target = ResolveTargetWindow();
        if (target == IntPtr.Zero) return false;
        bool ok = PostMessage(target, WM_CLOSE, IntPtr.Zero, IntPtr.Zero);
        if (ok && target == lastTargetWindow) {
            lastTargetWindow = IntPtr.Zero;
        }
        return ok;
    }

    public static bool LockPC() {
        return LockWorkStation();
    }
}
'@

$html = @'
<!DOCTYPE html>
<html lang="it">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover" />
  <meta name="apple-mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
  <meta name="apple-mobile-web-app-title" content="Ghost" />
  <meta name="theme-color" content="#09090B" />
  <link rel="icon" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'%3E%3Crect width='64' height='64' rx='14' fill='%2309090B'/%3E%3Ctext x='32' y='44' text-anchor='middle' fill='%23FFFFFF' font-family='Arial' font-weight='900' font-size='36'%3EG%3C/text%3E%3Ccircle cx='50' cy='50' r='6' fill='%23E1252C'/%3E%3C/svg%3E" />
  <title>Ghost — Un regalo da Emanuele Zavagnin</title>
  <style>
    :root {
      --white: #FFFFFF;
      --surface: #FAFAFB;
      --panel: #F3F3F5;
      --panel-hover: #EAEAEF;
      --black: #09090B;
      --obsidian: #141418;
      --charcoal: #222228;
      --muted: #52525B;
      --muted-light: #71717A;
      --border: #E4E4E9;
      --border-dark: #18181D;
      --red: #CC1D24;
      --red-bright: #E1252C;
      --red-dark: #9E141A;
      --red-soft: #FDF2F2;
      --red-border: #F8C9CB;
      --shadow-sm: 0 2px 8px rgba(9, 9, 11, 0.05);
      --shadow-md: 0 10px 28px rgba(9, 9, 11, 0.12);
      --shadow-red: 0 8px 24px rgba(204, 29, 36, 0.28);
      --sat: env(safe-area-inset-top, 0px);
      --sab: env(safe-area-inset-bottom, 0px);
    }

    * { box-sizing: border-box; margin: 0; padding: 0; }

    html, body {
      height: 100%;
      background: var(--panel);
      color: var(--black);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "SF Pro Display", Roboto, Helvetica, Arial, sans-serif;
      -webkit-font-smoothing: antialiased;
      -webkit-tap-highlight-color: transparent;
      overscroll-behavior-y: none;
    }

    body {
      height: 100dvh;
      display: flex;
      flex-direction: column;
      overflow: hidden;
    }

    button, input, select, textarea { font-family: inherit; color: inherit; }
    button { cursor: pointer; }
    .hidden { display: none !important; }
    .mono { font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; }

    .scroll::-webkit-scrollbar { width: 6px; height: 6px; }
    .scroll::-webkit-scrollbar-track { background: transparent; }
    .scroll::-webkit-scrollbar-thumb { background: #CFCFD6; border-radius: 999px; }
    .scroll::-webkit-scrollbar-thumb:hover { background: var(--black); }

    /* ==================== TOP ACCENT & HEADER ==================== */
    .top-stripe {
      height: 3px;
      width: 100%;
      background: linear-gradient(90deg, var(--black) 0%, var(--red) 45%, var(--red-bright) 60%, var(--black) 100%);
      flex-shrink: 0;
    }

    header {
      flex-shrink: 0;
      background: var(--white);
      border-bottom: 1.5px solid var(--border);
      padding: max(10px, var(--sat)) 20px 10px 20px;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      z-index: 20;
      box-shadow: 0 1px 4px rgba(9, 9, 11, 0.04);
    }

    .brand {
      display: flex;
      align-items: center;
      gap: 11px;
      min-width: 0;
    }

    .logo {
      width: 40px;
      height: 40px;
      border-radius: 11px;
      background: linear-gradient(145deg, var(--charcoal) 0%, var(--black) 100%);
      color: var(--white);
      display: flex;
      align-items: center;
      justify-content: center;
      font-weight: 900;
      font-size: 18px;
      letter-spacing: -0.05em;
      position: relative;
      flex-shrink: 0;
      border: 1.5px solid var(--black);
      box-shadow: 0 4px 12px rgba(9, 9, 11, 0.22);
    }

    .logo::after {
      content: "";
      position: absolute;
      bottom: 4px;
      right: 4px;
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--red-bright);
      box-shadow: 0 0 8px rgba(225, 37, 44, 0.8);
    }

    .brand-row {
      display: flex;
      align-items: center;
      gap: 7px;
      flex-wrap: wrap;
    }

    .brand h1 {
      font-size: 17px;
      font-weight: 900;
      letter-spacing: -0.03em;
      color: var(--black);
    }

    .brand-sub {
      font-size: 11px;
      color: var(--muted);
      font-weight: 500;
      margin-top: 1px;
    }

    .host-badge {
      display: inline-flex;
      align-items: center;
      gap: 5px;
      padding: 2px 9px;
      border-radius: 999px;
      font-size: 10.5px;
      font-weight: 700;
      background: var(--red-soft);
      color: var(--red-dark);
      border: 1px solid var(--red-border);
    }

    .host-dot {
      width: 6px;
      height: 6px;
      border-radius: 50%;
      background: var(--red);
    }
    .host-badge.connected {
      background: var(--black);
      color: var(--white);
      border-color: var(--black);
    }
    .host-badge.connected .host-dot {
      background: var(--red-bright);
      box-shadow: 0 0 6px var(--red-bright);
    }

    .timer-pill {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 3px 10px;
      border-radius: 999px;
      background: var(--red);
      color: var(--white);
      font-size: 11.5px;
      font-weight: 800;
      box-shadow: 0 3px 10px rgba(204, 29, 36, 0.32);
    }

    .timer-pill button {
      background: rgba(9, 9, 11, 0.28);
      border: none;
      color: var(--white);
      width: 18px;
      height: 18px;
      border-radius: 50%;
      font-size: 12px;
      line-height: 1;
      display: inline-flex;
      align-items: center;
      justify-content: center;
    }
    .timer-pill button:hover { background: var(--black); }

    .tabs {
      display: inline-flex;
      background: var(--panel);
      padding: 4px;
      border-radius: 12px;
      border: 1px solid var(--border);
      gap: 4px;
    }

    .tab-btn {
      border: none;
      background: transparent;
      color: var(--muted);
      padding: 7px 14px;
      border-radius: 9px;
      font-size: 12px;
      font-weight: 700;
      letter-spacing: -0.01em;
      transition: all 0.16s ease;
    }
    .tab-btn:hover { color: var(--black); }
    .tab-btn.active {
      background: var(--black);
      color: var(--white);
      box-shadow: 0 3px 8px rgba(9, 9, 11, 0.2);
    }

    .header-right {
      display: flex;
      align-items: center;
      gap: 8px;
    }

    .lang-group {
      display: inline-flex;
      background: var(--panel);
      padding: 3px;
      border-radius: 10px;
      border: 1px solid var(--border);
      gap: 2px;
    }

    .lang-btn {
      border: none;
      background: transparent;
      color: var(--muted);
      padding: 5px 8px;
      border-radius: 7px;
      font-size: 11px;
      font-weight: 800;
      min-width: 30px;
      transition: all 0.15s ease;
    }
    .lang-btn:hover { color: var(--black); }
    .lang-btn.active {
      background: var(--red);
      color: var(--white);
    }

    .icon-btn {
      width: 36px;
      height: 36px;
      border-radius: 10px;
      border: 1.5px solid var(--border);
      background: var(--white);
      color: var(--black);
      display: inline-flex;
      align-items: center;
      justify-content: center;
      transition: all 0.15s ease;
    }
    .icon-btn:hover { border-color: var(--black); background: var(--black); color: var(--white); }

    .quit-btn {
      height: 36px;
      padding: 0 13px;
      border-radius: 10px;
      border: 1.5px solid var(--red);
      background: var(--red-soft);
      color: var(--red-dark);
      font-size: 12px;
      font-weight: 800;
      transition: all 0.15s ease;
    }
    .quit-btn:hover { background: var(--red); color: var(--white); }

    /* ==================== MAIN WORKSPACE ==================== */
    main {
      flex: 1;
      min-height: 0;
      overflow: hidden;
    }

    #view-assistant {
      display: flex;
      height: 100%;
    }

    .studio-col {
      width: 424px;
      flex-shrink: 0;
      background: var(--white);
      border-right: 1.5px solid var(--border);
      display: flex;
      flex-direction: column;
      overflow-y: auto;
    }

    .orb-panel {
      padding: 18px 18px 16px;
      border-bottom: 1px solid var(--border);
      display: flex;
      flex-direction: column;
      align-items: center;
      text-align: center;
      background: linear-gradient(180deg, var(--white) 0%, var(--surface) 100%);
    }

    .voice-hud {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      padding: 7px 11px;
      border-radius: 10px;
      background: var(--white);
      border: 1.5px solid var(--border);
      margin-bottom: 16px;
      font-size: 11.5px;
      font-weight: 700;
      box-shadow: var(--shadow-sm);
    }

    .hud-left {
      display: flex;
      align-items: center;
      gap: 8px;
      min-width: 0;
    }

    .hud-dot {
      width: 8px;
      height: 8px;
      border-radius: 50%;
      background: var(--black);
      flex-shrink: 0;
    }
    .hud-dot.listening {
      background: var(--red-bright);
      animation: dot-pulse 1s infinite;
    }
    .hud-dot.speaking {
      background: var(--red);
    }

    .hud-locale {
      padding: 2px 7px;
      border-radius: 6px;
      background: var(--black);
      color: var(--white);
      font-size: 10px;
      font-weight: 700;
      flex-shrink: 0;
    }

    @keyframes dot-pulse {
      0%, 100% { opacity: 1; transform: scale(1); }
      50% { opacity: 0.35; transform: scale(1.35); }
    }

    @keyframes orb-breathe {
      0%, 100% { transform: scale(1); box-shadow: 0 0 0 3px rgba(204, 29, 36, 0.24), 0 12px 30px rgba(9, 9, 11, 0.24); }
      50% { transform: scale(1.03); box-shadow: 0 0 0 7px rgba(204, 29, 36, 0.12), 0 16px 38px rgba(9, 9, 11, 0.32); }
    }

    @keyframes orb-listen {
      0%, 100% { transform: scale(1); box-shadow: 0 0 0 0 rgba(225, 37, 44, 0.6), 0 0 38px rgba(225, 37, 44, 0.45); }
      50% { transform: scale(1.06); box-shadow: 0 0 0 20px rgba(225, 37, 44, 0), 0 0 54px rgba(225, 37, 44, 0.65); }
    }

    @keyframes eq-bar {
      0%, 100% { height: 7px; opacity: 0.55; }
      50% { height: 34px; opacity: 1; }
    }

    .orb-btn {
      width: 108px;
      height: 108px;
      border-radius: 50%;
      border: 2.5px solid var(--red);
      display: flex;
      align-items: center;
      justify-content: center;
      color: var(--white);
      position: relative;
      transition: transform 0.15s ease, background 0.2s ease;
    }
    .orb-btn:active { transform: scale(0.95); }

    .orb-idle {
      background: radial-gradient(circle at 30% 26%, #2C2C34 0%, var(--obsidian) 60%, var(--black) 100%);
      animation: orb-breathe 3.8s ease-in-out infinite;
    }

    .orb-listening {
      background: radial-gradient(circle at 30% 26%, #F24047 0%, var(--red) 62%, var(--red-dark) 100%);
      border-color: var(--white);
      animation: orb-listen 1.25s ease-in-out infinite;
    }

    .orb-speaking {
      background: radial-gradient(circle at 30% 26%, #26262E 0%, var(--black) 82%);
      border-color: var(--red-bright);
      box-shadow: 0 0 0 5px rgba(204, 29, 36, 0.22), 0 0 38px rgba(204, 29, 36, 0.36);
    }

    .eq-wave {
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 4px;
      height: 38px;
    }

    .eq-wave span {
      width: 3.5px;
      height: 8px;
      border-radius: 999px;
      background: var(--red-bright);
      animation: eq-bar 0.72s ease-in-out infinite;
    }
    .orb-listening .eq-wave span { background: var(--white); }
    .eq-wave span:nth-child(2) { animation-delay: 0.10s; }
    .eq-wave span:nth-child(3) { animation-delay: 0.20s; }
    .eq-wave span:nth-child(4) { animation-delay: 0.14s; }
    .eq-wave span:nth-child(5) { animation-delay: 0.06s; }
    .eq-wave span:nth-child(6) { animation-delay: 0.18s; }

    .interim-box {
      width: 100%;
      min-height: 22px;
      margin-top: 11px;
      padding: 2px 8px;
      font-size: 12px;
      font-weight: 700;
      color: var(--red-dark);
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    .mic-alert {
      width: 100%;
      margin-top: 8px;
      padding: 9px 11px;
      border-radius: 10px;
      background: var(--red-soft);
      border: 1.5px solid var(--red);
      color: var(--black);
      font-size: 11.5px;
      line-height: 1.45;
      text-align: left;
    }

    .orb-actions {
      width: 100%;
      display: flex;
      gap: 8px;
      margin-top: 10px;
    }

    .btn-red {
      flex: 1;
      min-height: 44px;
      padding: 8px 14px;
      border-radius: 11px;
      border: 1.5px solid var(--red);
      background: linear-gradient(180deg, var(--red-bright) 0%, var(--red) 100%);
      color: var(--white);
      font-size: 13px;
      font-weight: 800;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 7px;
      box-shadow: 0 4px 12px rgba(204, 29, 36, 0.22);
      transition: all 0.15s ease;
    }
    .btn-red:hover { background: var(--red-dark); border-color: var(--red-dark); }
    .btn-red.active-rec {
      background: var(--black);
      border-color: var(--red);
      box-shadow: 0 0 0 3px rgba(204, 29, 36, 0.3);
    }

    .btn-black {
      min-height: 44px;
      padding: 8px 14px;
      border-radius: 11px;
      border: 1.5px solid var(--black);
      background: var(--black);
      color: var(--white);
      font-size: 13px;
      font-weight: 700;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 6px;
      transition: all 0.15s ease;
    }
    .btn-black:hover { background: var(--charcoal); }

    .btn-outline {
      min-height: 44px;
      padding: 8px 14px;
      border-radius: 11px;
      border: 1.5px solid var(--black);
      background: var(--white);
      color: var(--black);
      font-size: 13px;
      font-weight: 700;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 6px;
      transition: all 0.15s ease;
    }
    .btn-outline:hover { background: var(--black); color: var(--white); }

    .toggle-row {
      width: 100%;
      margin-top: 11px;
      padding: 9px 12px;
      border-radius: 11px;
      background: var(--white);
      border: 1px solid var(--border);
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      text-align: left;
    }

    .toggle-label { font-size: 12px; font-weight: 700; color: var(--black); }
    .toggle-sub { font-size: 11px; color: var(--muted); }

    .switch {
      width: 44px;
      height: 24px;
      border-radius: 999px;
      border: none;
      background: #D4D4DC;
      position: relative;
      flex-shrink: 0;
      transition: background 0.2s;
    }
    .switch.on { background: var(--red); }
    .switch::after {
      content: "";
      position: absolute;
      top: 2px;
      left: 2px;
      width: 20px;
      height: 20px;
      border-radius: 50%;
      background: var(--white);
      box-shadow: 0 1px 3px rgba(0, 0, 0, 0.28);
      transition: transform 0.2s;
    }
    .switch.on::after { transform: translateX(20px); }

    /* 12 Quick Commands */
    .cmd-panel {
      padding: 14px 16px 18px;
      flex: 1;
    }

    .section-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      margin-bottom: 10px;
    }

    .section-title {
      font-size: 11px;
      font-weight: 900;
      text-transform: uppercase;
      letter-spacing: 0.08em;
      color: var(--muted);
    }

    .section-hint { font-size: 11px; color: var(--muted-light); font-weight: 600; }

    .cmd-grid {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 7px;
    }

    .cmd-btn {
      min-height: 54px;
      padding: 7px 9px;
      border-radius: 11px;
      border: 1.5px solid var(--border);
      background: var(--white);
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      text-align: left;
      transition: all 0.14s ease;
    }
    .cmd-btn:hover { border-color: var(--red); background: var(--red-soft); transform: translateY(-1px); }
    .cmd-btn:active { transform: scale(0.97); }

    .cmd-top {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: space-between;
    }

    .cmd-num {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      min-width: 22px;
      height: 22px;
      padding: 0 5px;
      border-radius: 6px;
      background: var(--black);
      color: var(--white);
      font-size: 11px;
      font-weight: 800;
      transition: background 0.14s ease;
    }
    .cmd-btn:hover .cmd-num { background: var(--red); }

    .cmd-key { font-size: 10px; color: var(--muted-light); }
    .cmd-lbl {
      font-size: 11px;
      font-weight: 700;
      color: var(--black);
      margin-top: 4px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .tip-box {
      margin-top: 12px;
      padding: 10px 12px;
      border-radius: 11px;
      background: var(--panel);
      border-left: 3px solid var(--red);
      font-size: 11px;
      line-height: 1.5;
      color: var(--muted);
    }
    .tip-box strong { color: var(--black); }

    /* ==================== CHAT COLUMN ==================== */
    .chat-col {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      background: var(--panel);
    }

    .chat-feed {
      flex: 1;
      overflow-y: auto;
      padding: 18px 22px;
      display: flex;
      flex-direction: column;
      gap: 13px;
    }

    .msg-row { display: flex; }
    .msg-row.user { justify-content: flex-end; }
    .msg-row.assistant { justify-content: flex-start; }

    .bubble {
      max-width: 82%;
      padding: 13px 16px;
      border-radius: 16px;
      font-size: 14px;
      line-height: 1.56;
      white-space: pre-wrap;
      word-break: break-word;
    }

    .msg-row.user .bubble {
      background: var(--black);
      color: var(--white);
      border-bottom-right-radius: 4px;
      box-shadow: 0 4px 14px rgba(9, 9, 11, 0.16);
    }

    .msg-row.assistant .bubble {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-left: 3.5px solid var(--red);
      color: var(--black);
      border-bottom-left-radius: 4px;
      box-shadow: var(--shadow-sm);
    }

    .bubble-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 14px;
      margin-bottom: 5px;
    }

    .bubble-author {
      font-size: 10.5px;
      font-weight: 900;
      text-transform: uppercase;
      letter-spacing: 0.08em;
    }
    .msg-row.user .bubble-author { color: #A1A1AA; }
    .msg-row.assistant .bubble-author { color: var(--red); }

    .bubble-time { font-size: 10px; color: #A1A1AA; }

    .bubble-actions {
      margin-top: 9px;
      padding-top: 7px;
      border-top: 1px solid var(--panel);
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
    }

    .mini-btn {
      border: 1px solid var(--border);
      background: var(--panel);
      color: var(--black);
      padding: 4px 10px;
      border-radius: 7px;
      font-size: 11px;
      font-weight: 700;
      transition: all 0.14s ease;
    }
    .mini-btn:hover { background: var(--black); color: var(--white); border-color: var(--black); }

    .chips-bar {
      padding: 8px 22px;
      border-top: 1px solid var(--border);
      display: flex;
      gap: 7px;
      overflow-x: auto;
      background: var(--panel);
      flex-shrink: 0;
    }

    .chip {
      flex-shrink: 0;
      border: 1.5px solid var(--border);
      background: var(--white);
      color: var(--black);
      padding: 6px 13px;
      border-radius: 999px;
      font-size: 12px;
      font-weight: 700;
      transition: all 0.14s ease;
    }
    .chip:hover { border-color: var(--red); color: var(--red); background: var(--red-soft); }

    .chat-input-bar {
      background: var(--white);
      border-top: 1.5px solid var(--border);
      padding: 11px 22px max(12px, var(--sab));
      flex-shrink: 0;
    }

    .chat-form {
      max-width: 920px;
      margin: 0 auto;
      display: flex;
      gap: 8px;
    }

    .chat-input {
      flex: 1;
      min-height: 46px;
      padding: 8px 15px;
      border-radius: 12px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      font-size: 14px;
      outline: none;
      transition: all 0.15s;
    }
    .chat-input:focus {
      background: var(--white);
      border-color: var(--black);
      box-shadow: 0 0 0 3px rgba(9, 9, 11, 0.06);
    }

    .send-btn {
      min-width: 82px;
      min-height: 46px;
      padding: 0 18px;
      border-radius: 12px;
      border: none;
      background: var(--red);
      color: var(--white);
      font-weight: 800;
      font-size: 13px;
      transition: background 0.15s;
    }
    .send-btn:hover { background: var(--red-dark); }

    /* ==================== CONTROL & NOTES VIEWS ==================== */
    .page-scroll {
      height: 100%;
      overflow-y: auto;
      padding: 18px 22px max(28px, var(--sab));
    }

    .container {
      max-width: 1120px;
      margin: 0 auto;
    }

    .card {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 16px;
      padding: 17px 19px;
      margin-bottom: 16px;
      box-shadow: var(--shadow-sm);
    }

    .ctrl-header {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }

    .ctrl-title { font-size: 18px; font-weight: 900; letter-spacing: -0.025em; }
    .ctrl-sub { font-size: 12px; color: var(--muted); margin-top: 3px; }

    .ctrl-toolbar {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
    }

    .seg-switch {
      display: inline-flex;
      border: 2px solid var(--black);
      border-radius: 11px;
      overflow: hidden;
      background: var(--white);
    }

    .seg-btn {
      border: none;
      background: var(--white);
      color: var(--black);
      padding: 8px 15px;
      font-size: 12px;
      font-weight: 800;
    }
    .seg-btn.active { background: var(--black); color: var(--white); }

    .ctrl-mic-btn {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      padding: 8px 16px;
      border: 2px solid var(--red);
      border-radius: 11px;
      background: var(--red);
      color: var(--white);
      font-size: 13px;
      font-weight: 800;
      transition: all 0.15s;
    }
    .ctrl-mic-btn:hover { background: var(--red-dark); border-color: var(--red-dark); }
    .ctrl-mic-btn .rec-dot {
      width: 9px;
      height: 9px;
      border-radius: 50%;
      background: var(--white);
    }
    .ctrl-mic-btn.active {
      background: var(--black);
      border-color: var(--red);
      animation: orb-listen 1.2s infinite;
    }
    .ctrl-mic-btn.active .rec-dot { background: var(--red-bright); }

    .status-bar {
      margin-top: 14px;
      padding: 10px 14px;
      border-radius: 11px;
      background: var(--panel);
      border: 1px solid var(--border);
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      font-size: 13px;
    }

    .mode-badge {
      padding: 4px 10px;
      border-radius: 8px;
      background: var(--black);
      color: var(--white);
      font-size: 11px;
      font-weight: 700;
    }

    .grid-5 { display: grid; grid-template-columns: repeat(5, 1fr); gap: 10px; }
    .grid-4 { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; }
    .grid-6 { display: grid; grid-template-columns: repeat(6, 1fr); gap: 9px; }

    .slot-card, .action-card {
      background: var(--white);
      border: 2px solid var(--border);
      border-radius: 14px;
      padding: 12px;
      display: flex;
      flex-direction: column;
      gap: 7px;
      cursor: pointer;
      transition: all 0.14s ease;
    }
    .slot-card:hover, .action-card:hover { border-color: var(--black); transform: translateY(-1px); }
    .action-card { border-color: var(--black); }
    .action-card.danger { border-color: var(--red); }

    .slot-card.flash, .action-card.flash {
      background: var(--red) !important;
      border-color: var(--red) !important;
      color: var(--white) !important;
      transform: scale(0.97);
    }
    .slot-card.flash .slot-tag { background: var(--black) !important; color: var(--white) !important; }
    .slot-card.flash input {
      background: var(--black) !important;
      border-color: var(--black) !important;
      color: var(--white) !important;
    }
    .action-card.flash .act-desc { color: #FEE2E2 !important; }

    .slot-top {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 4px;
    }

    .slot-num { font-size: 14px; font-weight: 900; }
    .slot-tag {
      font-size: 10px;
      font-weight: 800;
      padding: 2px 7px;
      border-radius: 6px;
      background: var(--panel);
      color: var(--black);
    }

    .field-input {
      width: 100%;
      padding: 6px 9px;
      border-radius: 8px;
      border: 1px solid var(--border);
      background: var(--panel);
      font-size: 12px;
      outline: none;
    }
    .field-input:focus { border-color: var(--black); background: var(--white); }

    .act-title { font-size: 13.5px; font-weight: 900; }
    .act-desc { font-size: 11px; color: var(--muted); line-height: 1.35; }

    .tool-tile {
      border: 1.5px solid var(--border);
      background: var(--white);
      border-radius: 12px;
      padding: 11px 8px;
      font-size: 12px;
      font-weight: 800;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      gap: 4px;
      text-align: center;
      transition: all 0.14s ease;
    }
    .tool-tile:hover { border-color: var(--red); background: var(--red-soft); color: var(--red-dark); transform: translateY(-1px); }
    .tool-tile:active { transform: scale(0.96); }
    .tool-tile span.sub { font-size: 10px; color: var(--muted-light); font-weight: 600; }
    .tool-tile.danger { border-color: var(--red-border); color: var(--red-dark); }
    .tool-tile.danger:hover { background: var(--red); color: var(--white); border-color: var(--red); }
    .tool-tile.danger:hover span.sub { color: #FEE2E2; }

    .log-list {
      list-style: none;
      max-height: 132px;
      overflow-y: auto;
      display: flex;
      flex-direction: column;
      gap: 6px;
      font-size: 12px;
    }
    .log-list li {
      display: flex;
      justify-content: space-between;
      gap: 10px;
      color: var(--black);
      padding-bottom: 4px;
      border-bottom: 1px solid var(--panel);
    }

    /* ==================== NOTES & WORD STUDIO ==================== */
    .two-col {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 16px;
    }

    .textarea-box {
      width: 100%;
      min-height: 180px;
      padding: 12px;
      border-radius: 12px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      font-size: 13px;
      line-height: 1.56;
      resize: vertical;
      outline: none;
    }
    .textarea-box:focus { border-color: var(--black); background: var(--white); }

    .note-item {
      padding: 10px 12px;
      border-radius: 11px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      display: flex;
      align-items: flex-start;
      justify-content: space-between;
      gap: 10px;
      margin-bottom: 8px;
    }

    .note-text { font-size: 13px; font-weight: 500; line-height: 1.45; white-space: pre-wrap; word-break: break-word; }
    .note-meta { font-size: 10px; color: var(--muted-light); margin-top: 4px; }

    .btn-row {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      margin-top: 10px;
    }

    .stats-bar {
      margin-top: 8px;
      font-size: 11px;
      color: var(--muted);
      font-weight: 700;
    }

    /* ==================== SETTINGS MODAL ==================== */
    .modal-backdrop {
      position: fixed;
      inset: 0;
      background: rgba(9, 9, 11, 0.62);
      backdrop-filter: blur(3px);
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 16px;
      z-index: 50;
    }

    .modal {
      background: var(--white);
      border: 2px solid var(--black);
      border-radius: 18px;
      width: 100%;
      max-width: 460px;
      max-height: 90dvh;
      display: flex;
      flex-direction: column;
      overflow: hidden;
      box-shadow: 0 24px 64px rgba(0, 0, 0, 0.34);
    }

    .modal-head {
      padding: 15px 18px;
      border-bottom: 2px solid var(--red);
      display: flex;
      align-items: center;
      justify-content: space-between;
      background: var(--black);
      color: var(--white);
    }
    .modal-head h3 { font-size: 15px; font-weight: 800; letter-spacing: -0.01em; }

    .modal-close {
      width: 30px;
      height: 30px;
      border-radius: 8px;
      border: 1px solid rgba(255, 255, 255, 0.25);
      background: transparent;
      color: var(--white);
      font-size: 14px;
      font-weight: 700;
    }
    .modal-close:hover { background: var(--red); border-color: var(--red); }

    .modal-body {
      padding: 18px;
      overflow-y: auto;
      display: flex;
      flex-direction: column;
      gap: 14px;
    }

    .field-label {
      display: block;
      font-size: 11px;
      font-weight: 800;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      color: var(--muted);
      margin-bottom: 6px;
    }

    .select-box {
      width: 100%;
      min-height: 42px;
      padding: 8px 10px;
      border-radius: 10px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      font-size: 13px;
      font-weight: 600;
    }

    .pace-grid {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 7px;
    }

    .pace-btn {
      min-height: 38px;
      border-radius: 10px;
      border: 1.5px solid var(--border);
      background: var(--white);
      font-size: 12px;
      font-weight: 700;
    }
    .pace-btn.active { background: var(--red); border-color: var(--red); color: var(--white); }

    /* ==================== TOAST ==================== */
    #toast {
      position: fixed;
      bottom: 72px;
      left: 50%;
      transform: translateX(-50%);
      background: var(--black);
      color: var(--white);
      border: 1.5px solid var(--red);
      padding: 9px 17px;
      border-radius: 11px;
      font-size: 13px;
      font-weight: 700;
      box-shadow: 0 12px 30px rgba(0, 0, 0, 0.3);
      z-index: 60;
      max-width: 90vw;
      text-align: center;
    }

    /* ==================== RESPONSIVE ==================== */
    @media (max-width: 960px) {
      #view-assistant { flex-direction: column; }
      .studio-col { width: 100%; max-height: 50vh; border-right: none; border-bottom: 1.5px solid var(--border); }
      .grid-5 { grid-template-columns: repeat(3, 1fr); }
      .grid-6 { grid-template-columns: repeat(3, 1fr); }
      .grid-4 { grid-template-columns: repeat(2, 1fr); }
      .two-col { grid-template-columns: 1fr; }
    }

    @media (max-width: 600px) {
      .grid-5 { grid-template-columns: repeat(2, 1fr); }
      .grid-6 { grid-template-columns: repeat(2, 1fr); }
      header { padding: max(8px, var(--sat)) 12px 8px; }
      .tabs { width: 100%; justify-content: center; order: 3; }
      .tab-btn { flex: 1; padding: 7px 6px; font-size: 11px; }
    }
  </style>
</head>
<body>
  <div class="top-stripe"></div>

  <!-- ==================== HEADER ==================== -->
  <header>
    <div class="brand">
      <div class="logo">G</div>
      <div>
        <div class="brand-row">
          <h1>Ghost</h1>
          <span id="host-badge-wrap" class="host-badge">
            <span class="host-dot"></span>
            <span id="ui-host-badge">Locale</span>
          </span>
          <span id="timer-pill" class="timer-pill hidden">
            <span class="mono" id="timer-display">00:00</span>
            <button id="btn-cancel-timer" type="button" aria-label="Stop timer">×</button>
          </span>
        </div>
        <div class="brand-sub" id="ui-subtitle">Assistente Vocale Locale · Un regalo da Emanuele Zavagnin (MIT)</div>
      </div>
    </div>

    <div class="tabs" role="tablist">
      <button id="tab-assistant" class="tab-btn active" type="button" role="tab">Assistente</button>
      <button id="tab-control" class="tab-btn" type="button" role="tab">Controllo Windows &amp; iOS</button>
      <button id="tab-notes" class="tab-btn" type="button" role="tab">Note &amp; Studio Word</button>
    </div>

    <div class="header-right">
      <div class="lang-group" role="group" aria-label="Language">
        <button type="button" data-lang="it" class="lang-btn active">IT</button>
        <button type="button" data-lang="fr" class="lang-btn">FR</button>
        <button type="button" data-lang="es" class="lang-btn">ES</button>
        <button type="button" data-lang="en" class="lang-btn">EN</button>
      </div>
      <button id="btn-settings" class="icon-btn" type="button" aria-label="Impostazioni voce" title="Impostazioni">
        <svg width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" d="M10.5 6h9.75M10.5 6a1.5 1.5 0 11-3 0m3 0a1.5 1.5 0 10-3 0M3.75 6H7.5m3 12h9.75m-9.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-3.75 0H7.5m9-6h3.75m-3.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-9.75 0h9.75"/>
        </svg>
      </button>
      <button id="btn-quit" class="quit-btn hidden" type="button">Spegni</button>
    </div>
  </header>

  <!-- ==================== VIEW 1: ASSISTENTE ==================== -->
  <main id="view-assistant">
    <section class="studio-col scroll">
      <div class="orb-panel">
        <div class="voice-hud">
          <div class="hud-left">
            <span id="hud-dot" class="hud-dot"></span>
            <span id="status-text">Pronta ad ascoltare</span>
          </div>
          <span id="hud-locale" class="hud-locale mono">it-IT</span>
        </div>

        <button id="btn-mic-orb" class="orb-btn orb-idle" type="button" aria-label="Attiva microfono">
          <svg id="orb-mic-icon" width="38" height="38" fill="none" stroke="currentColor" stroke-width="1.9" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" d="M12 18.75a6 6 0 006-6v-1.5m-6 7.5a6 6 0 01-6-6v-1.5m6 7.5v3.75m-3.75 0h7.5M12 15.75a3 3 0 01-3-3V4.5a3 3 0 116 0v8.25a3 3 0 01-3 3z"/>
          </svg>
          <div id="orb-wave" class="eq-wave hidden">
            <span></span><span></span><span></span><span></span><span></span><span></span>
          </div>
        </button>

        <div class="interim-box" id="interim-text"></div>
        <div id="mic-alert" class="mic-alert hidden"></div>

        <div class="orb-actions">
          <button id="btn-mic-toggle" class="btn-red" type="button">
            <span id="ui-btn-mic">Parla con Ghost</span>
          </button>
          <button id="btn-stop-audio" class="btn-outline" type="button">
            <span id="ui-btn-stop">Silenzio</span>
          </button>
        </div>

        <div class="toggle-row">
          <div>
            <div class="toggle-label" id="ui-hf-label">Ascolto continuo (Mani libere)</div>
            <div class="toggle-sub" id="ui-hf-sub">Riattiva il microfono dopo la risposta</div>
          </div>
          <button id="toggle-handsfree" class="switch" type="button" role="switch" aria-checked="false"></button>
        </div>
      </div>

      <div class="cmd-panel">
        <div class="section-head">
          <span class="section-title" id="ui-cmd-title">Comandi Rapidi (1–12)</span>
          <span class="section-hint" id="ui-cmd-hint">Spazio · Numero · Tocco</span>
        </div>
        <div id="commands-grid" class="cmd-grid"></div>
        <div class="tip-box" id="ui-cross-tip"></div>
      </div>
    </section>

    <section class="chat-col">
      <div id="chat-feed" class="chat-feed scroll"></div>
      <div id="quick-chips" class="chips-bar scroll"></div>
      <div class="chat-input-bar">
        <form id="chat-form" class="chat-form">
          <input id="chat-input" class="chat-input" type="text" autocomplete="off" />
          <button class="send-btn" type="submit" id="ui-btn-send">Invia</button>
        </form>
      </div>
    </section>
  </main>

  <!-- ==================== VIEW 2: CONTROLLO WINDOWS & iOS ==================== -->
  <main id="view-control" class="hidden">
    <div class="page-scroll scroll">
      <div class="container">
        <div class="card">
          <div class="ctrl-header">
            <div>
              <h2 class="ctrl-title" id="ui-ctrl-title"></h2>
              <p class="ctrl-sub" id="ui-ctrl-sub"></p>
            </div>
            <div class="ctrl-toolbar">
              <div class="seg-switch">
                <button id="modeWinBtn" class="seg-btn active" type="button">Windows</button>
                <button id="modeIosBtn" class="seg-btn" type="button">iOS</button>
              </div>
              <button id="ctrlMicBtn" class="ctrl-mic-btn" type="button">
                <span class="rec-dot"></span>
                <span id="ctrlMicLabel"></span>
              </button>
              <button id="resetIosBtn" class="btn-outline hidden" type="button" style="min-height:38px;font-size:12px;padding:6px 12px;"></button>
            </div>
          </div>

          <div id="ctrl-mic-alert" class="mic-alert hidden" style="margin-top:12px;"></div>

          <div class="status-bar">
            <div id="ctrlStatusText"></div>
            <div style="display:flex;flex-wrap:wrap;align-items:center;gap:6px;">
              <span class="mode-badge hidden" id="targetWinBadge" style="background:#FDF2F2;color:#9E141A;border:1px solid #F8C9CB;max-width:300px;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;"></span>
              <span class="mode-badge" id="modeBadge"></span>
            </div>
          </div>
        </div>

        <div style="margin-bottom:16px;">
          <div class="section-head"><span class="section-title" id="slotsTitle"></span></div>
          <div id="slotsGrid" class="grid-5"></div>
        </div>

        <div style="margin-bottom:16px;">
          <div class="section-head"><span class="section-title" id="actionsTitle"></span></div>
          <div id="actionsGrid" class="grid-4"></div>
        </div>

        <div id="winExtraSection">
          <div class="card">
            <div class="section-head"><span class="section-title" id="ui-media-title"></span></div>
            <div id="winMediaGrid" class="grid-6"></div>
          </div>
          <div class="card">
            <div class="section-head"><span class="section-title" id="ui-apps-title"></span></div>
            <div id="winAppsGrid" class="grid-6"></div>
          </div>
        </div>

        <div class="card">
          <div class="section-head"><span class="section-title" id="ui-log-title"></span></div>
          <ul id="logList" class="log-list scroll"></ul>
        </div>

        <details id="iosHelp" class="card hidden" style="font-size:12px;color:#52525B;line-height:1.55;">
          <summary id="ui-ios-help-summary" style="font-weight:800;color:#09090B;cursor:pointer;"></summary>
          <div id="ui-ios-help-body" style="margin-top:8px;"></div>
        </details>
      </div>
    </div>
  </main>

  <!-- ==================== VIEW 3: NOTE & STUDIO WORD ==================== -->
  <main id="view-notes" class="hidden">
    <div class="page-scroll scroll">
      <div class="container two-col">
        <div class="card">
          <div class="section-head">
            <span class="section-title" id="ui-notes-title"></span>
            <span class="section-hint mono" id="ui-notes-count">0</span>
          </div>
          <div style="display:flex;gap:8px;margin-bottom:12px;flex-wrap:wrap;">
            <input id="note-input" class="field-input" style="flex:1;min-width:160px;min-height:42px;font-size:13px;" type="text" />
            <button id="btn-dictate-note" class="btn-red" style="flex:0;min-height:42px;padding:0 13px;font-size:12px;white-space:nowrap;" type="button"></button>
            <button id="btn-add-note" class="btn-black" style="min-height:42px;padding:0 15px;" type="button">+</button>
          </div>
          <div id="notes-list" style="max-height:340px;overflow-y:auto;" class="scroll"></div>
          <div class="btn-row">
            <button id="btn-read-notes" class="btn-outline" type="button" style="min-height:36px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-export-notes" class="btn-outline" type="button" style="min-height:36px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-clear-notes" class="btn-outline" type="button" style="min-height:36px;font-size:12px;padding:6px 11px;border-color:#CC1D24;color:#CC1D24;"></button>
          </div>
        </div>

        <div class="card">
          <div class="section-head">
            <span class="section-title" id="ui-studio-title"></span>
          </div>
          <textarea id="reader-textarea" class="textarea-box scroll"></textarea>
          <div class="stats-bar mono" id="reader-stats"></div>
          <div class="btn-row">
            <button id="btn-load-clip" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-read-box" class="btn-black" type="button" style="min-height:38px;font-size:12px;padding:6px 12px;"></button>
            <button id="btn-stop-box" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-clean-box" class="btn-red" type="button" style="flex:0;min-height:38px;font-size:12px;padding:6px 13px;white-space:nowrap;"></button>
            <button id="btn-copy-box" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-clear-box" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
          </div>
          <div class="tip-box" id="ui-cleaner-tip"></div>
        </div>
      </div>
    </div>
  </main>

  <!-- ==================== VOICE SETTINGS MODAL ==================== -->
  <div id="settings-modal" class="modal-backdrop hidden">
    <div class="modal">
      <div class="modal-head">
        <h3 id="ui-settings-title">Impostazioni Voce — Ghost</h3>
        <button id="btn-close-settings" class="modal-close" type="button" aria-label="Chiudi">✕</button>
      </div>
      <div class="modal-body scroll">
        <div class="toggle-row" style="margin-top:0;">
          <div>
            <div class="toggle-label" id="ui-autospeak-label"></div>
            <div class="toggle-sub" id="ui-autospeak-sub"></div>
          </div>
          <button id="toggle-autospeak" class="switch on" type="button" role="switch" aria-checked="true"></button>
        </div>

        <div class="toggle-row" style="margin-top:0;">
          <div>
            <div class="toggle-label" id="ui-ctrlspeak-label"></div>
            <div class="toggle-sub" id="ui-ctrlspeak-sub"></div>
          </div>
          <button id="toggle-ctrlspeak" class="switch on" type="button" role="switch" aria-checked="true"></button>
        </div>

        <div>
          <label class="field-label" id="ui-voice-label" for="select-voice"></label>
          <select id="select-voice" class="select-box"></select>
        </div>

        <div>
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
            <label class="field-label" id="ui-pace-label" style="margin:0;"></label>
            <span class="mono" id="pace-badge" style="font-size:12px;font-weight:800;">0.96x</span>
          </div>
          <div class="pace-grid">
            <button type="button" data-pace="0.88" class="pace-btn"></button>
            <button type="button" data-pace="0.96" class="pace-btn active"></button>
            <button type="button" data-pace="1.08" class="pace-btn"></button>
          </div>
        </div>

        <div>
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
            <label class="field-label" id="ui-pitch-label" for="range-pitch" style="margin:0;"></label>
            <span class="mono" id="pitch-badge" style="font-size:12px;font-weight:800;">1.00</span>
          </div>
          <input id="range-pitch" type="range" min="0.85" max="1.15" step="0.05" value="1.00" style="width:100%;accent-color:#CC1D24;cursor:pointer;" />
        </div>

        <div class="tip-box" id="json-storage-status" style="margin-top:0;"></div>

        <div class="tip-box" id="oss-credit-box" style="margin-top:0;background:#09090B;color:#FFFFFF;border-left:3px solid #E1252C;"></div>

        <div style="display:flex;flex-direction:column;gap:8px;padding-top:4px;">
          <button id="btn-test-voice" class="btn-red" type="button"></button>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
            <button id="btn-export-json" class="btn-outline" type="button" style="font-size:12px;padding:8px 10px;"></button>
            <button id="btn-import-json" class="btn-outline" type="button" style="font-size:12px;padding:8px 10px;"></button>
          </div>
          <input id="input-import-json" type="file" accept=".json,application/json" class="hidden" />
          <div id="turnkey-win-box" class="hidden" style="display:flex;flex-direction:column;gap:8px;padding-top:4px;border-top:1px solid var(--border);">
            <span class="field-label" id="ui-turnkey-title" style="margin:2px 0 0;"></span>
            <button id="btn-create-shortcut" class="btn-black" type="button"></button>
            <button id="btn-export-github" class="btn-outline" type="button" style="border-color:var(--red);color:var(--red-dark);"></button>
          </div>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
            <button id="btn-export-android" class="btn-black hidden" type="button" style="font-size:12px;padding:8px 10px;"></button>
            <button id="btn-export-ios" class="btn-black" type="button" style="font-size:12px;padding:8px 10px;"></button>
          </div>
          <button id="btn-clear-chat" class="btn-outline" type="button"></button>
        </div>
      </div>
    </div>
  </div>

  <!-- ==================== TOAST ==================== -->
  <div id="toast" class="hidden"></div>

  <!-- ==================== GHOST ENGINE ==================== -->
  <script>
    (() => {
      'use strict';

      const STORAGE_KEY = 'ghost_voice_app_state';
      const GHOST_API_TOKEN = '__GHOST_TOKEN__';
      const HAS_API_TOKEN = Boolean(GHOST_API_TOKEN && !GHOST_API_TOKEN.startsWith('__GHOST_'));
      const SLOTS = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0];
      const LANG_ORDER = ['it', 'fr', 'es', 'en'];
      const PACE_ORDER = [0.88, 0.96, 1.08];

      const isIOS = /iPad|iPhone|iPod/.test(navigator.userAgent) ||
        (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);

      const I18N = {
        it: {
          locale: 'it-IT',
          langName: 'Italiano',
          badgeWin: 'Windows Protetto',
          badgeLocal: 'Locale',
          badgeIos: 'iOS',
          subtitle: 'Assistente Vocale Locale · Un regalo da Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">Un regalo da Emanuele Zavagnin (2026)</strong><br>Ghost v1.1 Chiavi in Mano (Windows, Android &amp; iOS). Software libero e gratuito (Licenza MIT), zero chiavi API, 100% locale.',
          tabAssistant: 'Assistente',
          tabControl: 'Controllo Windows & iOS',
          tabNotes: 'Note & Studio Word',
          btnQuit: 'Spegni App',
          statusIdle: 'Pronta ad ascoltare',
          statusListening: 'Ti ascolto...',
          statusSpeaking: 'Ghost sta parlando...',
          statusDictating: 'Dettatura nota in corso...',
          btnMicStart: 'Parla con Ghost',
          btnMicStop: 'Ferma ascolto',
          btnStop: 'Silenzio',
          btnSend: 'Invia',
          hfLabel: 'Ascolto continuo (Mani libere)',
          hfSub: 'Riattiva il microfono dopo ogni risposta',
          cmdTitle: 'Comandi Rapidi (1–12)',
          cmdHint: 'Spazio · Numero · Tocco',
          crossTip: 'Di\' <strong>"che ore sono"</strong>, <strong>"250 per 12"</strong>, <strong>"350 cv in kw"</strong>, <strong>"600 nm in lb-ft"</strong>, <strong>"timer 3 minuti"</strong>, <strong>"nota ..."</strong>, <strong>"leggi appunti"</strong>, <strong>"apri 1"</strong>, <strong>"desktop"</strong> o <strong>"alza volume"</strong>.',
          inputPlaceholder: 'Scrivi o premi Spazio per parlare con Ghost...',
          settingsTitle: 'Impostazioni Voce — Ghost',
          autospeakLabel: 'Risposta vocale automatica',
          autospeakSub: 'Ghost legge ad alta voce ogni risposta',
          ctrlspeakLabel: 'Conferma vocale nel Controllo',
          ctrlspeakSub: 'Pronuncia una breve conferma per i comandi Windows/iOS',
          voiceLabel: 'Voce Femminile Dispositivo',
          paceLabel: 'Ritmo della voce',
          pitchLabel: 'Tono della voce',
          paceNames: { '0.88': 'Calma', '0.96': 'Equilibrata', '1.08': 'Fluida' },
          testVoiceBtn: 'Ascolta voce di prova',
          exportIosBtn: 'Esporta iOS (.html)',
          exportAndroidBtn: 'Esporta Android (.html)',
          turnkeyTitle: 'Strumenti Chiavi in Mano (Windows)',
          shortcutBtn: '🖥️ Crea Icona sul Desktop',
          shortcutOk: 'Icona Ghost creata sul Desktop!',
          shortcutErr: 'Impossibile creare l\'icona sul Desktop.',
          githubBtn: '📦 Crea Cartella GitHub (14 file)',
          githubOk: (p) => `Cartella GitHub pronta (14 file): ${p}`,
          githubErr: 'Errore nella creazione della cartella GitHub.',
          exportJsonBtn: 'Backup (.json)',
          importJsonBtn: 'Ripristina (.json)',
          jsonStatusWin: '<strong>Salvataggio automatico JSON attivo:</strong> dati, note e configurazioni salvati in <code>ghost_data.json</code> nella cartella dell\'app.',
          jsonStatusLocal: '<strong>Archiviazione locale browser:</strong> su Windows avvia il file <code>.bat</code> per il salvataggio automatico su <code>ghost_data.json</code>.',
          jsonImported: 'Backup JSON ripristinato con successo.',
          jsonImportErr: 'File JSON non valido o danneggiato.',
          clearChatBtn: 'Cancella cronologia chat',
          testVoicePhrase: 'Ciao, sono Ghost, un regalo da Emanuele Zavagnin. Il controllo vocale è attivo e pronto ad aiutarti.',
          welcomeMsg: 'Ciao! Sono Ghost, un regalo da Emanuele Zavagnin: gratuito, 100% locale e senza chiave API. Premi il pulsante rosso o la barra spaziatrice per parlare: posso gestire Windows e iOS, fare calcoli e conversioni, impostare timer, salvare note vocali e ripulire testi per Word.',
          youLabel: 'Tu',
          replay: 'Riascolta',
          copy: 'Copia',
          copied: 'Copiato negli appunti',
          exported: 'File esportato e scaricato',
          noLastReply: 'Non c\'è ancora nessuna risposta da ripetere.',
          chatCleared: 'Nuova conversazione avviata.',
          langChanged: 'Lingua impostata su Italiano.',
          paceChanged: (n, r) => `Ritmo voce: ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Microfono bloccato:</strong> consenti l\'accesso al microfono nel browser. Tutti i pulsanti e la casella di testo funzionano subito.',
          micErrNoDevice: '<strong>Nessun microfono rilevato:</strong> controlla il microfono del dispositivo.',
          micErrNoSpeech: 'Nessuna voce rilevata. Riprova parlando vicino al microfono.',
          micErrNetwork: 'Servizio di riconoscimento vocale temporaneamente non raggiungibile dal browser.',
          micErrUnsupported: '<strong>Voce non supportata in questo browser:</strong> usa Chrome, Edge o Safari per il microfono.',
          commands: [
            { num: 1, key: '1', label: 'Microfono' },
            { num: 2, key: '2', label: 'Ripeti' },
            { num: 3, key: '3', label: 'Silenzio' },
            { num: 4, key: '4', label: 'Nuova chat' },
            { num: 5, key: '5', label: 'Lingua' },
            { num: 6, key: '6', label: 'Ora e Data' },
            { num: 7, key: '7', label: 'Leggi Appunti' },
            { num: 8, key: '8', label: 'Stato Sistema' },
            { num: 9, key: '9', label: 'Ritmo voce' },
            { num: 10, key: '0', label: 'Copia' },
            { num: 11, key: '-', label: 'Esporta' },
            { num: 12, key: '=', label: 'Guida' }
          ],
          quickChips: ['Che ore sono?', 'Timer 3 minuti', '350 cv in kw', '15% di 480', 'Leggi appunti', 'Stato sistema', 'Guida'],
          helpSpeech: 'Comandi rapidi da 1 a 12: 1 microfono, 2 ripeti, 3 silenzio, 4 nuova chat, 5 lingua, 6 ora e data, 7 leggi appunti, 8 stato sistema, 9 ritmo voce, 10 copia, 11 esporta, 12 guida. Puoi anche dire calcoli, conversioni come cavalli in kilowatt, timer, note, pulisci appunti, cerca su Google, oppure comandi Windows come apri 1, desktop, riduci, affianca destra e alza volume.',
          timeAnswer: (time, date) => `Sono le ${time}. Oggi è ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} corrispondono a ${v2} ${u2}.`,
          timerSet: (lbl) => `Timer impostato per ${lbl}. Ti avviserò allo scadere.`,
          timerDone: 'Il timer è scaduto!',
          timerCancelled: 'Timer annullato.',
          timerNone: 'Nessun timer attivo al momento.',
          timerRemaining: (txt) => `Restano ${txt} sul timer.`,
          noteSaved: (txt) => `Nota salvata: "${txt}"`,
          notesEmpty: 'Non hai ancora nessuna nota salvata.',
          notesHeader: (n) => `Hai ${n} note salvate:`,
          notesCleared: 'Tutte le note sono state cancellate.',
          clipEmpty: 'Appunti vuoti o protetti dal browser. Incolla il testo nella scheda Note & Studio Word.',
          clipCleaned: 'Testo ripulito dai simboli Markdown e copiato pronto per Word.',
          sysBrowserReply: (notesN, timerStr, lang, plat) => `Stato locale Ghost: piattaforma ${plat}, lingua ${lang}, ${notesN} note salvate, ${timerStr}.`,
          sysWinReply: (d) => {
            const p = [];
            if (d.ramTotalGB) p.push(`RAM libera: ${d.ramFreeGB} GB su ${d.ramTotalGB} GB (${d.ramUsedPct}% in uso)`);
            if (d.batteryPct !== null && d.batteryPct !== undefined) p.push(`Batteria: ${d.batteryPct}%${d.batteryCharging ? ' (in carica)' : ''}`);
            if (d.activeWindow) p.push(`Finestra attiva: ${d.activeWindow}`);
            return p.join('. ') + '.';
          },
          searchOpened: (eng, q) => `Apro la ricerca su ${eng} per: "${q}".`,
          greetingReply: 'Ciao! Sono Ghost, pronta ad ascoltarti. Dimmi un comando, un calcolo, un timer o una nota.',
          thanksReply: 'Prego! Sono sempre qui quando hai bisogno.',
          fallbackReply: (q) => `Ho sentito "${q}". Non corrisponde a un comando diretto: puoi dire "cerca ${q}", "nota ${q}" oppure "guida".`,
          ctrlTitleWin: 'Controllo Vocale — Microsoft Windows',
          ctrlTitleIos: 'Controllo Vocale — iOS',
          ctrlSub: 'Pronuncia direttamente il numero (1–9, 0) o un comando rapido (IT / FR / ES / EN)',
          ctrlMicStart: 'Attiva Microfono Diretto',
          ctrlMicStop: 'In Ascolto... (Ferma)',
          ctrlResetIos: 'Reset iOS',
          ctrlStatusLbl: 'Stato',
          ctrlReady: 'Pronto. Attiva il microfono diretto o tocca una scheda.',
          ctrlListening: (l) => `In ascolto (${l}) — Di' "1", "desktop", "riduci", "alza volume", "screenshot"...`,
          ctrlHeard: (txt) => `Riconosciuto: "${txt}"`,
          ctrlMicOff: 'Microfono diretto spento.',
          ctrlBadgeWinOn: 'Motore Windows Protetto (Token + Focus)',
          ctrlBadgeWinOff: 'Modalità Browser (Avvia Ghost.bat su Windows)',
          ctrlBadgeIos: 'iOS · URL Scheme & Comandi Rapidi',
          ctrlSlotsWin: 'Barra Applicazioni Windows (Win + 1 … 9, 0)',
          ctrlSlotsIos: 'Applicazioni Rapide iOS (1 … 9, 0)',
          ctrlActionsWin: 'Gestione Finestre Windows',
          ctrlActionsIos: 'Comandi Sistema iOS (Apple Comandi Rapidi)',
          mediaTitle: 'Audio, Media & Produttività Windows',
          appsTitle: 'Avvio Rapido Applicazioni Windows',
          logTitle: 'Ultimi Comandi Eseguiti',
          logEmpty: 'Nessun comando eseguito ancora.',
          winExecToast: (lbl) => `Eseguito: ${lbl}`,
          winSimToast: (lbl) => `Comando "${lbl}" registrato (avvia Ghost.bat per controllo Windows)`,
          iosNoTarget: (l) => `Nessun URL o Comando Rapido impostato per ${l}`,
          iosResetDone: 'Impostazioni predefinite iOS ripristinate.',
          openSlotLog: (n, l) => `[Win] Slot ${n}${l ? ' (' + l + ')' : ''} [Win + ${n}]`,
          iosLaunchLog: (l, r) => `[iOS] Avvio ${l} (${r})`,
          iosHelpSummary: 'Guida rapida iOS: URL Scheme e Apple Comandi Rapidi',
          iosHelpBody: '<p>Nel secondo campo scrivi un <strong>URL Scheme</strong> (es. <code>ms-word://</code>) o il <strong>nome esatto di un Comando Rapido</strong> Apple.</p><p><strong>Pronti:</strong> Word <code>ms-word://</code> · Foto <code>photos-redirect://</code> · Note <code>mobilenotes://</code> · Mail <code>message://</code> · WhatsApp <code>whatsapp://</code> · Calendario <code>calshow://</code> · Mappe <code>maps://</code> · Impostazioni <code>App-prefs:</code> · Comandi Rapidi <code>shortcuts://</code></p>',
          numWords: { 1:'Uno',2:'Due',3:'Tre',4:'Quattro',5:'Cinque',6:'Sei',7:'Sette',8:'Otto',9:'Nove',0:'Zero' },
          winPh: { 1:'App 1 (es. Edge)',2:'App 2 (es. Esplora)',3:'App 3 (es. Word)',4:'App 4',5:'App 5',6:'App 6',7:'App 7',8:'App 8',9:'App 9',0:'App 10' },
          actLabels: {
            minimize: 'Riduci', maximize: 'Ingrandisci', desktop: 'Desktop', switch: 'Cambia Finestra',
            taskview: 'Vista Attività', snap_left: 'Affianca Sinistra', snap_right: 'Affianca Destra', close: 'Chiudi Finestra'
          },
          mediaLabels: {
            vol_down: 'Volume -', vol_up: 'Volume +', vol_mute: 'Muto',
            media_prev: 'Precedente', media_play: 'Play / Pausa', media_next: 'Successiva',
            screenshot: 'Screenshot', copy: 'Copia', paste: 'Incolla',
            undo: 'Annulla', save: 'Salva', lock: 'Blocca PC'
          },
          appLabels: { word: 'Word', explorer: 'Esplora File', notepad: 'Blocco Note', calc: 'Calcolatrice', edge: 'Edge', settings: 'Impostazioni' },
          notesTitle: 'Blocco Note Vocale & Testo',
          notePlaceholder: 'Scrivi una nota o clicca "Detta Nota"...',
          btnDictateNote: '🎙 Detta Nota',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Leggi Tutte',
          btnExportNotes: 'Esporta .txt',
          btnClearNotes: 'Svuota',
          studioTitle: 'Lettore Vocale & Pulitore Testo per Word',
          readerPlaceholder: 'Incolla qui un testo o carica gli appunti per farlo leggere a voce da Ghost o ripulirlo dai simboli Markdown prima di Word...',
          btnLoadClip: 'Carica Appunti',
          btnReadBox: 'Leggi a Voce',
          btnCleanBox: 'Pulisci per Word',
          btnCopyBox: 'Copia',
          btnClearBox: 'Svuota',
          cleanerTip: '<strong>Pulitore Word:</strong> rimuove <code>**</code>, <code>###</code>, backtick, link Markdown e spazi doppi, copiando subito il testo pulito negli appunti.',
          statsFmt: (w, c, s) => `${w} parole · ${c} caratteri · lettura ~${s}s`
        },

        fr: {
          locale: 'fr-FR',
          langName: 'Français',
          badgeWin: 'Windows Protégé',
          badgeLocal: 'Local',
          badgeIos: 'iOS',
          subtitle: 'Assistante Vocale Locale · Un cadeau d\'Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">Un cadeau d\'Emanuele Zavagnin (2026)</strong><br>Ghost v1.1 Clé en Main (Windows, Android &amp; iOS). Logiciel libre et gratuit (Licence MIT), zéro clé API, 100 % local.',
          tabAssistant: 'Assistante',
          tabControl: 'Contrôle Windows & iOS',
          tabNotes: 'Notes & Studio Word',
          btnQuit: 'Quitter',
          statusIdle: 'Prête à vous écouter',
          statusListening: 'Je vous écoute...',
          statusSpeaking: 'Ghost parle...',
          statusDictating: 'Dictée de note en cours...',
          btnMicStart: 'Parler à Ghost',
          btnMicStop: 'Arrêter l\'écoute',
          btnStop: 'Silence',
          btnSend: 'Envoyer',
          hfLabel: 'Écoute continue (Mains libres)',
          hfSub: 'Réactive le micro après chaque réponse',
          cmdTitle: 'Commandes Rapides (1–12)',
          cmdHint: 'Espace · Chiffre · Touche',
          crossTip: 'Dites <strong>"quelle heure est-il"</strong>, <strong>"250 fois 12"</strong>, <strong>"350 cv en kw"</strong>, <strong>"minuteur 3 minutes"</strong>, <strong>"note ..."</strong>, <strong>"lire presse-papiers"</strong>, <strong>"ouvre 1"</strong>.',
          inputPlaceholder: 'Écrivez ou appuyez sur Espace pour parler à Ghost...',
          settingsTitle: 'Paramètres Voix — Ghost',
          autospeakLabel: 'Réponse vocale automatique',
          autospeakSub: 'Ghost lit chaque réponse à voix haute',
          ctrlspeakLabel: 'Confirmation vocale (Contrôle)',
          ctrlspeakSub: 'Prononce une brève confirmation pour Windows/iOS',
          voiceLabel: 'Voix Féminine Appareil',
          paceLabel: 'Rythme de la voix',
          pitchLabel: 'Hauteur de la voix',
          paceNames: { '0.88': 'Calme', '0.96': 'Équilibré', '1.08': 'Fluide' },
          testVoiceBtn: 'Écouter un exemple',
          exportIosBtn: 'Exporter iOS (.html)',
          exportAndroidBtn: 'Exporter Android (.html)',
          turnkeyTitle: 'Outils Clé en Main (Windows)',
          shortcutBtn: '🖥️ Créer une icône sur le Bureau',
          shortcutOk: 'Icône Ghost créée sur le Bureau !',
          shortcutErr: 'Impossible de créer le raccourci sur le Bureau.',
          githubBtn: '📦 Créer le dossier GitHub (14 fichiers)',
          githubOk: (p) => `Dossier GitHub prêt (14 fichiers) : ${p}`,
          githubErr: 'Erreur lors de la création du dossier GitHub.',
          exportJsonBtn: 'Sauvegarde (.json)',
          importJsonBtn: 'Restaurer (.json)',
          jsonStatusWin: '<strong>Sauvegarde JSON automatique active :</strong> données, notes et réglages enregistrés dans <code>ghost_data.json</code>.',
          jsonStatusLocal: '<strong>Stockage local navigateur :</strong> sur Windows lancez le fichier <code>.bat</code> pour la sauvegarde automatique sur <code>ghost_data.json</code>.',
          jsonImported: 'Sauvegarde JSON restaurée avec succès.',
          jsonImportErr: 'Fichier JSON invalide ou corrompu.',
          clearChatBtn: 'Effacer l\'historique du chat',
          testVoicePhrase: 'Bonjour, je suis Ghost, un cadeau offert par Emanuele Zavagnin. Les commandes vocales sont actives et prêtes.',
          welcomeMsg: 'Bonjour ! Je suis Ghost, un cadeau offert par Emanuele Zavagnin : gratuit, 100 % local et sans clé API. Appuyez sur le bouton rouge ou Espace pour parler : contrôle Windows et iOS, calculs, conversions, minuteurs, notes vocales et nettoyage Word.',
          youLabel: 'Vous',
          replay: 'Réécouter',
          copy: 'Copier',
          copied: 'Copié dans le presse-papiers',
          exported: 'Fichier exporté et téléchargé',
          noLastReply: 'Aucune réponse précédente à répéter.',
          chatCleared: 'Nouvelle conversation démarrée.',
          langChanged: 'Langue définie sur le Français.',
          paceChanged: (n, r) => `Rythme vocal : ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Micro bloqué :</strong> autorisez le microphone dans le navigateur.',
          micErrNoDevice: '<strong>Aucun micro détecté :</strong> vérifiez votre microphone.',
          micErrNoSpeech: 'Aucune voix détectée. Réessayez en parlant plus près du micro.',
          micErrNetwork: 'Service de reconnaissance vocale temporairement indisponible.',
          micErrUnsupported: '<strong>Voix non prise en charge :</strong> utilisez Chrome, Edge ou Safari pour le micro.',
          commands: [
            { num: 1, key: '1', label: 'Micro' },
            { num: 2, key: '2', label: 'Répéter' },
            { num: 3, key: '3', label: 'Silence' },
            { num: 4, key: '4', label: 'Nouveau' },
            { num: 5, key: '5', label: 'Langue' },
            { num: 6, key: '6', label: 'Heure/Date' },
            { num: 7, key: '7', label: 'Lire Copié' },
            { num: 8, key: '8', label: 'État PC' },
            { num: 9, key: '9', label: 'Rythme' },
            { num: 10, key: '0', label: 'Copier' },
            { num: 11, key: '-', label: 'Exporter' },
            { num: 12, key: '=', label: 'Guide' }
          ],
          quickChips: ['Quelle heure est-il ?', 'Minuteur 3 minutes', '350 cv en kw', '15% de 480', 'Lire presse-papiers', 'État PC', 'Guide'],
          helpSpeech: 'Commandes 1 à 12 : 1 micro, 2 répéter, 3 silence, 4 nouveau chat, 5 langue, 6 heure et date, 7 lire le presse-papiers, 8 état système, 9 rythme vocal, 10 copier, 11 exporter, 12 guide.',
          timeAnswer: (time, date) => `Il est ${time}. Nous sommes le ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} équivalent à ${v2} ${u2}.`,
          timerSet: (lbl) => `Minuteur réglé sur ${lbl}. Je vous préviendrai à la fin.`,
          timerDone: 'Le minuteur est terminé !',
          timerCancelled: 'Minuteur annulé.',
          timerNone: 'Aucun minuteur actif.',
          timerRemaining: (txt) => `Il reste ${txt} sur le minuteur.`,
          noteSaved: (txt) => `Note enregistrée : "${txt}"`,
          notesEmpty: 'Aucune note enregistrée pour le moment.',
          notesHeader: (n) => `Vous avez ${n} notes enregistrées :`,
          notesCleared: 'Toutes les notes ont été effacées.',
          clipEmpty: 'Presse-papiers vide ou bloqué. Collez le texte dans Notes & Studio Word.',
          clipCleaned: 'Texte nettoyé du Markdown et copié prêt pour Word.',
          sysBrowserReply: (notesN, timerStr, lang, plat) => `État local Ghost : plateforme ${plat}, langue ${lang}, ${notesN} notes enregistrées, ${timerStr}.`,
          sysWinReply: (d) => {
            const p = [];
            if (d.ramTotalGB) p.push(`RAM libre : ${d.ramFreeGB} Go / ${d.ramTotalGB} Go (${d.ramUsedPct}%)`);
            if (d.batteryPct !== null && d.batteryPct !== undefined) p.push(`Batterie : ${d.batteryPct}%`);
            if (d.activeWindow) p.push(`Fenêtre : ${d.activeWindow}`);
            return p.join('. ') + '.';
          },
          searchOpened: (eng, q) => `Ouverture de la recherche ${eng} pour : "${q}".`,
          greetingReply: 'Bonjour ! Je suis Ghost, prête à vous écouter.',
          thanksReply: 'Avec plaisir ! Toujours prête.',
          fallbackReply: (q) => `J'ai entendu "${q}". Essayez "cherche ${q}", "note ${q}" ou "guide".`,
          ctrlTitleWin: 'Contrôle Vocal — Microsoft Windows',
          ctrlTitleIos: 'Contrôle Vocal — iOS',
          ctrlSub: 'Prononcez directement un chiffre (1–9, 0) ou une commande (IT / FR / ES / EN)',
          ctrlMicStart: 'Activer Micro Direct',
          ctrlMicStop: 'À l\'écoute... (Arrêter)',
          ctrlResetIos: 'Réinit. iOS',
          ctrlStatusLbl: 'État',
          ctrlReady: 'Prêt. Activez le micro direct ou touchez une carte.',
          ctrlListening: (l) => `À l'écoute (${l}) — Dites "1", "bureau", "réduis", "monte le volume"...`,
          ctrlHeard: (txt) => `Reconnu : "${txt}"`,
          ctrlMicOff: 'Micro direct éteint.',
          ctrlBadgeWinOn: 'Moteur Windows Protégé (Token + Focus)',
          ctrlBadgeWinOff: 'Mode Navigateur (Lancez Ghost.bat)',
          ctrlBadgeIos: 'iOS · URL Schemes & Raccourcis Apple',
          ctrlSlotsWin: 'Barre des tâches Windows (Win + 1 … 9, 0)',
          ctrlSlotsIos: 'Applications Rapides iOS (1 … 9, 0)',
          ctrlActionsWin: 'Gestion des Fenêtres Windows',
          ctrlActionsIos: 'Commandes Système iOS (Raccourcis Apple)',
          mediaTitle: 'Audio, Médias & Productivité Windows',
          appsTitle: 'Lancement Rapide Applications Windows',
          logTitle: 'Dernières Commandes Exécutées',
          logEmpty: 'Aucune commande exécutée.',
          winExecToast: (lbl) => `Exécuté : ${lbl}`,
          winSimToast: (lbl) => `Commande "${lbl}" enregistrée (mode navigateur)`,
          iosNoTarget: (l) => `Aucune URL ou Raccourci défini pour ${l}`,
          iosResetDone: 'Paramètres iOS restaurés.',
          openSlotLog: (n, l) => `[Win] Slot ${n}${l ? ' (' + l + ')' : ''} [Win + ${n}]`,
          iosLaunchLog: (l, r) => `[iOS] Lancement ${l} (${r})`,
          iosHelpSummary: 'Guide rapide iOS : URL Scheme et Raccourcis Apple',
          iosHelpBody: '<p>Indiquez un <strong>URL Scheme</strong> (ex. <code>ms-word://</code>) ou le <strong>nom d\'un Raccourci Apple</strong>.</p>',
          numWords: { 1:'Un',2:'Deux',3:'Trois',4:'Quatre',5:'Cinq',6:'Six',7:'Sept',8:'Huit',9:'Neuf',0:'Zéro' },
          winPh: { 1:'App 1 (ex. Edge)',2:'App 2 (ex. Explorateur)',3:'App 3 (ex. Word)',4:'App 4',5:'App 5',6:'App 6',7:'App 7',8:'App 8',9:'App 9',0:'App 10' },
          actLabels: {
            minimize: 'Réduire', maximize: 'Agrandir', desktop: 'Bureau', switch: 'Suivant',
            taskview: 'Vue Tâches', snap_left: 'Ancrer Gauche', snap_right: 'Ancrer Droite', close: 'Fermer Fenêtre'
          },
          mediaLabels: {
            vol_down: 'Volume -', vol_up: 'Volume +', vol_mute: 'Muet',
            media_prev: 'Précédent', media_play: 'Lecture / Pause', media_next: 'Suivant',
            screenshot: 'Capture', copy: 'Copier', paste: 'Coller',
            undo: 'Annuler', save: 'Enregistrer', lock: 'Verrouiller'
          },
          appLabels: { word: 'Word', explorer: 'Explorateur', notepad: 'Bloc-notes', calc: 'Calculatrice', edge: 'Edge', settings: 'Paramètres' },
          notesTitle: 'Bloc-notes Vocal & Texte',
          notePlaceholder: 'Écrivez une note ou cliquez sur "Dicter"...',
          btnDictateNote: '🎙 Dicter Note',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Tout Lire',
          btnExportNotes: 'Exporter .txt',
          btnClearNotes: 'Vider',
          studioTitle: 'Lecteur Vocal & Nettoyeur Texte pour Word',
          readerPlaceholder: 'Collez un texte ici ou chargez le presse-papiers pour le lire à voix haute ou le nettoyer avant Word...',
          btnLoadClip: 'Charger Copié',
          btnReadBox: 'Lire à Voix Haute',
          btnCleanBox: 'Nettoyer pour Word',
          btnCopyBox: 'Copier',
          btnClearBox: 'Vider',
          cleanerTip: '<strong>Nettoyeur Word :</strong> supprime <code>**</code>, <code>###</code>, backticks, liens Markdown et doubles espaces, puis copie le texte propre.',
          statsFmt: (w, c, s) => `${w} mots · ${c} caractères · lecture ~${s}s`
        },

        es: {
          locale: 'es-ES',
          langName: 'Español',
          badgeWin: 'Windows Protegido',
          badgeLocal: 'Local',
          badgeIos: 'iOS',
          subtitle: 'Asistente de Voz Local · Un regalo de Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">Un regalo de Emanuele Zavagnin (2026)</strong><br>Ghost v1.1 Llave en Mano (Windows, Android &amp; iOS). Software libre y gratuito (Licencia MIT), cero claves API, 100 % local.',
          tabAssistant: 'Asistente',
          tabControl: 'Control Windows & iOS',
          tabNotes: 'Notas y Estudio Word',
          btnQuit: 'Cerrar',
          statusIdle: 'Lista para escuchar',
          statusListening: 'Te escucho...',
          statusSpeaking: 'Ghost está hablando...',
          statusDictating: 'Dictando nota...',
          btnMicStart: 'Hablar con Ghost',
          btnMicStop: 'Detener escucha',
          btnStop: 'Silencio',
          btnSend: 'Enviar',
          hfLabel: 'Escucha continua (Manos libres)',
          hfSub: 'Reactiva el micrófono tras cada respuesta',
          cmdTitle: 'Comandos Rápidos (1–12)',
          cmdHint: 'Espacio · Número · Toque',
          crossTip: 'Di <strong>"qué hora es"</strong>, <strong>"250 por 12"</strong>, <strong>"350 cv a kw"</strong>, <strong>"temporizador 3 minutos"</strong>, <strong>"nota ..."</strong>, <strong>"leer portapapeles"</strong>, <strong>"abre 1"</strong>.',
          inputPlaceholder: 'Escribe o pulsa Espacio para hablar con Ghost...',
          settingsTitle: 'Ajustes de Voz — Ghost',
          autospeakLabel: 'Respuesta de voz automática',
          autospeakSub: 'Ghost lee cada respuesta en voz alta',
          ctrlspeakLabel: 'Confirmación vocal (Control)',
          ctrlspeakSub: 'Pronuncia una breve confirmación en Windows/iOS',
          voiceLabel: 'Voz Femenina Dispositivo',
          paceLabel: 'Ritmo de la voz',
          pitchLabel: 'Tono de la voz',
          paceNames: { '0.88': 'Calma', '0.96': 'Equilibrada', '1.08': 'Fluida' },
          testVoiceBtn: 'Escuchar voz de prueba',
          exportIosBtn: 'Exportar iOS (.html)',
          exportAndroidBtn: 'Exportar Android (.html)',
          turnkeyTitle: 'Herramientas Llave en Mano (Windows)',
          shortcutBtn: '🖥️ Crear Icono en el Escritorio',
          shortcutOk: '¡Icono de Ghost creado en el Escritorio!',
          shortcutErr: 'No se pudo crear el acceso directo en el Escritorio.',
          githubBtn: '📦 Crear Carpeta GitHub (14 archivos)',
          githubOk: (p) => `Carpeta GitHub lista (14 archivos): ${p}`,
          githubErr: 'Error al crear la carpeta de GitHub.',
          exportJsonBtn: 'Respaldo (.json)',
          importJsonBtn: 'Restaurar (.json)',
          jsonStatusWin: '<strong>Guardado automático JSON activo:</strong> datos, notas y ajustes guardados en <code>ghost_data.json</code>.',
          jsonStatusLocal: '<strong>Almacenamiento local del navegador:</strong> en Windows ejecuta el archivo <code>.bat</code> para guardar en <code>ghost_data.json</code>.',
          jsonImported: 'Respaldo JSON restaurado correctamente.',
          jsonImportErr: 'Archivo JSON no válido o dañado.',
          clearChatBtn: 'Borrar historial del chat',
          testVoicePhrase: 'Hola, soy Ghost, un regalo de Emanuele Zavagnin. Los comandos de voz están activos y listos.',
          welcomeMsg: '¡Hola! Soy Ghost, un regalo de Emanuele Zavagnin: gratuito, 100 % local y sin clave API. Pulsa el botón rojo o Espacio para hablar: control Windows y iOS, cálculos, conversiones, temporizadores, notas de voz y limpieza para Word.',
          youLabel: 'Tú',
          replay: 'Repetir',
          copy: 'Copiar',
          copied: 'Copiado al portapapeles',
          exported: 'Archivo exportado y descargado',
          noLastReply: 'No hay respuesta anterior para repetir.',
          chatCleared: 'Nueva conversación iniciada.',
          langChanged: 'Idioma cambiado a Español.',
          paceChanged: (n, r) => `Ritmo de voz: ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Micrófono bloqueado:</strong> permite el acceso al micrófono en tu navegador.',
          micErrNoDevice: '<strong>No se detecta micrófono:</strong> revisa el micrófono del dispositivo.',
          micErrNoSpeech: 'No se detectó voz. Intenta hablar más cerca del micrófono.',
          micErrNetwork: 'Servicio de reconocimiento de voz temporalmente inaccesible.',
          micErrUnsupported: '<strong>Voz no compatible:</strong> usa Chrome, Edge o Safari para el micrófono.',
          commands: [
            { num: 1, key: '1', label: 'Micrófono' },
            { num: 2, key: '2', label: 'Repetir' },
            { num: 3, key: '3', label: 'Silencio' },
            { num: 4, key: '4', label: 'Nuevo chat' },
            { num: 5, key: '5', label: 'Idioma' },
            { num: 6, key: '6', label: 'Hora/Fecha' },
            { num: 7, key: '7', label: 'Leer Copiado' },
            { num: 8, key: '8', label: 'Estado PC' },
            { num: 9, key: '9', label: 'Ritmo' },
            { num: 10, key: '0', label: 'Copiar' },
            { num: 11, key: '-', label: 'Exportar' },
            { num: 12, key: '=', label: 'Guía' }
          ],
          quickChips: ['¿Qué hora es?', 'Temporizador 3 minutos', '350 cv a kw', '15% de 480', 'Leer portapapeles', 'Estado PC', 'Guía'],
          helpSpeech: 'Comandos 1 a 12: 1 micrófono, 2 repetir, 3 silencio, 4 nuevo chat, 5 idioma, 6 hora y fecha, 7 leer portapapeles, 8 estado del sistema, 9 ritmo, 10 copiar, 11 exportar, 12 guía.',
          timeAnswer: (time, date) => `Son las ${time}. Hoy es ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} equivalen a ${v2} ${u2}.`,
          timerSet: (lbl) => `Temporizador configurado para ${lbl}. Te avisaré al terminar.`,
          timerDone: '¡El temporizador ha terminado!',
          timerCancelled: 'Temporizador cancelado.',
          timerNone: 'No hay ningún temporizador activo.',
          timerRemaining: (txt) => `Quedan ${txt} en el temporizador.`,
          noteSaved: (txt) => `Nota guardada: "${txt}"`,
          notesEmpty: 'Todavía no tienes notas guardadas.',
          notesHeader: (n) => `Tienes ${n} notas guardadas:`,
          notesCleared: 'Todas las notas han sido borradas.',
          clipEmpty: 'Portapapeles vacío o bloqueado. Pega el texto en Notas y Estudio Word.',
          clipCleaned: 'Texto limpiado de Markdown y copiado listo para Word.',
          sysBrowserReply: (notesN, timerStr, lang, plat) => `Estado local Ghost: plataforma ${plat}, idioma ${lang}, ${notesN} notas guardadas, ${timerStr}.`,
          sysWinReply: (d) => {
            const p = [];
            if (d.ramTotalGB) p.push(`RAM libre: ${d.ramFreeGB} GB / ${d.ramTotalGB} GB (${d.ramUsedPct}%)`);
            if (d.batteryPct !== null && d.batteryPct !== undefined) p.push(`Batería: ${d.batteryPct}%`);
            if (d.activeWindow) p.push(`Ventana: ${d.activeWindow}`);
            return p.join('. ') + '.';
          },
          searchOpened: (eng, q) => `Abriendo búsqueda en ${eng} para: "${q}".`,
          greetingReply: '¡Hola! Soy Ghost, lista para escucharte.',
          thanksReply: '¡De nada! Siempre lista.',
          fallbackReply: (q) => `Escuché "${q}". Prueba "busca ${q}", "nota ${q}" o "guía".`,
          ctrlTitleWin: 'Control de Voz — Microsoft Windows',
          ctrlTitleIos: 'Control de Voz — iOS',
          ctrlSub: 'Di directamente un número (1–9, 0) o un comando rápido (IT / FR / ES / EN)',
          ctrlMicStart: 'Activar Micro Directo',
          ctrlMicStop: 'Escuchando... (Parar)',
          ctrlResetIos: 'Restaurar iOS',
          ctrlStatusLbl: 'Estado',
          ctrlReady: 'Listo. Activa el micro directo o toca una tarjeta.',
          ctrlListening: (l) => `Escuchando (${l}) — Di "1", "escritorio", "minimiza", "sube volumen"...`,
          ctrlHeard: (txt) => `Reconocido: "${txt}"`,
          ctrlMicOff: 'Micro directo apagado.',
          ctrlBadgeWinOn: 'Motor Windows Protegido (Token + Focus)',
          ctrlBadgeWinOff: 'Modo Navegador (Inicia Ghost.bat)',
          ctrlBadgeIos: 'iOS · URL Schemes y Atajos de Apple',
          ctrlSlotsWin: 'Barra de Tareas Windows (Win + 1 … 9, 0)',
          ctrlSlotsIos: 'Aplicaciones Rápidas iOS (1 … 9, 0)',
          ctrlActionsWin: 'Gestión de Ventanas Windows',
          ctrlActionsIos: 'Comandos de Sistema iOS (Atajos de Apple)',
          mediaTitle: 'Audio, Multimedia y Productividad Windows',
          appsTitle: 'Inicio Rápido de Aplicaciones Windows',
          logTitle: 'Últimos Comandos Ejecutados',
          logEmpty: 'Ningún comando ejecutado todavía.',
          winExecToast: (lbl) => `Ejecutado: ${lbl}`,
          winSimToast: (lbl) => `Comando "${lbl}" registrado (modo navegador)`,
          iosNoTarget: (l) => `Sin URL o Atajo configurado para ${l}`,
          iosResetDone: 'Ajustes de iOS restaurados.',
          openSlotLog: (n, l) => `[Win] Slot ${n}${l ? ' (' + l + ')' : ''} [Win + ${n}]`,
          iosLaunchLog: (l, r) => `[iOS] Inicio ${l} (${r})`,
          iosHelpSummary: 'Guía rápida iOS: URL Scheme y Atajos de Apple',
          iosHelpBody: '<p>Escribe un <strong>URL Scheme</strong> (ej. <code>ms-word://</code>) o el <strong>nombre exacto de un Atajo</strong>.</p>',
          numWords: { 1:'Uno',2:'Dos',3:'Tres',4:'Cuatro',5:'Cinco',6:'Seis',7:'Siete',8:'Ocho',9:'Nueve',0:'Cero' },
          winPh: { 1:'App 1 (ej. Edge)',2:'App 2 (ej. Explorador)',3:'App 3 (ej. Word)',4:'App 4',5:'App 5',6:'App 6',7:'App 7',8:'App 8',9:'App 9',0:'App 10' },
          actLabels: {
            minimize: 'Minimizar', maximize: 'Maximizar', desktop: 'Escritorio', switch: 'Cambiar',
            taskview: 'Vista Tareas', snap_left: 'Mitad Izq.', snap_right: 'Mitad Der.', close: 'Cerrar Ventana'
          },
          mediaLabels: {
            vol_down: 'Volumen -', vol_up: 'Volumen +', vol_mute: 'Silencio',
            media_prev: 'Anterior', media_play: 'Play / Pausa', media_next: 'Siguiente',
            screenshot: 'Captura', copy: 'Copiar', paste: 'Pegar',
            undo: 'Deshacer', save: 'Guardar', lock: 'Bloquear PC'
          },
          appLabels: { word: 'Word', explorer: 'Explorador', notepad: 'Bloc Notas', calc: 'Calculadora', edge: 'Edge', settings: 'Ajustes' },
          notesTitle: 'Bloc de Notas Voz y Texto',
          notePlaceholder: 'Escribe una nota o pulsa "Dictar Nota"...',
          btnDictateNote: '🎙 Dictar Nota',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Leer Todas',
          btnExportNotes: 'Exportar .txt',
          btnClearNotes: 'Vaciar',
          studioTitle: 'Lector de Voz y Limpiador para Word',
          readerPlaceholder: 'Pega texto aquí o carga el portapapeles para leerlo en voz alta o limpiarlo antes de Word...',
          btnLoadClip: 'Cargar Copiado',
          btnReadBox: 'Leer en Voz Alta',
          btnCleanBox: 'Limpiar para Word',
          btnCopyBox: 'Copiar',
          btnClearBox: 'Vaciar',
          cleanerTip: '<strong>Limpiador Word:</strong> elimina <code>**</code>, <code>###</code>, backticks, enlaces Markdown y espacios dobles, y copia el resultado limpio.',
          statsFmt: (w, c, s) => `${w} palabras · ${c} caracteres · lectura ~${s}s`
        },

        en: {
          locale: 'en-US',
          langName: 'English',
          badgeWin: 'Windows Protected',
          badgeLocal: 'Local',
          badgeIos: 'iOS',
          subtitle: 'Local Voice Assistant · A gift from Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">A gift from Emanuele Zavagnin (2026)</strong><br>Ghost v1.1 All-in-One (Windows, Android &amp; iOS). Free &amp; open-source software (MIT License), zero API keys, 100% local.',
          tabAssistant: 'Assistant',
          tabControl: 'Windows & iOS Control',
          tabNotes: 'Notes & Word Studio',
          btnQuit: 'Quit App',
          statusIdle: 'Ready to listen',
          statusListening: 'Listening...',
          statusSpeaking: 'Ghost is speaking...',
          statusDictating: 'Dictating note...',
          btnMicStart: 'Speak to Ghost',
          btnMicStop: 'Stop listening',
          btnStop: 'Silence',
          btnSend: 'Send',
          hfLabel: 'Continuous listening (Hands-free)',
          hfSub: 'Resumes mic after each response',
          cmdTitle: 'Quick Commands (1–12)',
          cmdHint: 'Space · Number · Tap',
          crossTip: 'Say <strong>"what time is it"</strong>, <strong>"250 times 12"</strong>, <strong>"350 hp to kw"</strong>, <strong>"timer 3 minutes"</strong>, <strong>"note ..."</strong>, <strong>"read clipboard"</strong>, <strong>"open 1"</strong>.',
          inputPlaceholder: 'Type or press Spacebar to speak to Ghost...',
          settingsTitle: 'Voice Settings — Ghost',
          autospeakLabel: 'Automatic voice response',
          autospeakSub: 'Ghost reads every reply aloud',
          ctrlspeakLabel: 'Spoken confirmation (Control)',
          ctrlspeakSub: 'Speaks a short confirmation for Windows/iOS actions',
          voiceLabel: 'Device Female Voice',
          paceLabel: 'Voice pace',
          pitchLabel: 'Voice pitch',
          paceNames: { '0.88': 'Calm', '0.96': 'Balanced', '1.08': 'Fluid' },
          testVoiceBtn: 'Play sample voice',
          exportIosBtn: 'Export iOS (.html)',
          exportAndroidBtn: 'Export Android (.html)',
          turnkeyTitle: 'Turnkey Tools (Windows)',
          shortcutBtn: '🖥️ Create Desktop Icon',
          shortcutOk: 'Ghost Desktop shortcut created!',
          shortcutErr: 'Could not create Desktop shortcut.',
          githubBtn: '📦 Create GitHub Folder (14 files)',
          githubOk: (p) => `GitHub folder ready (14 files): ${p}`,
          githubErr: 'Could not create GitHub folder.',
          exportJsonBtn: 'Backup (.json)',
          importJsonBtn: 'Restore (.json)',
          jsonStatusWin: '<strong>Automatic JSON saving active:</strong> notes, chat, and settings are synced to <code>ghost_data.json</code> in the app folder.',
          jsonStatusLocal: '<strong>Browser local storage:</strong> run the Windows <code>.bat</code> file for automatic persistence to <code>ghost_data.json</code>.',
          jsonImported: 'JSON backup restored successfully.',
          jsonImportErr: 'Invalid or corrupted JSON file.',
          clearChatBtn: 'Clear chat history',
          testVoicePhrase: 'Hello, I am Ghost, a gift from Emanuele Zavagnin. Voice commands are active and ready to help you.',
          welcomeMsg: 'Hello! I am Ghost, a gift from Emanuele Zavagnin: free, 100% local, and with zero API keys required. Press the red button or Spacebar to talk: Windows & iOS control, math, unit conversions, timers, voice notes, and Word text cleaning.',
          youLabel: 'You',
          replay: 'Replay',
          copy: 'Copy',
          copied: 'Copied to clipboard',
          exported: 'File exported and downloaded',
          noLastReply: 'No previous reply to repeat.',
          chatCleared: 'New conversation started.',
          langChanged: 'Language set to English.',
          paceChanged: (n, r) => `Voice pace: ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Microphone blocked:</strong> allow microphone access in your browser.',
          micErrNoDevice: '<strong>No microphone detected:</strong> check your device microphone.',
          micErrNoSpeech: 'No speech detected. Please try speaking closer to the mic.',
          micErrNetwork: 'Browser speech recognition service is temporarily unreachable.',
          micErrUnsupported: '<strong>Voice not supported in this browser:</strong> use Chrome, Edge, or Safari for microphone input.',
          commands: [
            { num: 1, key: '1', label: 'Mic' },
            { num: 2, key: '2', label: 'Repeat' },
            { num: 3, key: '3', label: 'Silence' },
            { num: 4, key: '4', label: 'New chat' },
            { num: 5, key: '5', label: 'Language' },
            { num: 6, key: '6', label: 'Time/Date' },
            { num: 7, key: '7', label: 'Read Clip' },
            { num: 8, key: '8', label: 'System' },
            { num: 9, key: '9', label: 'Pace' },
            { num: 10, key: '0', label: 'Copy' },
            { num: 11, key: '-', label: 'Export' },
            { num: 12, key: '=', label: 'Guide' }
          ],
          quickChips: ['What time is it?', 'Timer 3 minutes', '350 hp to kw', '15% of 480', 'Read clipboard', 'System status', 'Guide'],
          helpSpeech: 'Quick commands 1 to 12: 1 mic, 2 repeat, 3 silence, 4 new chat, 5 language, 6 time and date, 7 read clipboard, 8 system status, 9 voice pace, 10 copy, 11 export, 12 guide.',
          timeAnswer: (time, date) => `It is ${time}. Today is ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} equals ${v2} ${u2}.`,
          timerSet: (lbl) => `Timer set for ${lbl}. I will alert you when time is up.`,
          timerDone: 'Your timer is up!',
          timerCancelled: 'Timer cancelled.',
          timerNone: 'No active timer right now.',
          timerRemaining: (txt) => `${txt} remaining on the timer.`,
          noteSaved: (txt) => `Note saved: "${txt}"`,
          notesEmpty: 'You have no saved notes yet.',
          notesHeader: (n) => `You have ${n} saved notes:`,
          notesCleared: 'All notes cleared.',
          clipEmpty: 'Clipboard is empty or restricted. Paste text in Notes & Word Studio.',
          clipCleaned: 'Text cleaned of Markdown symbols and copied ready for Word.',
          sysBrowserReply: (notesN, timerStr, lang, plat) => `Ghost local status: platform ${plat}, language ${lang}, ${notesN} saved notes, ${timerStr}.`,
          sysWinReply: (d) => {
            const p = [];
            if (d.ramTotalGB) p.push(`Free RAM: ${d.ramFreeGB} GB / ${d.ramTotalGB} GB (${d.ramUsedPct}%)`);
            if (d.batteryPct !== null && d.batteryPct !== undefined) p.push(`Battery: ${d.batteryPct}%`);
            if (d.activeWindow) p.push(`Active window: ${d.activeWindow}`);
            return p.join('. ') + '.';
          },
          searchOpened: (eng, q) => `Opening ${eng} search for: "${q}".`,
          greetingReply: 'Hello! I am Ghost, ready to listen.',
          thanksReply: 'You are welcome! Always here when you need me.',
          fallbackReply: (q) => `I heard "${q}". Try "search ${q}", "note ${q}", or "guide".`,
          ctrlTitleWin: 'Voice Control — Microsoft Windows',
          ctrlTitleIos: 'Voice Control — iOS',
          ctrlSub: 'Say a number (1–9, 0) or quick command directly (IT / FR / ES / EN)',
          ctrlMicStart: 'Activate Direct Mic',
          ctrlMicStop: 'Listening... (Stop)',
          ctrlResetIos: 'Reset iOS',
          ctrlStatusLbl: 'Status',
          ctrlReady: 'Ready. Activate Direct Mic or tap a card.',
          ctrlListening: (l) => `Listening (${l}) — Say "1", "desktop", "minimize", "volume up"...`,
          ctrlHeard: (txt) => `Recognized: "${txt}"`,
          ctrlMicOff: 'Direct mic off.',
          ctrlBadgeWinOn: 'Windows Protected Engine (Token + Focus)',
          ctrlBadgeWinOff: 'Browser Mode (Run Ghost.bat on Windows)',
          ctrlBadgeIos: 'iOS · URL Schemes & Apple Shortcuts',
          ctrlSlotsWin: 'Windows Taskbar Slots (Win + 1 … 9, 0)',
          ctrlSlotsIos: 'Quick iOS Apps (1 … 9, 0)',
          ctrlActionsWin: 'Windows Window Management',
          ctrlActionsIos: 'iOS System Actions (Apple Shortcuts)',
          mediaTitle: 'Windows Audio, Media & Productivity',
          appsTitle: 'Quick Launch Windows Apps',
          logTitle: 'Recent Executed Commands',
          logEmpty: 'No commands executed yet.',
          winExecToast: (lbl) => `Executed: ${lbl}`,
          winSimToast: (lbl) => `Command "${lbl}" logged (browser mode)`,
          iosNoTarget: (l) => `No URL Scheme or Shortcut set for ${l}`,
          iosResetDone: 'iOS defaults restored.',
          openSlotLog: (n, l) => `[Win] Slot ${n}${l ? ' (' + l + ')' : ''} [Win + ${n}]`,
          iosLaunchLog: (l, r) => `[iOS] Launching ${l} (${r})`,
          iosHelpSummary: 'iOS Quick Guide: URL Schemes & Apple Shortcuts',
          iosHelpBody: '<p>Enter a <strong>URL Scheme</strong> (e.g. <code>ms-word://</code>) or an <strong>exact Apple Shortcut name</strong>.</p>',
          numWords: { 1:'One',2:'Two',3:'Three',4:'Four',5:'Five',6:'Six',7:'Seven',8:'Eight',9:'Nine',0:'Zero' },
          winPh: { 1:'App 1 (e.g. Edge)',2:'App 2 (e.g. Explorer)',3:'App 3 (e.g. Word)',4:'App 4',5:'App 5',6:'App 6',7:'App 7',8:'App 8',9:'App 9',0:'App 10' },
          actLabels: {
            minimize: 'Minimize', maximize: 'Maximize', desktop: 'Desktop', switch: 'Switch',
            taskview: 'Task View', snap_left: 'Snap Left', snap_right: 'Snap Right', close: 'Close Window'
          },
          mediaLabels: {
            vol_down: 'Volume -', vol_up: 'Volume +', vol_mute: 'Mute',
            media_prev: 'Previous', media_play: 'Play / Pause', media_next: 'Next',
            screenshot: 'Screenshot', copy: 'Copy', paste: 'Paste',
            undo: 'Undo', save: 'Save', lock: 'Lock PC'
          },
          appLabels: { word: 'Word', explorer: 'Explorer', notepad: 'Notepad', calc: 'Calculator', edge: 'Edge', settings: 'Settings' },
          notesTitle: 'Voice & Text Notepad',
          notePlaceholder: 'Type a note or click "Dictate Note"...',
          btnDictateNote: '🎙 Dictate Note',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Read All',
          btnExportNotes: 'Export .txt',
          btnClearNotes: 'Clear',
          studioTitle: 'Voice Reader & Word Text Cleaner',
          readerPlaceholder: 'Paste text here or load clipboard to read aloud or strip Markdown before Word...',
          btnLoadClip: 'Load Clipboard',
          btnReadBox: 'Read Aloud',
          btnCleanBox: 'Clean for Word',
          btnCopyBox: 'Copy',
          btnClearBox: 'Clear',
          cleanerTip: '<strong>Word Cleaner:</strong> strips <code>**</code>, <code>###</code>, backticks, Markdown links, and extra spaces, copying clean text to clipboard.',
          statsFmt: (w, c, s) => `${w} words · ${c} chars · ~${s}s read`
        }
      };

      const FEMALE_VOICE_PREFS = {
        it: ['elsa', 'alice', 'federica', 'isabella', 'silvia', 'google italiano'],
        fr: ['denise', 'amélie', 'amelie', 'audrey', 'hortense', 'google français'],
        es: ['elvira', 'helena', 'mónica', 'monica', 'paulina', 'google español'],
        en: ['aria', 'jenny', 'samantha', 'karen', 'zira', 'google us english']
      };

      const DEFAULT_IOS_SLOTS = {
        1: { name: 'Word', target: 'ms-word://' },
        2: { name: 'Foto', target: 'photos-redirect://' },
        3: { name: 'Note', target: 'mobilenotes://' },
        4: { name: 'Mail', target: 'message://' },
        5: { name: 'WhatsApp', target: 'whatsapp://' },
        6: { name: 'Gemini', target: 'googlegemini://' },
        7: { name: 'Calendario', target: 'calshow://' },
        8: { name: 'Mappe', target: 'maps://' },
        9: { name: 'Impostazioni', target: 'App-prefs:' },
        0: { name: 'Comandi Rapidi', target: 'shortcuts://' }
      };

      const DEFAULT_IOS_ACTIONS = {
        minimize: 'Vai alla Home',
        maximize: 'Luminosita Alta',
        desktop: 'Vai alla Home',
        switch: 'App Precedente',
        taskview: 'App Precedente',
        snap_left: 'Split View',
        snap_right: 'Split View',
        close: 'Blocca Schermo'
      };

      const WINDOW_ACTIONS = [
        { id: 'minimize', danger: false, desc: 'IT: riduci · FR: réduis · ES: minimiza · EN: minimize' },
        { id: 'maximize', danger: false, desc: 'IT: ingrandisci · FR: agrandis · ES: maximiza · EN: maximize' },
        { id: 'desktop',  danger: false, desc: 'Win+D · desktop / bureau / escritorio' },
        { id: 'switch',   danger: false, desc: 'Alt+Tab · cambia / suivant / siguiente' },
        { id: 'taskview', danger: false, desc: 'Win+Tab · vista attività / task view' },
        { id: 'snap_left',  danger: false, desc: 'Win+← · sinistra / gauche / left' },
        { id: 'snap_right', danger: false, desc: 'Win+→ · destra / droite / right' },
        { id: 'close',    danger: true,  desc: 'IT: chiudi · FR: ferme · ES: cierra · EN: close' }
      ];

      const WIN_MEDIA_TOOLS = [
        { id: 'vol_down', icon: '🔉', sub: 'Vol -' },
        { id: 'vol_up', icon: '🔊', sub: 'Vol +' },
        { id: 'vol_mute', icon: '🔇', sub: 'Mute' },
        { id: 'media_prev', icon: '⏮', sub: 'Prev' },
        { id: 'media_play', icon: '⏯', sub: 'Play/Pause' },
        { id: 'media_next', icon: '⏭', sub: 'Next' },
        { id: 'screenshot', icon: '📸', sub: 'Win+Shift+S' },
        { id: 'copy', icon: '📋', sub: 'Ctrl+C' },
        { id: 'paste', icon: '📥', sub: 'Ctrl+V' },
        { id: 'undo', icon: '↩', sub: 'Ctrl+Z' },
        { id: 'save', icon: '💾', sub: 'Ctrl+S' },
        { id: 'lock', icon: '🔒', sub: 'Win+L', danger: true }
      ];

      const WIN_APPS = [
        { id: 'word', icon: '📘' },
        { id: 'explorer', icon: '📁' },
        { id: 'notepad', icon: '📝' },
        { id: 'calc', icon: '🧮' },
        { id: 'edge', icon: '🌐' },
        { id: 'settings', icon: '⚙' }
      ];

      const state = {
        lang: 'it',
        activeTab: 'assistant',
        platformMode: isIOS ? 'ios' : 'windows',
        winBackend: false,
        backendStateLoaded: false,
        targetWindow: '',
        handsFree: false,
        autoSpeak: true,
        ctrlSpeak: true,
        voiceURI: '',
        pace: 0.96,
        pitch: 1.0,
        messages: [],
        notes: [],
        winLabels: {},
        iosSlots: JSON.parse(JSON.stringify(DEFAULT_IOS_SLOTS)),
        iosActions: Object.assign({}, DEFAULT_IOS_ACTIONS),
        ctrlLogs: [],
        lastReply: '',
        orbState: 'idle',
        isListeningAI: false,
        isListeningCtrl: false,
        isDictatingNote: false,
        audioUnlocked: false,
        timerEnd: null,
        timerInterval: null
      };

      const $ = (id) => document.getElementById(id);
      function escapeHtml(str) {
        return String(str ?? '')
          .replace(/&/g, '&amp;')
          .replace(/</g, '&lt;')
          .replace(/>/g, '&gt;')
          .replace(/"/g, '&quot;')
          .replace(/'/g, '&#39;');
      }

      function apiFetch(path, options = {}) {
        const headers = Object.assign({}, options.headers || {});
        if (HAS_API_TOKEN) {
          headers['X-Ghost-Token'] = GHOST_API_TOKEN;
        }
        return fetch(path, Object.assign({ cache: 'no-store' }, options, { headers }));
      }

      let diskSaveTimer = null;
      let hasPendingDiskSave = false;

      function applyStateObject(p) {
        if (!p || typeof p !== 'object') return false;
        if (I18N[p.lang]) state.lang = p.lang;
        if (['assistant', 'control', 'notes'].includes(p.activeTab)) state.activeTab = p.activeTab;
        if (p.platformMode === 'windows' || p.platformMode === 'ios') state.platformMode = p.platformMode;
        if (typeof p.handsFree === 'boolean') state.handsFree = p.handsFree;
        if (typeof p.autoSpeak === 'boolean') state.autoSpeak = p.autoSpeak;
        if (typeof p.ctrlSpeak === 'boolean') state.ctrlSpeak = p.ctrlSpeak;
        if (typeof p.voiceURI === 'string' && p.voiceURI) state.voiceURI = p.voiceURI;
        if (typeof p.pace === 'number' && Number.isFinite(p.pace)) state.pace = p.pace;
        if (typeof p.pitch === 'number' && Number.isFinite(p.pitch)) state.pitch = p.pitch;
        if (Array.isArray(p.messages)) state.messages = p.messages.slice(-50);
        if (Array.isArray(p.notes)) state.notes = p.notes.slice(-100);
        if (p.winLabels && typeof p.winLabels === 'object') state.winLabels = Object.assign({}, p.winLabels);
        if (p.iosSlots && typeof p.iosSlots === 'object') {
          state.iosSlots = Object.assign(JSON.parse(JSON.stringify(DEFAULT_IOS_SLOTS)), p.iosSlots);
        }
        if (p.iosActions && typeof p.iosActions === 'object') {
          state.iosActions = Object.assign({}, DEFAULT_IOS_ACTIONS, p.iosActions);
        }
        return true;
      }

      function serializeState() {
        return {
          updatedAt: Date.now(),
          lang: state.lang,
          activeTab: state.activeTab,
          platformMode: state.platformMode,
          handsFree: state.handsFree,
          autoSpeak: state.autoSpeak,
          ctrlSpeak: state.ctrlSpeak,
          voiceURI: state.voiceURI,
          pace: state.pace,
          pitch: state.pitch,
          messages: state.messages.slice(-50),
          notes: state.notes.slice(-100),
          winLabels: state.winLabels,
          iosSlots: state.iosSlots,
          iosActions: state.iosActions
        };
      }

      function loadState() {
        try {
          const raw = localStorage.getItem(STORAGE_KEY);
          if (!raw) return;
          applyStateObject(JSON.parse(raw));
        } catch (e) {}
      }

      async function flushStateToDisk(keepalive = false) {
        if (!state.winBackend) return false;
        clearTimeout(diskSaveTimer);
        diskSaveTimer = null;
        hasPendingDiskSave = false;
        try {
          const payload = JSON.stringify(serializeState(), null, 2);
          const res = await apiFetch('/state', {
            method: 'POST',
            headers: { 'Content-Type': 'application/json; charset=utf-8' },
            body: payload,
            keepalive
          });
          return res.ok;
        } catch (e) {
          return false;
        }
      }

      function saveState(immediate = false) {
        const snapshot = serializeState();
        try {
          localStorage.setItem(STORAGE_KEY, JSON.stringify(snapshot));
        } catch (e) {}
        if (state.winBackend && state.backendStateLoaded) {
          if (immediate) {
            flushStateToDisk(false);
          } else {
            hasPendingDiskSave = true;
            clearTimeout(diskSaveTimer);
            diskSaveTimer = setTimeout(() => { flushStateToDisk(false); }, 250);
          }
        }
      }

      let toastTimer = null;
      function showToast(msg) {
        const el = $('toast');
        el.textContent = msg;
        el.classList.remove('hidden');
        clearTimeout(toastTimer);
        toastTimer = setTimeout(() => el.classList.add('hidden'), 3200);
      }

      function unlockAudio() {
        if (state.audioUnlocked) return;
        try {
          const Ctx = window.AudioContext || window.webkitAudioContext;
          if (Ctx) {
            const ctx = new Ctx();
            if (ctx.state === 'suspended') ctx.resume();
          }
          if ('speechSynthesis' in window) {
            const u = new SpeechSynthesisUtterance('');
            u.volume = 0;
            window.speechSynthesis.speak(u);
          }
          state.audioUnlocked = true;
        } catch (e) {}
      }

      function formatTime() {
        return new Date().toLocaleTimeString(I18N[state.lang].locale, { hour: '2-digit', minute: '2-digit' });
      }

      function cleanMarkdownText(text) {
        return text
          .replace(/```[\s\S]*?```/g, (m) => m.replace(/```[a-zA-Z]*\n?/g, '').replace(/```/g, ''))
          .replace(/`([^`]+)`/g, '$1')
          .replace(/\*\*([^*]+)\*\*/g, '$1')
          .replace(/\*([^*]+)\*/g, '$1')
          .replace(/__([^_]+)__/g, '$1')
          .replace(/^#{1,6}\s+/gm, '')
          .replace(/^\s*[-*•]\s+/gm, '- ')
          .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
          .replace(/[ \t]{2,}/g, ' ')
          .replace(/\n{3,}/g, '\n\n')
          .trim();
      }

      async function copyText(text) {
        if (state.winBackend) {
          try {
            await apiFetch('/setclipboard', { method: 'POST', body: text });
            showToast(I18N[state.lang].copied);
            return;
          } catch (e) {}
        }
        if (navigator.clipboard && window.isSecureContext) {
          try {
            await navigator.clipboard.writeText(text);
            showToast(I18N[state.lang].copied);
            return;
          } catch (e) {}
        }
        const ta = document.createElement('textarea');
        ta.value = text;
        ta.style.position = 'fixed';
        ta.style.opacity = '0';
        document.body.appendChild(ta);
        ta.select();
        try {
          document.execCommand('copy');
          showToast(I18N[state.lang].copied);
        } catch (e) {}
        document.body.removeChild(ta);
      }

      async function readClipboardText() {
        if (state.winBackend) {
          try {
            const res = await apiFetch('/clipboard');
            if (res.ok) {
              const d = await res.json();
              if (d && d.text) return d.text;
            }
          } catch (e) {}
        }
        try {
          if (navigator.clipboard && navigator.clipboard.readText) {
            return await navigator.clipboard.readText();
          }
        } catch (e) {}
        return '';
      }

      function playChime() {
        try {
          const Ctx = window.AudioContext || window.webkitAudioContext;
          if (!Ctx) return;
          const ctx = new Ctx();
          [523.25, 659.25, 783.99].forEach((freq, i) => {
            const osc = ctx.createOscillator();
            const gain = ctx.createGain();
            osc.type = 'sine';
            osc.frequency.value = freq;
            gain.gain.setValueAtTime(0.001, ctx.currentTime + i * 0.16);
            gain.gain.exponentialRampToValueAtTime(0.2, ctx.currentTime + i * 0.16 + 0.03);
            gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + i * 0.16 + 0.45);
            osc.connect(gain);
            gain.connect(ctx.destination);
            osc.start(ctx.currentTime + i * 0.16);
            osc.stop(ctx.currentTime + i * 0.16 + 0.48);
          });
        } catch (e) {}
      }

      // ==================== SPEECH SYNTHESIS ====================
      let speakToken = 0;

      function populateVoices() {
        if (!('speechSynthesis' in window)) return;
        const voices = window.speechSynthesis.getVoices();
        const match = voices.filter(v => v.lang.toLowerCase().startsWith(state.lang));
        const list = match.length ? match : voices;
        const sel = $('select-voice');
        sel.innerHTML = '';
        list.forEach(v => {
          const opt = document.createElement('option');
          opt.value = v.voiceURI;
          opt.textContent = `${v.name} (${v.lang})`;
          sel.appendChild(opt);
        });
        if (list.some(v => v.voiceURI === state.voiceURI)) {
          sel.value = state.voiceURI;
          return;
        }
        const prefs = FEMALE_VOICE_PREFS[state.lang] || [];
        let best = list.find(v => prefs.some(p => v.name.toLowerCase().includes(p))) || list[0];
        if (best) {
          state.voiceURI = best.voiceURI;
          sel.value = best.voiceURI;
        }
      }

      function stopSpeaking() {
        speakToken++;
        if ('speechSynthesis' in window) window.speechSynthesis.cancel();
        if (state.orbState === 'speaking') setOrbState('idle');
      }

      function splitIntoSentences(text) {
        const clean = cleanMarkdownText(text).replace(/\n+/g, '. ');
        const parts = clean.match(/[^.!?]+[.!?]*/g) || [clean];
        return parts.map(p => p.trim()).filter(Boolean);
      }

      function speak(text, allowHandsFreeResume = true) {
        if (!text || !('speechSynthesis' in window)) return;
        stopSpeaking();
        const myToken = speakToken;
        const chunks = splitIntoSentences(text);
        if (!chunks.length) return;

        const voices = window.speechSynthesis.getVoices();
        const selectedVoice = voices.find(v => v.voiceURI === state.voiceURI);
        let idx = 0;

        setOrbState('speaking');

        const speakNext = () => {
          if (myToken !== speakToken) return;
          if (idx >= chunks.length) {
            setOrbState('idle');
            if (allowHandsFreeResume && state.activeTab === 'assistant' && state.handsFree && !state.isListeningAI) {
              setTimeout(() => {
                if (myToken === speakToken && state.activeTab === 'assistant' && state.handsFree && state.orbState === 'idle') {
                  startListeningAI(true);
                }
              }, 450);
            }
            return;
          }
          const u = new SpeechSynthesisUtterance(chunks[idx++]);
          u.lang = I18N[state.lang].locale;
          u.rate = state.pace;
          u.pitch = state.pitch;
          if (selectedVoice) u.voice = selectedVoice;
          u.onend = speakNext;
          u.onerror = () => { if (myToken === speakToken) setOrbState('idle'); };
          window.speechSynthesis.speak(u);
        };

        speakNext();
      }

      function setOrbState(s) {
        state.orbState = s;
        const t = I18N[state.lang];
        const orb = $('btn-mic-orb');
        const dot = $('hud-dot');
        orb.classList.remove('orb-idle', 'orb-listening', 'orb-speaking');
        dot.classList.remove('listening', 'speaking');
        $('orb-mic-icon').classList.remove('hidden');
        $('orb-wave').classList.add('hidden');
        $('btn-mic-toggle').classList.remove('active-rec');

        if (s === 'listening') {
          orb.classList.add('orb-listening');
          dot.classList.add('listening');
          $('orb-mic-icon').classList.add('hidden');
          $('orb-wave').classList.remove('hidden');
          $('status-text').textContent = t.statusListening;
          $('ui-btn-mic').textContent = t.btnMicStop;
          $('btn-mic-toggle').classList.add('active-rec');
        } else if (s === 'speaking') {
          orb.classList.add('orb-speaking');
          dot.classList.add('speaking');
          $('orb-mic-icon').classList.add('hidden');
          $('orb-wave').classList.remove('hidden');
          $('status-text').textContent = t.statusSpeaking;
          $('ui-btn-mic').textContent = t.btnMicStart;
        } else {
          orb.classList.add('orb-idle');
          $('status-text').textContent = t.statusIdle;
          $('ui-btn-mic').textContent = t.btnMicStart;
        }
      }

      // ==================== MATH & UNIT CONVERTER ====================
      function safeEvaluateExpression(expr) {
        const tokens = expr.match(/\d+(?:\.\d+)?|[+\-*/()]/g);
        if (!tokens || tokens.join('') !== expr) return null;
        let pos = 0;
        const peek = () => tokens[pos];
        const consume = () => tokens[pos++];

        function parseExpr() {
          let left = parseTerm();
          if (left === null) return null;
          while (peek() === '+' || peek() === '-') {
            const op = consume();
            const right = parseTerm();
            if (right === null) return null;
            left = op === '+' ? left + right : left - right;
          }
          return left;
        }
        function parseTerm() {
          let left = parseFactor();
          if (left === null) return null;
          while (peek() === '*' || peek() === '/') {
            const op = consume();
            const right = parseFactor();
            if (right === null || (op === '/' && right === 0)) return null;
            left = op === '*' ? left * right : left / right;
          }
          return left;
        }
        function parseFactor() {
          if (peek() === '-') { consume(); const v = parseFactor(); return v === null ? null : -v; }
          if (peek() === '+') { consume(); return parseFactor(); }
          if (peek() === '(') {
            consume();
            const v = parseExpr();
            if (peek() !== ')') return null;
            consume();
            return v;
          }
          const n = consume();
          if (!n || !/^\d+(?:\.\d+)?$/.test(n)) return null;
          return parseFloat(n);
        }

        const res = parseExpr();
        if (res === null || pos !== tokens.length || !Number.isFinite(res)) return null;
        return res;
      }

      function tryUnitConversion(input) {
        const s = input.toLowerCase().replace(',', '.').replace(/\bgradi\b|\bdegrés\b|\bgrados\b|\bdegrees\b/g, '').trim();
        const uPat = '(km\\/h|kmh|mph|cv|cavalli|hp|kw|kilowatt|nm|newton\\s*metri|lb-?ft|°?c|celsius|°?f|fahrenheit|km|mi|miglia|miles|kg|lb|libbre|lbs|cm|in|pollici|inches|m|ft|piedi|feet)';
        const re = new RegExp('(\\d+(?:\\.\\d+)?)\\s*' + uPat + '\\s*(?:in|to|en|a|->|=)\\s*' + uPat + '\\b', 'i');
        const m = s.match(re);
        if (!m) return null;
        const val = parseFloat(m[1]);
        const norm = (u) => {
          u = u.replace('°', '').replace(/\s+/g, '').toLowerCase();
          if (u === 'kmh' || u === 'km/h') return 'km/h';
          if (u === 'mph') return 'mph';
          if (u === 'cv' || u === 'hp' || u === 'cavalli') return 'CV';
          if (u === 'kw' || u === 'kilowatt') return 'kW';
          if (u === 'nm' || u === 'newtonmetri') return 'Nm';
          if (u === 'lbft' || u === 'lb-ft') return 'lb-ft';
          if (u === 'c' || u === 'celsius') return '°C';
          if (u === 'f' || u === 'fahrenheit') return '°F';
          if (u === 'km') return 'km';
          if (u === 'mi' || u === 'miglia' || u === 'miles') return 'mi';
          if (u === 'kg') return 'kg';
          if (u === 'lb' || u === 'libbre' || u === 'lbs') return 'lb';
          if (u === 'cm') return 'cm';
          if (u === 'in' || u === 'pollici' || u === 'inches') return 'in';
          if (u === 'm') return 'm';
          if (u === 'ft' || u === 'piedi' || u === 'feet') return 'ft';
          return u;
        };
        const u1 = norm(m[2]), u2 = norm(m[3]);
        let res = null;
        if (u1 === 'km/h' && u2 === 'mph') res = val * 0.621371;
        else if (u1 === 'mph' && u2 === 'km/h') res = val / 0.621371;
        else if (u1 === 'CV' && u2 === 'kW') res = val * 0.735499;
        else if (u1 === 'kW' && u2 === 'CV') res = val / 0.735499;
        else if (u1 === 'Nm' && u2 === 'lb-ft') res = val * 0.737562;
        else if (u1 === 'lb-ft' && u2 === 'Nm') res = val / 0.737562;
        else if (u1 === '°C' && u2 === '°F') res = (val * 9 / 5) + 32;
        else if (u1 === '°F' && u2 === '°C') res = (val - 32) * 5 / 9;
        else if (u1 === 'km' && u2 === 'mi') res = val * 0.621371;
        else if (u1 === 'mi' && u2 === 'km') res = val / 0.621371;
        else if (u1 === 'kg' && u2 === 'lb') res = val * 2.20462;
        else if (u1 === 'lb' && u2 === 'kg') res = val / 2.20462;
        else if (u1 === 'cm' && u2 === 'in') res = val / 2.54;
        else if (u1 === 'in' && u2 === 'cm') res = val * 2.54;
        else if (u1 === 'm' && u2 === 'ft') res = val * 3.28084;
        else if (u1 === 'ft' && u2 === 'm') res = val / 3.28084;
        if (res === null) return null;
        const fmt = (n) => Number(n.toFixed(2)).toString().replace('.', state.lang === 'en' ? '.' : ',');
        return I18N[state.lang].convAnswer(fmt(val), u1, fmt(res), u2);
      }

      function tryMathCalculation(input) {
        let s = input.toLowerCase().trim();
        const pct = s.match(/(\d+(?:[.,]\d+)?)\s*(?:%|per\s*cento|pour\s*cent|por\s*ciento|percent)\s*(?:di|de|of)\s*(\d+(?:[.,]\d+)?)/i);
        if (pct) {
          const p = parseFloat(pct[1].replace(',', '.'));
          const base = parseFloat(pct[2].replace(',', '.'));
          return I18N[state.lang].calcAnswer(`${p}% × ${base}`, Number(((p / 100) * base).toFixed(4)));
        }
        const sq = s.match(/(?:radice\s*(?:quadrata)?\s*(?:di)?|racine\s*(?:carrée)?\s*(?:de)?|raíz\s*(?:cuadrada)?\s*(?:de)?|sqrt|square\s*root\s*(?:of)?)\s*(\d+(?:[.,]\d+)?)/i);
        if (sq) {
          const n = parseFloat(sq[1].replace(',', '.'));
          return I18N[state.lang].calcAnswer(`√${n}`, Number(Math.sqrt(n).toFixed(4)));
        }
        s = s.replace(/^(?:quanto\s+fa|calcola|combien\s+fait|calcule|cuánto\s+es|cuanto\s+es|calcula|calculate|what\s+is)\s+/i, '');
        s = s.replace(/\?/g, '').replace(/,/g, '.');
        s = s.replace(/\b(?:più|piu|plus|más|mas)\b/g, '+')
             .replace(/\b(?:meno|moins|menos|minus)\b/g, '-')
             .replace(/×/g, '*').replace(/÷/g, '/')
             .replace(/\b(?:per|fois|por|times|x)\b/g, '*')
             .replace(/\b(?:diviso|divisé\s+par|dividido\s+por|entre|divided\s+by)\b/g, '/');

        if (!/[+\-*/]/.test(s) || !/\d/.test(s)) return null;
        const cleaned = s.replace(/\s+/g, '');
        const val = safeEvaluateExpression(cleaned);
        if (val !== null) {
          return I18N[state.lang].calcAnswer(cleaned.replace(/\*/g, '×').replace(/\//g, '÷'), Number(val.toFixed(4)));
        }
        return null;
      }

      // ==================== TIMER ====================
      function formatDuration(sec) {
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        const s = sec % 60;
        const p = (n) => String(n).padStart(2, '0');
        return h > 0 ? `${p(h)}:${p(m)}:${p(s)}` : `${p(m)}:${p(s)}`;
      }

      function cancelTimer(announce = false) {
        if (state.timerInterval) clearInterval(state.timerInterval);
        state.timerInterval = null;
        state.timerEnd = null;
        $('timer-pill').classList.add('hidden');
        if (announce) replyAssistant(I18N[state.lang].timerCancelled);
      }

      function startTimer(seconds, label) {
        cancelTimer(false);
        state.timerEnd = Date.now() + seconds * 1000;
        $('timer-pill').classList.remove('hidden');
        const tick = () => {
          const left = Math.max(0, Math.ceil((state.timerEnd - Date.now()) / 1000));
          $('timer-display').textContent = formatDuration(left);
          if (left <= 0) {
            cancelTimer(false);
            playChime();
            replyAssistant(I18N[state.lang].timerDone);
            showToast(I18N[state.lang].timerDone);
          }
        };
        tick();
        state.timerInterval = setInterval(tick, 500);
        replyAssistant(I18N[state.lang].timerSet(label));
      }

      // ==================== CHAT & NOTES ====================
      function renderMsg(role, text, time) {
        const t = I18N[state.lang];
        const row = document.createElement('div');
        row.className = 'msg-row ' + role;
        const bubble = document.createElement('div');
        bubble.className = 'bubble';

        const head = document.createElement('div');
        head.className = 'bubble-head';
        head.innerHTML = `<span class="bubble-author">${role === 'user' ? t.youLabel : 'GHOST'}</span><span class="bubble-time mono">${time}</span>`;
        const body = document.createElement('div');
        body.textContent = text;
        bubble.appendChild(head);
        bubble.appendChild(body);

        if (role === 'assistant') {
          const act = document.createElement('div');
          act.className = 'bubble-actions';
          const b1 = document.createElement('button');
          b1.type = 'button';
          b1.className = 'mini-btn';
          b1.textContent = '🔊 ' + t.replay;
          b1.onclick = () => { unlockAudio(); speak(text, false); };

          const b2 = document.createElement('button');
          b2.type = 'button';
          b2.className = 'mini-btn';
          b2.textContent = '📋 ' + t.copy;
          b2.onclick = () => copyText(text);

          act.appendChild(b1);
          act.appendChild(b2);
          bubble.appendChild(act);
        }

        row.appendChild(bubble);
        $('chat-feed').appendChild(row);
        $('chat-feed').scrollTop = $('chat-feed').scrollHeight;
      }

      function addMessage(role, text, isWelcome = false) {
        const time = formatTime();
        renderMsg(role, text, time);
        if (role === 'assistant' && !isWelcome) state.lastReply = text;
        state.messages.push({ role, text, time });
        saveState();
      }

      function replyAssistant(text) {
        addMessage('assistant', text);
        if (state.autoSpeak) speak(text, true);
      }

      function renderNotes() {
        const list = $('notes-list');
        $('ui-notes-count').textContent = String(state.notes.length);
        list.innerHTML = '';
        if (!state.notes.length) {
          list.innerHTML = `<div style="font-size:12px;color:#71717A;padding:12px 0;">${I18N[state.lang].notesEmpty}</div>`;
          return;
        }
        state.notes.forEach((n, idx) => {
          const item = document.createElement('div');
          item.className = 'note-item';
          const left = document.createElement('div');
          left.style.minWidth = '0';
          const txt = document.createElement('div');
          txt.className = 'note-text';
          txt.textContent = n.text;
          const meta = document.createElement('div');
          meta.className = 'note-meta mono';
          meta.textContent = n.time;
          left.appendChild(txt);
          left.appendChild(meta);

          const right = document.createElement('div');
          right.style.display = 'flex';
          right.style.gap = '4px';
          right.style.flexShrink = '0';

          const bSpeak = document.createElement('button');
          bSpeak.className = 'mini-btn';
          bSpeak.textContent = '🔊';
          bSpeak.onclick = () => { unlockAudio(); speak(n.text, false); };

          const bCopy = document.createElement('button');
          bCopy.className = 'mini-btn';
          bCopy.textContent = '📋';
          bCopy.onclick = () => copyText(n.text);

          const bDel = document.createElement('button');
          bDel.className = 'mini-btn';
          bDel.textContent = '✕';
          bDel.onclick = () => { state.notes.splice(idx, 1); saveState(); renderNotes(); };

          right.appendChild(bSpeak);
          right.appendChild(bCopy);
          right.appendChild(bDel);
          item.appendChild(left);
          item.appendChild(right);
          list.appendChild(item);
        });
      }

      function addNote(text) {
        const clean = text.trim();
        if (!clean) return;
        state.notes.unshift({ text: clean, time: new Date().toLocaleString(I18N[state.lang].locale) });
        saveState();
        renderNotes();
      }

      function exportTextFile(filename, content, mime = 'text/plain;charset=utf-8') {
        const blob = new Blob([content], { type: mime });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = filename;
        a.rel = 'noopener';
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
        setTimeout(() => URL.revokeObjectURL(url), 10000);
        showToast(I18N[state.lang].exported);
      }

      function exportChat() {
        const t = I18N[state.lang];
        const lines = [`GHOST by Emanuele Zavagnin (MIT) — ${t.langName} (${new Date().toLocaleString(t.locale)})\n==================================================\n`];
        state.messages.forEach(m => lines.push(`[${m.time}] ${m.role === 'user' ? t.youLabel.toUpperCase() : 'GHOST'}:\n${m.text}\n`));
        if (state.notes.length) {
          lines.push('\n--- NOTES ---\n');
          state.notes.forEach((n, i) => lines.push(`${i + 1}. [${n.time}] ${n.text}`));
        }
        exportTextFile(`Ghost_${new Date().toISOString().slice(0, 10)}.txt`, lines.join('\n'));
      }

      async function exportIosHtml() {
        if (state.winBackend) {
          try {
            const res = await apiFetch('/export-ios');
            if (res.ok) {
              const cleanHtml = await res.text();
              exportTextFile('Ghost_iOS.html', cleanHtml, 'text/html;charset=utf-8');
              return;
            }
          } catch (e) {}
        }
        const clone = document.documentElement.cloneNode(true);
        const clearIds = [
          'chat-feed', 'notes-list', 'logList', 'commands-grid', 'quick-chips',
          'slotsGrid', 'actionsGrid', 'winMediaGrid', 'winAppsGrid', 'select-voice',
          'interim-text', 'mic-alert', 'ctrl-mic-alert', 'json-storage-status', 'oss-credit-box'
        ];
        clearIds.forEach(id => {
          const el = clone.querySelector('#' + id);
          if (el) el.innerHTML = '';
        });
        ['settings-modal', 'toast', 'timer-pill', 'btn-quit', 'targetWinBadge', 'mic-alert', 'ctrl-mic-alert', 'turnkey-win-box', 'btn-export-android'].forEach(id => {
          const el = clone.querySelector('#' + id);
          if (el) el.classList.add('hidden');
        });
        let htmlDoc = '<!DOCTYPE html>\n' + clone.outerHTML;
        if (HAS_API_TOKEN) {
          htmlDoc = htmlDoc.split(GHOST_API_TOKEN).join('');
        }
        exportTextFile('Ghost_iOS.html', htmlDoc, 'text/html;charset=utf-8');
      }

      function updateReaderStats() {
        const txt = $('reader-textarea').value.trim();
        const words = txt ? txt.split(/\s+/).length : 0;
        const chars = txt.length;
        const secs = Math.max(0, Math.round(words / 2.5));
        $('reader-stats').textContent = I18N[state.lang].statsFmt(words, chars, secs);
      }

      // ==================== WINDOWS & iOS CONTROL ====================
      function setCtrlStatus(msg) {
        $('ctrlStatusText').innerHTML = `${escapeHtml(I18N[state.lang].ctrlStatusLbl)}: <strong>${escapeHtml(msg)}</strong>`;
      }

      function addLog(text) {
        const time = new Date().toTimeString().slice(0, 8);
        state.ctrlLogs.unshift({ text, time });
        if (state.ctrlLogs.length > 14) state.ctrlLogs.pop();
        renderLogs();
      }

      function renderLogs() {
        const ul = $('logList');
        if (!state.ctrlLogs.length) {
          ul.innerHTML = `<li style="color:#71717A;border:none;"><span>${I18N[state.lang].logEmpty}</span><span class="mono">--:--:--</span></li>`;
          return;
        }
        ul.innerHTML = state.ctrlLogs.map(x => `<li><span>${escapeHtml(x.text)}</span><span class="mono" style="color:#71717A;flex-shrink:0;">${escapeHtml(x.time)}</span></li>`).join('');
      }

      function flashEl(id) {
        const el = $(id);
        if (!el) return;
        el.classList.add('flash');
        setTimeout(() => el.classList.remove('flash'), 500);
      }

      function buildIosUrl(raw) {
        const v = (raw || '').trim();
        if (!v) return null;
        if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(v)) return v;
        return 'shortcuts://run-shortcut?name=' + encodeURIComponent(v);
      }

      function launchIos(raw, label) {
        const t = I18N[state.lang];
        const url = buildIosUrl(raw);
        if (!url) {
          const e = t.iosNoTarget(label);
          setCtrlStatus(e);
          showToast(e);
          return;
        }
        const msg = t.iosLaunchLog(label, raw);
        setCtrlStatus(msg);
        addLog(msg);
        showToast(msg);
        if (state.ctrlSpeak) speak(label, false);
        window.location.href = url;
      }

      async function triggerSlot(n) {
        const t = I18N[state.lang];
        flashEl('slot-card-' + n);
        if (state.platformMode === 'ios') {
          const s = state.iosSlots[n] || { name: 'App ' + n, target: '' };
          launchIos(s.target, s.name || ('Slot ' + n));
          return;
        }
        const lbl = state.winLabels[n] || ('Slot ' + n);
        const msg = t.openSlotLog(n, state.winLabels[n] || '');
        setCtrlStatus(msg);
        addLog(msg);
        if (state.winBackend) {
          try {
            const res = await apiFetch('/open?n=' + n, { method: 'POST' });
            if (res.ok) {
              showToast(t.winExecToast(lbl));
              if (state.ctrlSpeak) speak(lbl, false);
              setTimeout(refreshTargetWindow, 350);
              return;
            }
          } catch (e) {}
        }
        showToast(t.winSimToast(lbl));
        if (state.ctrlSpeak) speak(lbl, false);
      }

      async function triggerAction(name) {
        const t = I18N[state.lang];
        flashEl('act-card-' + name);
        if (state.platformMode === 'ios') {
          const target = state.iosActions[name] || DEFAULT_IOS_ACTIONS[name];
          launchIos(target, t.actLabels[name] || t.mediaLabels[name] || name);
          return;
        }
        const lbl = t.actLabels[name] || t.mediaLabels[name] || name;
        const msg = '[Win] ' + lbl;
        setCtrlStatus(msg);
        addLog(msg);
        if (state.winBackend) {
          try {
            const res = await apiFetch('/action?name=' + encodeURIComponent(name), { method: 'POST' });
            if (res.ok) {
              const d = await res.json();
              if (d && typeof d.targetWindow === 'string') updateTargetBadge(d.targetWindow);
              showToast(t.winExecToast(lbl));
              if (state.ctrlSpeak) speak(lbl, false);
              return;
            }
          } catch (e) {}
        }
        showToast(t.winSimToast(lbl));
        if (state.ctrlSpeak) speak(lbl, false);
      }

      async function launchWinApp(appKey) {
        const t = I18N[state.lang];
        const lbl = t.appLabels[appKey] || appKey;
        addLog('[Win] ' + lbl);
        if (state.winBackend) {
          try {
            const res = await apiFetch('/launch?app=' + encodeURIComponent(appKey), { method: 'POST' });
            if (res.ok) {
              showToast(t.winExecToast(lbl));
              if (state.ctrlSpeak) speak(lbl, false);
              setTimeout(refreshTargetWindow, 600);
              return;
            }
          } catch (e) {}
        }
        showToast(t.winSimToast(lbl));
        if (state.ctrlSpeak) speak(lbl, false);
      }

      // ==================== RENDER GRIDS & UI ====================
      function renderCommandsGrid() {
        const grid = $('commands-grid');
        grid.innerHTML = '';
        I18N[state.lang].commands.forEach(c => {
          const b = document.createElement('button');
          b.type = 'button';
          b.className = 'cmd-btn';
          b.innerHTML = `<div class="cmd-top"><span class="cmd-num mono">${c.num}</span><span class="cmd-key mono">[${c.key}]</span></div><span class="cmd-lbl">${c.label}</span>`;
          b.onclick = () => { unlockAudio(); executeQuickCommand(c.num); };
          grid.appendChild(b);
        });
      }

      function renderQuickChips() {
        const bar = $('quick-chips');
        bar.innerHTML = '';
        I18N[state.lang].quickChips.forEach(q => {
          const b = document.createElement('button');
          b.type = 'button';
          b.className = 'chip';
          b.textContent = q;
          b.onclick = () => { unlockAudio(); processAssistantInput(q); };
          bar.appendChild(b);
        });
      }

      function renderControlGrids() {
        const t = I18N[state.lang];
        const isWin = state.platformMode === 'windows';

        const sg = $('slotsGrid');
        sg.innerHTML = '';
        SLOTS.forEach(n => {
          const card = document.createElement('div');
          card.id = 'slot-card-' + n;
          card.className = 'slot-card';
          card.onclick = () => { unlockAudio(); triggerSlot(n); };
          card.innerHTML = `<div class="slot-top"><span class="slot-num">“${n}” (${t.numWords[n]})</span><span class="slot-tag mono">${isWin ? 'Win+' + n : 'iOS ' + n}</span></div>`;

          if (isWin) {
            const inp = document.createElement('input');
            inp.className = 'field-input';
            inp.placeholder = t.winPh[n];
            inp.value = state.winLabels[n] || '';
            inp.onclick = (e) => e.stopPropagation();
            inp.oninput = (e) => { state.winLabels[n] = e.target.value; saveState(); };
            card.appendChild(inp);
          } else {
            const d = state.iosSlots[n] || { name: '', target: '' };
            const i1 = document.createElement('input');
            i1.className = 'field-input';
            i1.placeholder = 'App ' + n;
            i1.value = d.name || '';
            i1.onclick = (e) => e.stopPropagation();
            i1.oninput = (e) => { state.iosSlots[n].name = e.target.value; saveState(); };

            const i2 = document.createElement('input');
            i2.className = 'field-input mono';
            i2.style.fontSize = '11px';
            i2.placeholder = 'URL / Shortcut';
            i2.value = d.target || '';
            i2.onclick = (e) => e.stopPropagation();
            i2.oninput = (e) => { state.iosSlots[n].target = e.target.value; saveState(); };

            card.appendChild(i1);
            card.appendChild(i2);
          }
          sg.appendChild(card);
        });

        const ag = $('actionsGrid');
        ag.innerHTML = '';
        WINDOW_ACTIONS.forEach(a => {
          const card = document.createElement('div');
          card.id = 'act-card-' + a.id;
          card.className = 'action-card' + (a.danger ? ' danger' : '');
          card.onclick = () => { unlockAudio(); triggerAction(a.id); };
          card.innerHTML = `<div class="act-title">“${t.actLabels[a.id]}”</div><div class="act-desc">${a.desc}</div>`;
          if (!isWin) {
            const inp = document.createElement('input');
            inp.className = 'field-input mono';
            inp.style.fontSize = '11px';
            inp.value = state.iosActions[a.id] || '';
            inp.onclick = (e) => e.stopPropagation();
            inp.oninput = (e) => { state.iosActions[a.id] = e.target.value; saveState(); };
            card.appendChild(inp);
          }
          ag.appendChild(card);
        });

        const mg = $('winMediaGrid');
        mg.innerHTML = '';
        WIN_MEDIA_TOOLS.forEach(item => {
          const b = document.createElement('button');
          b.type = 'button';
          b.className = 'tool-tile' + (item.danger ? ' danger' : '');
          b.innerHTML = `<span style="font-size:18px;">${item.icon}</span><span>${t.mediaLabels[item.id]}</span><span class="sub mono">${item.sub}</span>`;
          b.onclick = () => { unlockAudio(); triggerAction(item.id); };
          mg.appendChild(b);
        });

        const apg = $('winAppsGrid');
        apg.innerHTML = '';
        WIN_APPS.forEach(app => {
          const b = document.createElement('button');
          b.type = 'button';
          b.className = 'tool-tile';
          b.innerHTML = `<span style="font-size:18px;">${app.icon}</span><span>${t.appLabels[app.id]}</span>`;
          b.onclick = () => { unlockAudio(); launchWinApp(app.id); };
          apg.appendChild(b);
        });
      }

      function updateControlChrome() {
        const t = I18N[state.lang];
        const isWin = state.platformMode === 'windows';
        $('modeWinBtn').classList.toggle('active', isWin);
        $('modeIosBtn').classList.toggle('active', !isWin);
        $('ui-ctrl-title').textContent = isWin ? t.ctrlTitleWin : t.ctrlTitleIos;
        $('ui-ctrl-sub').textContent = t.ctrlSub;
        $('modeBadge').textContent = isWin ? (state.winBackend ? t.ctrlBadgeWinOn : t.ctrlBadgeWinOff) : t.ctrlBadgeIos;
        $('slotsTitle').textContent = isWin ? t.ctrlSlotsWin : t.ctrlSlotsIos;
        $('actionsTitle').textContent = isWin ? t.ctrlActionsWin : t.ctrlActionsIos;
        $('ui-media-title').textContent = t.mediaTitle;
        $('ui-apps-title').textContent = t.appsTitle;
        $('ui-log-title').textContent = t.logTitle;
        $('resetIosBtn').textContent = t.ctrlResetIos;
        $('resetIosBtn').classList.toggle('hidden', isWin);
        $('winExtraSection').classList.toggle('hidden', !isWin);
        $('iosHelp').classList.toggle('hidden', isWin);
        $('ui-ios-help-summary').textContent = t.iosHelpSummary;
        $('ui-ios-help-body').innerHTML = t.iosHelpBody;
        $('ctrlMicLabel').textContent = state.isListeningCtrl ? t.ctrlMicStop : t.ctrlMicStart;
        $('ctrlMicBtn').classList.toggle('active', state.isListeningCtrl);
        renderControlGrids();
        renderLogs();
        updateTargetBadge(state.targetWindow);
      }

      function updateTabs() {
        ['assistant', 'control', 'notes'].forEach(tab => {
          $('view-' + tab).classList.toggle('hidden', state.activeTab !== tab);
          $('tab-' + tab).classList.toggle('active', state.activeTab === tab);
        });
      }

      function applyLanguage() {
        const t = I18N[state.lang];
        document.documentElement.lang = state.lang;
        $('ui-host-badge').textContent = state.winBackend ? t.badgeWin : (isIOS ? t.badgeIos : t.badgeLocal);
        $('host-badge-wrap').classList.toggle('connected', state.winBackend);
        $('hud-locale').textContent = t.locale;
        $('ui-subtitle').textContent = t.subtitle;
        $('tab-assistant').textContent = t.tabAssistant;
        $('tab-control').textContent = t.tabControl;
        $('tab-notes').textContent = t.tabNotes;
        $('btn-quit').textContent = t.btnQuit;
        $('ui-btn-stop').textContent = t.btnStop;
        $('ui-btn-send').textContent = t.btnSend;
        $('ui-hf-label').textContent = t.hfLabel;
        $('ui-hf-sub').textContent = t.hfSub;
        $('ui-cmd-title').textContent = t.cmdTitle;
        $('ui-cmd-hint').textContent = t.cmdHint;
        $('ui-cross-tip').innerHTML = t.crossTip;
        $('chat-input').placeholder = t.inputPlaceholder;

        $('ui-settings-title').textContent = t.settingsTitle;
        $('ui-autospeak-label').textContent = t.autospeakLabel;
        $('ui-autospeak-sub').textContent = t.autospeakSub;
        $('ui-ctrlspeak-label').textContent = t.ctrlspeakLabel;
        $('ui-ctrlspeak-sub').textContent = t.ctrlspeakSub;
        $('ui-voice-label').textContent = t.voiceLabel;
        $('ui-pace-label').textContent = t.paceLabel;
        $('ui-pitch-label').textContent = t.pitchLabel;
        $('btn-test-voice').textContent = t.testVoiceBtn;
        $('btn-export-ios').textContent = '🍎 ' + t.exportIosBtn;
        $('btn-export-android').textContent = '🤖 ' + t.exportAndroidBtn;
        $('ui-turnkey-title').textContent = t.turnkeyTitle;
        $('btn-create-shortcut').textContent = t.shortcutBtn;
        $('btn-export-github').textContent = t.githubBtn;
        $('btn-export-json').textContent = '💾 ' + t.exportJsonBtn;
        $('btn-import-json').textContent = '📂 ' + t.importJsonBtn;
        $('json-storage-status').innerHTML = state.winBackend ? t.jsonStatusWin : t.jsonStatusLocal;
        if ($('oss-credit-box')) $('oss-credit-box').innerHTML = t.ossCredit;
        $('btn-clear-chat').textContent = t.clearChatBtn;

        $('ui-notes-title').textContent = t.notesTitle;
        $('note-input').placeholder = t.notePlaceholder;
        $('btn-dictate-note').textContent = state.isDictatingNote ? t.btnDictateStop : t.btnDictateNote;
        $('btn-read-notes').textContent = '🔊 ' + t.btnReadNotes;
        $('btn-export-notes').textContent = '⬇ ' + t.btnExportNotes;
        $('btn-clear-notes').textContent = '🗑 ' + t.btnClearNotes;
        $('ui-studio-title').textContent = t.studioTitle;
        $('reader-textarea').placeholder = t.readerPlaceholder;
        $('btn-load-clip').textContent = '📋 ' + t.btnLoadClip;
        $('btn-read-box').textContent = '🔊 ' + t.btnReadBox;
        $('btn-stop-box').textContent = '⏹ ' + t.btnStop;
        $('btn-clean-box').textContent = '✨ ' + t.btnCleanBox;
        $('btn-copy-box').textContent = '📄 ' + t.btnCopyBox;
        $('btn-clear-box').textContent = '✕ ' + t.btnClearBox;
        $('ui-cleaner-tip').innerHTML = t.cleanerTip;

        document.querySelectorAll('.lang-btn').forEach(b => b.classList.toggle('active', b.dataset.lang === state.lang));
        document.querySelectorAll('.pace-btn').forEach(b => {
          b.textContent = `${t.paceNames[b.dataset.pace]} (${b.dataset.pace}x)`;
          b.classList.toggle('active', parseFloat(b.dataset.pace) === state.pace);
        });

        $('pace-badge').textContent = state.pace + 'x';
        $('pitch-badge').textContent = state.pitch.toFixed(2);
        $('range-pitch').value = String(state.pitch);
        $('toggle-handsfree').classList.toggle('on', state.handsFree);
        $('toggle-handsfree').setAttribute('aria-checked', String(state.handsFree));
        $('toggle-autospeak').classList.toggle('on', state.autoSpeak);
        $('toggle-autospeak').setAttribute('aria-checked', String(state.autoSpeak));
        $('toggle-ctrlspeak').classList.toggle('on', state.ctrlSpeak);
        $('toggle-ctrlspeak').setAttribute('aria-checked', String(state.ctrlSpeak));

        renderCommandsGrid();
        renderQuickChips();
        renderNotes();
        updateReaderStats();
        populateVoices();
        setOrbState(state.orbState);
        updateControlChrome();
        setCtrlStatus(state.isListeningCtrl ? t.ctrlListening(t.locale) : t.ctrlReady);
      }

      // ==================== VOICE COMMAND PARSER ====================
      const SLOT_MAP = {
        '0':0,'10':0,'zero':0,'zéro':0,'cero':0,'dieci':0,'dix':0,'diez':0,'ten':0,
        '1':1,'uno':1,'una':1,'un':1,'une':1,'one':1,
        '2':2,'due':2,'deux':2,'dos':2,'two':2,
        '3':3,'tre':3,'trois':3,'tres':3,'three':3,
        '4':4,'quattro':4,'quatre':4,'cuatro':4,'four':4,
        '5':5,'cinque':5,'cinq':5,'cinco':5,'five':5,
        '6':6,'sei':6,'six':6,'seis':6,
        '7':7,'sette':7,'sept':7,'siete':7,'seven':7,
        '8':8,'otto':8,'huit':8,'ocho':8,'eight':8,
        '9':9,'nove':9,'neuf':9,'nueve':9,'nine':9
      };

      const CMD_NUM_MAP = Object.assign({}, SLOT_MAP, {
        '10':10,'dieci':10,'dix':10,'diez':10,'ten':10,
        '11':11,'undici':11,'onze':11,'once':11,'eleven':11,
        '12':12,'dodici':12,'douze':12,'doce':12,'twelve':12
      });

      function detectLangSwitch(clean) {
        if (/^(italiano|italian|italien|parla italiano)$/.test(clean)) return 'it';
        if (/^(francese|français|francais|french|francés|parle français)$/.test(clean)) return 'fr';
        if (/^(spagnolo|español|espanol|spanish|espagnol|habla español)$/.test(clean)) return 'es';
        if (/^(inglese|english|anglais|inglés|ingles|speak english)$/.test(clean)) return 'en';
        return null;
      }

      function detectWindowsAction(clean) {
        if (/^(desktop|mostra desktop|vai al desktop|scrivania|bureau|affiche bureau|escritorio|home|show desktop)$/.test(clean)) return 'desktop';
        if (/^(riduci|riduci a icona|minimizza|abbassa|réduis|réduire|minimise|minimiza|minimize)$/.test(clean)) return 'minimize';
        if (/^(ingrandisci|ingrandire|massimizza|schermo intero|agrandis|agrandir|maximise|maximiza|maximize)$/.test(clean)) return 'maximize';
        if (/^(cambia finestra|cambia|successivo|suivant|siguiente|switch window|switch|next)$/.test(clean)) return 'switch';
        if (/^(vista attività|task view|vue tâches|vista tareas)$/.test(clean)) return 'taskview';
        if (/^(affianca sinistra|sinistra|ancrer gauche|gauche|mitad izquierda|snap left)$/.test(clean)) return 'snap_left';
        if (/^(affianca destra|destra|ancrer droite|droite|mitad derecha|snap right)$/.test(clean)) return 'snap_right';
        if (/^(chiudi finestra|chiudi|chiudere|ferme fenêtre|ferme|cierra ventana|cierra|close window|close)$/.test(clean)) return 'close';
        if (/^(alza volume|alza il volume|volume su|monte le volume|sube volumen|volume up)$/.test(clean)) return 'vol_up';
        if (/^(abbassa volume|abbassa il volume|volume giù|baisse le volume|baja volumen|volume down)$/.test(clean)) return 'vol_down';
        if (/^(muto|silenzia|muet|mute)$/.test(clean)) return 'vol_mute';
        if (/^(play|pausa|pause|lecture|riproduci)$/.test(clean)) return 'media_play';
        if (/^(prossima traccia|traccia successiva|piste suivante|siguiente canción|next track)$/.test(clean)) return 'media_next';
        if (/^(traccia precedente|piste précédente|canción anterior|previous track)$/.test(clean)) return 'media_prev';
        if (/^(screenshot|cattura schermo|fai uno screenshot|capture|captura)$/.test(clean)) return 'screenshot';
        if (/^(copia testo|copia selezione|copier texte|copier sélection|copiar texto|copy text|copy selection)$/.test(clean)) return 'copy';
        if (/^(incolla|coller|pegar|paste)$/.test(clean)) return 'paste';
        if (/^(annulla|annuler|deshacer|undo)$/.test(clean)) return 'undo';
        if (/^(salva|enregistrer|guardar|save)$/.test(clean)) return 'save';
        if (/^(blocca pc|blocca schermo|blocca|verrouille|bloquear pc|lock pc|lock)$/.test(clean)) return 'lock';
        return null;
      }

      async function runSystemStatus() {
        const t = I18N[state.lang];
        if (state.winBackend) {
          try {
            const res = await apiFetch('/sysinfo');
            if (res.ok) {
              const d = await res.json();
              replyAssistant(t.sysWinReply(d));
              return;
            }
          } catch (e) {}
        }
        const timerStr = state.timerEnd
          ? t.timerRemaining(formatDuration(Math.max(0, Math.ceil((state.timerEnd - Date.now()) / 1000))))
          : t.timerNone;
        const plat = isIOS ? 'iOS' : (navigator.platform || 'Browser');
        replyAssistant(t.sysBrowserReply(state.notes.length, timerStr, t.langName, plat));
      }

      async function executeQuickCommand(num) {
        const t = I18N[state.lang];
        switch (num) {
          case 1: toggleMicAI(); break;
          case 2:
            if (!state.lastReply) replyAssistant(t.noLastReply);
            else speak(state.lastReply, false);
            break;
          case 3: stopSpeaking(); break;
          case 4:
            stopSpeaking();
            state.messages = [];
            state.lastReply = '';
            saveState();
            $('chat-feed').innerHTML = '';
            addMessage('assistant', t.welcomeMsg, true);
            showToast(t.chatCleared);
            break;
          case 5: {
            const next = LANG_ORDER[(LANG_ORDER.indexOf(state.lang) + 1) % LANG_ORDER.length];
            switchLanguage(next, true);
            break;
          }
          case 6: {
            const now = new Date();
            const time = now.toLocaleTimeString(t.locale, { hour: '2-digit', minute: '2-digit' });
            const date = now.toLocaleDateString(t.locale, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
            replyAssistant(t.timeAnswer(time, date));
            break;
          }
          case 7: {
            const clip = await readClipboardText();
            if (!clip.trim()) replyAssistant(t.clipEmpty);
            else {
              $('reader-textarea').value = clip;
              updateReaderStats();
              replyAssistant(cleanMarkdownText(clip));
            }
            break;
          }
          case 8: await runSystemStatus(); break;
          case 9: {
            const nextP = PACE_ORDER[(PACE_ORDER.indexOf(state.pace) + 1) % PACE_ORDER.length];
            state.pace = nextP;
            saveState();
            applyLanguage();
            const msg = t.paceChanged(t.paceNames[String(nextP)], nextP);
            showToast(msg);
            if (state.autoSpeak) speak(msg, false);
            break;
          }
          case 10:
            if (!state.lastReply) showToast(t.noLastReply);
            else copyText(state.lastReply);
            break;
          case 11: exportChat(); break;
          case 12: replyAssistant(t.helpSpeech); break;
        }
      }

      async function processAssistantInput(raw) {
        const text = raw.trim();
        if (!text) return;
        const clean = text.toLowerCase().replace(/[.,!?;:]/g, '').trim();
        const t = I18N[state.lang];

        const langSw = detectLangSwitch(clean);
        if (langSw) { switchLanguage(langSw, true); return; }

        if (/^(controllo|controllo windows|contrôle|control|windows control)$/.test(clean)) { setTab('control'); return; }
        if (/^(note|notes|notas|utilità|studio word|outils|tools)$/.test(clean)) { setTab('notes'); return; }

        const openSlot = clean.match(/^(?:apri|ouvre|abre|open|slot)\s+(\S+)$/);
        if (openSlot && Object.prototype.hasOwnProperty.call(SLOT_MAP, openSlot[1])) {
          triggerSlot(SLOT_MAP[openSlot[1]]);
          return;
        }

        const openApp = clean.match(/^(?:apri|avvia|ouvre|lance|abre|open|launch)\s+(.+)$/);
        if (openApp) {
          const tgt = openApp[1];
          if (/word/.test(tgt)) { launchWinApp('word'); return; }
          if (/esplora|explorateur|explorador|explorer|file/.test(tgt)) { launchWinApp('explorer'); return; }
          if (/blocco note|bloc-notes|bloc de notas|notepad/.test(tgt)) { launchWinApp('notepad'); return; }
          if (/calcolatrice|calculatrice|calculadora|calc/.test(tgt)) { launchWinApp('calc'); return; }
          if (/edge|browser/.test(tgt)) { launchWinApp('edge'); return; }
          if (/impostazioni|paramètres|ajustes|settings/.test(tgt)) { launchWinApp('settings'); return; }
        }

        const winAct = detectWindowsAction(clean);
        if (winAct) { triggerAction(winAct); return; }

        if (CMD_NUM_MAP[clean] && clean !== '0') { executeQuickCommand(CMD_NUM_MAP[clean]); return; }
        const cmdPref = clean.match(/^(?:comando|numero|commande|numéro|command|number)\s+(\S+)$/);
        if (cmdPref && CMD_NUM_MAP[cmdPref[1]] && cmdPref[1] !== '0') {
          executeQuickCommand(CMD_NUM_MAP[cmdPref[1]]);
          return;
        }

        if (/^(ripeti|répète|répéter|repite|repeat)$/.test(clean)) { executeQuickCommand(2); return; }
        if (/^(silenzio|ferma|stop|basta|silence|silencio)$/.test(clean)) { executeQuickCommand(3); return; }
        if (/^(nuova chat|nouveau chat|nuevo chat|new chat)$/.test(clean)) { executeQuickCommand(4); return; }
        if (/^(cambia lingua|changer de langue|cambiar idioma|change language)$/.test(clean)) { executeQuickCommand(5); return; }
        if (/^(copia|copia ultima risposta|copier|copiar|copy)$/.test(clean)) { executeQuickCommand(10); return; }
        if (/^(esporta|esporta chat|exporter|exportar|export)$/.test(clean)) { executeQuickCommand(11); return; }
        if (/^(guida|guida comandi|guide|guía|help|aiuto)$/.test(clean)) { executeQuickCommand(12); return; }

        addMessage('user', text);

        if (/(?:che\s+ore|che\s+ora|ora\s+esatta|che\s+giorno|data\s+di\s+oggi|quelle\s+heure|quel\s+jour|qué\s+hora|que\s+hora|what\s+time|what\s+day|today'?s\s+date)/i.test(clean)) {
          const now = new Date();
          const time = now.toLocaleTimeString(t.locale, { hour: '2-digit', minute: '2-digit' });
          const date = now.toLocaleDateString(t.locale, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
          replyAssistant(t.timeAnswer(time, date));
          return;
        }

        if (/(?:stato\s+sistema|stato\s+pc|stato\s+dispositivo|batteria|ram|état\s+pc|estado\s+pc|system\s+status|pc\s+status)/i.test(clean)) {
          await runSystemStatus();
          return;
        }

        if (/(?:pulisci\s+appunti|pulisci\s+testo|nettoie\s+presse|limpia\s+portapapeles|clean\s+clipboard|clean\s+text)/i.test(clean)) {
          const clip = (await readClipboardText()) || $('reader-textarea').value;
          if (!clip.trim()) { replyAssistant(t.clipEmpty); return; }
          const cleaned = cleanMarkdownText(clip);
          $('reader-textarea').value = cleaned;
          updateReaderStats();
          await copyText(cleaned);
          replyAssistant(t.clipCleaned);
          return;
        }

        if (/(?:leggi\s+appunti|leggi\s+testo|lire\s+presse|leer\s+portapapeles|read\s+clipboard|read\s+text)/i.test(clean)) {
          const clip = (await readClipboardText()) || $('reader-textarea').value;
          if (!clip.trim()) replyAssistant(t.clipEmpty);
          else {
            $('reader-textarea').value = clip;
            updateReaderStats();
            replyAssistant(cleanMarkdownText(clip));
          }
          return;
        }

        if (/(?:ferma\s+timer|annulla\s+timer|stop\s+timer|arrête\s+minuteur|cancel\s+timer|cancela\s+temporizador)/i.test(clean)) {
          cancelTimer(true);
          return;
        }
        if (/(?:quanto\s+manca|stato\s+timer|temps\s+restant|time\s+left)/i.test(clean)) {
          if (!state.timerEnd) replyAssistant(t.timerNone);
          else replyAssistant(t.timerRemaining(formatDuration(Math.max(0, Math.ceil((state.timerEnd - Date.now()) / 1000)))));
          return;
        }
        const TIMER_WORDS = {
          uno:1,un:1,una:1,one:1, due:2,deux:2,dos:2,two:2, tre:3,trois:3,tres:3,three:3,
          quattro:4,quatre:4,cuatro:4,four:4, cinque:5,cinq:5,cinco:5,five:5,
          sei:6,six:6,seis:6, sette:7,sept:7,siete:7,seven:7, otto:8,huit:8,ocho:8,eight:8,
          nove:9,neuf:9,nueve:9,nine:9, dieci:10,dix:10,diez:10,ten:10,
          quindici:15,quinze:15,quince:15,fifteen:15, venti:20,vingt:20,veinte:20,twenty:20,
          trenta:30,trente:30,treinta:30,thirty:30
        };
        const tMatch = clean.match(/(?:imposta\s+(?:un\s+)?|metti\s+(?:un\s+)?)?(?:timer|minuteur|temporizador)\s+(?:di\s+|de\s+|for\s+|per\s+|da\s+)?(\d+|[a-zà-ù]+)\s*(secondi|secondo|sec|s|secondes|segundos|seconds|minuti|minuto|min|m|minutes|minutos|ore|ora|h|heures|horas|hours)/i);
        if (tMatch) {
          const rawQty = tMatch[1].toLowerCase();
          const qty = /^\d+$/.test(rawQty) ? parseInt(rawQty, 10) : (TIMER_WORDS[rawQty] || 0);
          const unit = tMatch[2].toLowerCase();
          let mult = 60;
          if (/^s/.test(unit)) mult = 1;
          else if (/^(o|h)/.test(unit)) mult = 3600;
          if (qty > 0) { startTimer(qty * mult, `${qty} ${unit}`); return; }
        }

        const noteAdd = text.match(/^(?:nota|prendi\s+nota|scrivi\s+nota|aggiungi\s+nota|note|ajoute\s+note|añade\s+nota|add\s+note)\s*[:,-]?\s*(.+)$/i);
        if (noteAdd && noteAdd[1].trim()) {
          addNote(noteAdd[1].trim());
          replyAssistant(t.noteSaved(noteAdd[1].trim()));
          return;
        }
        if (/(?:leggi\s+(?:le\s+)?note|mostra\s+note|lire\s+(?:les\s+)?notes|leer\s+notas|read\s+notes)/i.test(clean)) {
          if (!state.notes.length) replyAssistant(t.notesEmpty);
          else replyAssistant(t.notesHeader(state.notes.length) + '\n' + state.notes.map((n, i) => `${i + 1}. ${n.text}`).join('\n'));
          return;
        }
        if (/(?:cancella\s+(?:le\s+)?note|efface\s+notes|borra\s+notas|clear\s+notes)/i.test(clean)) {
          state.notes = [];
          saveState();
          renderNotes();
          replyAssistant(t.notesCleared);
          return;
        }

        const ytMatch = text.match(/^(?:youtube|cerca\s+su\s+youtube|cherche\s+sur\s+youtube|busca\s+en\s+youtube|search\s+youtube)\s+(.+)$/i);
        if (ytMatch) {
          const q = ytMatch[1].trim();
          window.open('https://www.youtube.com/results?search_query=' + encodeURIComponent(q), '_blank', 'noopener');
          replyAssistant(t.searchOpened('YouTube', q));
          return;
        }
        const wikiMatch = text.match(/^(?:wikipedia|wiki)\s+(.+)$/i);
        if (wikiMatch) {
          const q = wikiMatch[1].trim();
          window.open(`https://${state.lang}.wikipedia.org/wiki/Special:Search?search=${encodeURIComponent(q)}`, '_blank', 'noopener');
          replyAssistant(t.searchOpened('Wikipedia', q));
          return;
        }
        const searchMatch = text.match(/^(?:cerca|cerca\s+su\s+google|google|cherche|busca|search)\s+(.+)$/i);
        if (searchMatch) {
          const q = searchMatch[1].trim();
          window.open('https://www.google.com/search?q=' + encodeURIComponent(q), '_blank', 'noopener');
          replyAssistant(t.searchOpened('Google', q));
          return;
        }

        const conv = tryUnitConversion(text);
        if (conv) { replyAssistant(conv); return; }

        const calc = tryMathCalculation(text);
        if (calc) { replyAssistant(calc); return; }

        if (/^(ciao|salve|buongiorno|buonasera|bonjour|salut|hola|hello|hi|hey)\b/.test(clean)) {
          replyAssistant(t.greetingReply);
          return;
        }
        if (/^(grazie|merci|gracias|thanks|thank you)\b/.test(clean)) {
          replyAssistant(t.thanksReply);
          return;
        }

        replyAssistant(t.fallbackReply(text));
      }

      // ==================== SPEECH RECOGNITION ====================
      const SpeechRec = window.SpeechRecognition || window.webkitSpeechRecognition;
      let aiRec = null;
      let ctrlRec = null;
      let noteRec = null;
      let lastCtrlTime = 0;

      function showMicAlert(targetId, htmlMsg) {
        const el = $(targetId);
        if (!el) return;
        if (!htmlMsg) { el.classList.add('hidden'); el.innerHTML = ''; return; }
        el.innerHTML = htmlMsg;
        el.classList.remove('hidden');
      }

      function handleMicError(errCode, alertId) {
        const t = I18N[state.lang];
        if (errCode === 'not-allowed' || errCode === 'service-not-allowed') showMicAlert(alertId, t.micErrNotAllowed);
        else if (errCode === 'audio-capture') showMicAlert(alertId, t.micErrNoDevice);
        else if (errCode === 'no-speech') showToast(t.micErrNoSpeech);
        else if (errCode === 'network') showToast(t.micErrNetwork);
      }

      function stopListeningAI() {
        if (aiRec && state.isListeningAI) {
          try { aiRec.onend = null; aiRec.stop(); } catch (e) {}
        }
        state.isListeningAI = false;
        if (state.orbState === 'listening') setOrbState('idle');
      }

      function stopListeningCtrl() {
        state.isListeningCtrl = false;
        if (ctrlRec) {
          try { ctrlRec.onend = null; ctrlRec.stop(); } catch (e) {}
        }
        $('ctrlMicBtn').classList.remove('active');
        $('ctrlMicLabel').textContent = I18N[state.lang].ctrlMicStart;
      }

      function stopDictatingNote() {
        state.isDictatingNote = false;
        if (noteRec) {
          try { noteRec.onend = null; noteRec.stop(); } catch (e) {}
        }
        $('btn-dictate-note').textContent = I18N[state.lang].btnDictateNote;
        $('btn-dictate-note').classList.remove('active-rec');
      }

      function stopAllMics() {
        stopListeningAI();
        stopListeningCtrl();
        stopDictatingNote();
      }

      function startListeningAI(silent = false) {
        unlockAudio();
        stopListeningCtrl();
        stopDictatingNote();
        stopSpeaking();
        showMicAlert('mic-alert', '');

        if (!SpeechRec) {
          if (!silent) showMicAlert('mic-alert', I18N[state.lang].micErrUnsupported);
          return;
        }

        try { if (aiRec) { aiRec.onend = null; aiRec.abort(); } } catch (e) {}
        aiRec = new SpeechRec();
        aiRec.lang = I18N[state.lang].locale;
        aiRec.interimResults = true;
        aiRec.continuous = false;
        aiRec.maxAlternatives = 1;

        let finalTxt = '';
        let interimTxt = '';

        aiRec.onstart = () => {
          state.isListeningAI = true;
          $('interim-text').textContent = '';
          setOrbState('listening');
        };

        aiRec.onresult = (ev) => {
          interimTxt = '';
          for (let i = ev.resultIndex; i < ev.results.length; i++) {
            const p = ev.results[i][0].transcript;
            if (ev.results[i].isFinal) finalTxt += p + ' ';
            else interimTxt += p;
          }
          $('interim-text').textContent = (finalTxt + interimTxt).trim();
        };

        aiRec.onerror = (ev) => {
          state.isListeningAI = false;
          setOrbState('idle');
          if (!silent && ev.error !== 'aborted') handleMicError(ev.error, 'mic-alert');
        };

        aiRec.onend = () => {
          state.isListeningAI = false;
          const spoken = (finalTxt || interimTxt).trim();
          $('interim-text').textContent = '';
          if (spoken) processAssistantInput(spoken);
          else setOrbState('idle');
        };

        try { aiRec.start(); } catch (e) { state.isListeningAI = false; setOrbState('idle'); }
      }

      function toggleMicAI() {
        if (state.isListeningAI) stopListeningAI();
        else startListeningAI(false);
      }

      function parseDirectControl(text) {
        const clean = text.toLowerCase().replace(/[.,!?;:]/g, '').trim();
        if (!clean) return null;
        const lang = detectLangSwitch(clean);
        if (lang) return { type: 'lang', val: lang };
        if (/^(assistente|ghost|ghost à votre service|ghost a votre service|assistant|asistente)$/.test(clean)) return { type: 'tab', val: 'assistant' };
        if (/^(note|notes|notas)$/.test(clean)) return { type: 'tab', val: 'notes' };
        if (/^(windows)$/.test(clean)) return { type: 'platform', val: 'windows' };
        if (/^(ios|iphone|ipad)$/.test(clean)) return { type: 'platform', val: 'ios' };
        if (/^(copia|copier|copiar|copy)$/.test(clean)) return { type: 'action', val: 'copy' };
        const act = detectWindowsAction(clean);
        if (act) return { type: 'action', val: act };
        for (const tok of clean.split(/\s+/)) {
          if (Object.prototype.hasOwnProperty.call(SLOT_MAP, tok)) return { type: 'slot', val: SLOT_MAP[tok] };
        }
        return null;
      }

      function startListeningCtrl() {
        unlockAudio();
        stopListeningAI();
        stopDictatingNote();
        stopSpeaking();
        showMicAlert('ctrl-mic-alert', '');

        if (!SpeechRec) {
          showMicAlert('ctrl-mic-alert', I18N[state.lang].micErrUnsupported);
          return;
        }

        try { if (ctrlRec) { ctrlRec.onend = null; ctrlRec.abort(); } } catch (e) {}
        ctrlRec = new SpeechRec();
        ctrlRec.continuous = !isIOS;
        ctrlRec.interimResults = true;
        ctrlRec.lang = I18N[state.lang].locale;
        state.isListeningCtrl = true;

        ctrlRec.onstart = () => {
          $('ctrlMicBtn').classList.add('active');
          $('ctrlMicLabel').textContent = I18N[state.lang].ctrlMicStop;
          setCtrlStatus(I18N[state.lang].ctrlListening(I18N[state.lang].locale));
        };

        ctrlRec.onresult = (ev) => {
          let latest = '';
          for (let i = ev.resultIndex; i < ev.results.length; i++) latest += ev.results[i][0].transcript + ' ';
          latest = latest.trim();
          if (!latest) return;
          setCtrlStatus(I18N[state.lang].ctrlHeard(latest));
          const cmd = parseDirectControl(latest);
          if (cmd) {
            const now = Date.now();
            if (now - lastCtrlTime > 1100) {
              lastCtrlTime = now;
              if (cmd.type === 'slot') triggerSlot(cmd.val);
              else if (cmd.type === 'action') triggerAction(cmd.val);
              else if (cmd.type === 'lang') switchLanguage(cmd.val, false);
              else if (cmd.type === 'platform') { state.platformMode = cmd.val; saveState(); updateControlChrome(); }
              else if (cmd.type === 'tab') { setTab(cmd.val); return; }
              try { ctrlRec.stop(); } catch (e) {}
            }
          }
        };

        ctrlRec.onerror = (ev) => {
          if (ev.error === 'not-allowed' || ev.error === 'service-not-allowed' || ev.error === 'audio-capture') {
            stopListeningCtrl();
            handleMicError(ev.error, 'ctrl-mic-alert');
          }
        };

        ctrlRec.onend = () => {
          if (state.isListeningCtrl && state.activeTab === 'control' && (!isIOS || document.visibilityState === 'visible')) {
            setTimeout(() => {
              if (state.isListeningCtrl && state.activeTab === 'control') {
                try { ctrlRec.lang = I18N[state.lang].locale; ctrlRec.start(); } catch (e) {}
              }
            }, isIOS ? 380 : 280);
          } else {
            stopListeningCtrl();
            setCtrlStatus(I18N[state.lang].ctrlMicOff);
          }
        };

        try { ctrlRec.start(); } catch (e) { stopListeningCtrl(); }
      }

      function toggleDictateNote() {
        unlockAudio();
        if (state.isDictatingNote) { stopDictatingNote(); return; }
        stopListeningAI();
        stopListeningCtrl();
        stopSpeaking();

        if (!SpeechRec) { showToast(I18N[state.lang].micErrUnsupported.replace(/<[^>]+>/g, '')); return; }

        try { if (noteRec) { noteRec.onend = null; noteRec.abort(); } } catch (e) {}
        noteRec = new SpeechRec();
        noteRec.lang = I18N[state.lang].locale;
        noteRec.interimResults = true;
        noteRec.continuous = false;

        let finalTxt = '';
        let interimTxt = '';

        noteRec.onstart = () => {
          state.isDictatingNote = true;
          $('btn-dictate-note').textContent = I18N[state.lang].btnDictateStop;
          $('btn-dictate-note').classList.add('active-rec');
          showToast(I18N[state.lang].statusDictating);
        };

        noteRec.onresult = (ev) => {
          interimTxt = '';
          for (let i = ev.resultIndex; i < ev.results.length; i++) {
            const p = ev.results[i][0].transcript;
            if (ev.results[i].isFinal) finalTxt += p + ' ';
            else interimTxt += p;
          }
          $('note-input').value = (finalTxt + interimTxt).trim();
        };

        noteRec.onerror = () => stopDictatingNote();

        noteRec.onend = () => {
          const spoken = (finalTxt || interimTxt).trim();
          stopDictatingNote();
          if (spoken) {
            addNote(spoken);
            $('note-input').value = '';
            showToast(I18N[state.lang].noteSaved(spoken));
          }
        };

        try { noteRec.start(); } catch (e) { stopDictatingNote(); }
      }

      function setTab(tab) {
        stopAllMics();
        state.activeTab = tab;
        saveState();
        updateTabs();
      }

      function switchLanguage(lang, announce = false) {
        if (!I18N[lang]) return;
        state.lang = lang;
        saveState();
        applyLanguage();
        showToast(I18N[lang].langChanged);
        if (state.isListeningCtrl && ctrlRec) { try { ctrlRec.stop(); } catch (e) {} }
        if (announce && state.autoSpeak) speak(I18N[lang].langChanged, false);
      }

      // ==================== EVENTS ====================
      $('tab-assistant').onclick = () => setTab('assistant');
      $('tab-control').onclick = () => setTab('control');
      $('tab-notes').onclick = () => setTab('notes');

      $('btn-mic-orb').onclick = toggleMicAI;
      $('btn-mic-toggle').onclick = toggleMicAI;
      $('btn-stop-audio').onclick = () => { unlockAudio(); stopSpeaking(); };
      $('btn-cancel-timer').onclick = () => cancelTimer(true);

      $('toggle-handsfree').onclick = () => {
        unlockAudio();
        state.handsFree = !state.handsFree;
        saveState();
        $('toggle-handsfree').classList.toggle('on', state.handsFree);
        $('toggle-handsfree').setAttribute('aria-checked', String(state.handsFree));
      };

      $('chat-form').onsubmit = (e) => {
        e.preventDefault();
        unlockAudio();
        const v = $('chat-input').value.trim();
        if (!v) return;
        $('chat-input').value = '';
        processAssistantInput(v);
      };

      document.querySelectorAll('.lang-btn').forEach(b => {
        b.onclick = () => { unlockAudio(); switchLanguage(b.dataset.lang, false); };
      });

      $('modeWinBtn').onclick = () => { state.platformMode = 'windows'; saveState(); updateControlChrome(); };
      $('modeIosBtn').onclick = () => { state.platformMode = 'ios'; saveState(); updateControlChrome(); };
      $('ctrlMicBtn').onclick = () => state.isListeningCtrl ? stopListeningCtrl() : startListeningCtrl();
      $('resetIosBtn').onclick = () => {
        state.iosSlots = JSON.parse(JSON.stringify(DEFAULT_IOS_SLOTS));
        state.iosActions = Object.assign({}, DEFAULT_IOS_ACTIONS);
        saveState();
        updateControlChrome();
        showToast(I18N[state.lang].iosResetDone);
      };

      $('btn-dictate-note').onclick = toggleDictateNote;
      $('btn-add-note').onclick = () => {
        const v = $('note-input').value.trim();
        if (!v) return;
        addNote(v);
        $('note-input').value = '';
        showToast(I18N[state.lang].noteSaved(v));
      };
      $('note-input').onkeydown = (e) => { if (e.key === 'Enter') $('btn-add-note').click(); };
      $('btn-read-notes').onclick = () => {
        unlockAudio();
        if (!state.notes.length) { showToast(I18N[state.lang].notesEmpty); return; }
        speak(state.notes.map((n, i) => `${i + 1}. ${n.text}`).join('. '), false);
      };
      $('btn-export-notes').onclick = () => {
        if (!state.notes.length) { showToast(I18N[state.lang].notesEmpty); return; }
        exportTextFile(`Ghost_Note_${new Date().toISOString().slice(0, 10)}.txt`,
          state.notes.map((n, i) => `${i + 1}. [${n.time}] ${n.text}`).join('\n'));
      };
      $('btn-clear-notes').onclick = () => {
        state.notes = [];
        saveState();
        renderNotes();
        showToast(I18N[state.lang].notesCleared);
      };

      $('reader-textarea').oninput = updateReaderStats;
      $('btn-load-clip').onclick = async () => {
        const c = await readClipboardText();
        if (!c.trim()) { showToast(I18N[state.lang].clipEmpty); return; }
        $('reader-textarea').value = c;
        updateReaderStats();
      };
      $('btn-read-box').onclick = () => { unlockAudio(); const v = $('reader-textarea').value.trim(); if (v) speak(v, false); };
      $('btn-stop-box').onclick = stopSpeaking;
      $('btn-clean-box').onclick = async () => {
        const v = $('reader-textarea').value;
        if (!v.trim()) return;
        const cleaned = cleanMarkdownText(v);
        $('reader-textarea').value = cleaned;
        updateReaderStats();
        await copyText(cleaned);
        showToast(I18N[state.lang].clipCleaned);
      };
      $('btn-copy-box').onclick = () => { const v = $('reader-textarea').value; if (v.trim()) copyText(v); };
      $('btn-clear-box').onclick = () => { $('reader-textarea').value = ''; updateReaderStats(); };

      $('btn-settings').onclick = () => { unlockAudio(); populateVoices(); $('settings-modal').classList.remove('hidden'); };
      $('btn-close-settings').onclick = () => $('settings-modal').classList.add('hidden');
      $('settings-modal').onclick = (e) => { if (e.target === $('settings-modal')) $('settings-modal').classList.add('hidden'); };
      $('toggle-autospeak').onclick = () => {
        state.autoSpeak = !state.autoSpeak;
        saveState();
        $('toggle-autospeak').classList.toggle('on', state.autoSpeak);
        $('toggle-autospeak').setAttribute('aria-checked', String(state.autoSpeak));
      };
      $('toggle-ctrlspeak').onclick = () => {
        state.ctrlSpeak = !state.ctrlSpeak;
        saveState();
        $('toggle-ctrlspeak').classList.toggle('on', state.ctrlSpeak);
        $('toggle-ctrlspeak').setAttribute('aria-checked', String(state.ctrlSpeak));
      };
      $('select-voice').onchange = (e) => { state.voiceURI = e.target.value; saveState(); };
      document.querySelectorAll('.pace-btn').forEach(b => {
        b.onclick = () => { state.pace = parseFloat(b.dataset.pace); saveState(); applyLanguage(); };
      });
      $('range-pitch').oninput = (e) => {
        state.pitch = parseFloat(e.target.value);
        $('pitch-badge').textContent = state.pitch.toFixed(2);
        saveState();
      };
      $('btn-test-voice').onclick = () => { unlockAudio(); speak(I18N[state.lang].testVoicePhrase, false); };
      $('btn-export-json').onclick = () => {
        exportTextFile(
          `ghost_data_${new Date().toISOString().slice(0, 10)}.json`,
          JSON.stringify(serializeState(), null, 2),
          'application/json;charset=utf-8'
        );
      };
      $('btn-import-json').onclick = () => { $('input-import-json').click(); };
      $('input-import-json').onchange = (e) => {
        const file = e.target.files && e.target.files[0];
        e.target.value = '';
        if (!file) return;
        const reader = new FileReader();
        reader.onload = () => {
          try {
            const parsed = JSON.parse(String(reader.result || ''));
            if (!applyStateObject(parsed)) throw new Error('invalid');
            saveState(true);
            updateTabs();
            applyLanguage();
            renderChatHistory();
            showToast(I18N[state.lang].jsonImported);
          } catch (err) {
            showToast(I18N[state.lang].jsonImportErr);
          }
        };
        reader.readAsText(file, 'UTF-8');
      };
      $('btn-export-ios').onclick = exportIosHtml;
      $('btn-export-android').onclick = async () => {
        if (!state.winBackend) return;
        try {
          const res = await apiFetch('/export-android');
          if (res.ok) {
            const androidHtml = await res.text();
            exportTextFile('Ghost_Android.html', androidHtml, 'text/html;charset=utf-8');
          }
        } catch (e) {}
      };
      $('btn-create-shortcut').onclick = async () => {
        if (!state.winBackend) return;
        try {
          const res = await apiFetch('/create-shortcut', { method: 'POST' });
          const d = await res.json();
          if (res.ok && d && d.ok) {
            showToast(I18N[state.lang].shortcutOk);
            if (state.autoSpeak) speak(I18N[state.lang].shortcutOk, false);
          } else {
            showToast(I18N[state.lang].shortcutErr);
          }
        } catch (e) {
          showToast(I18N[state.lang].shortcutErr);
        }
      };
      $('btn-export-github').onclick = async () => {
        if (!state.winBackend) return;
        try {
          const res = await apiFetch('/export-github', { method: 'POST' });
          const d = await res.json();
          if (res.ok && d && d.ok) {
            const msg = I18N[state.lang].githubOk(d.path || 'Ghost_GitHub_v1.1');
            showToast(msg);
            if (state.autoSpeak) speak(msg, false);
          } else {
            showToast(I18N[state.lang].githubErr);
          }
        } catch (e) {
          showToast(I18N[state.lang].githubErr);
        }
      };
      $('btn-clear-chat').onclick = () => executeQuickCommand(4);

      $('btn-quit').onclick = async () => {
        stopAllMics();
        stopSpeaking();
        try { await flushStateToDisk(false); } catch (e) {}
        try { await apiFetch('/shutdown', { method: 'POST' }); } catch (e) {}
        window.close();
      };

      const handlePageExit = () => {
        if (state.winBackend && state.backendStateLoaded && hasPendingDiskSave) {
          flushStateToDisk(true);
        }
      };
      window.addEventListener('beforeunload', handlePageExit);
      window.addEventListener('pagehide', handlePageExit);

      window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !$('settings-modal').classList.contains('hidden')) {
          $('settings-modal').classList.add('hidden');
          return;
        }
        const tag = document.activeElement?.tagName;
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
        if (e.code === 'Space' && state.activeTab === 'assistant') {
          e.preventDefault();
          toggleMicAI();
          return;
        }
        if (e.altKey && e.key === '1') { e.preventDefault(); setTab('assistant'); return; }
        if (e.altKey && e.key === '2') { e.preventDefault(); setTab('control'); return; }
        if (e.altKey && e.key === '3') { e.preventDefault(); setTab('notes'); return; }
        if (state.activeTab === 'assistant') {
          const map = { '1':1,'2':2,'3':3,'4':4,'5':5,'6':6,'7':7,'8':8,'9':9,'0':10,'-':11,'=':12 };
          if (map[e.key]) { e.preventDefault(); unlockAudio(); executeQuickCommand(map[e.key]); }
        } else if (state.activeTab === 'control' && /^[0-9]$/.test(e.key)) {
          e.preventDefault();
          unlockAudio();
          triggerSlot(parseInt(e.key, 10));
        }
      });

      if ('speechSynthesis' in window) window.speechSynthesis.onvoiceschanged = populateVoices;

      function updateTargetBadge(winTitle) {
        state.targetWindow = (winTitle || '').trim();
        const badge = $('targetWinBadge');
        if (!badge) return;
        if (state.winBackend && state.platformMode === 'windows' && state.targetWindow) {
          const prefix = { it: 'Target: ', fr: 'Cible : ', es: 'Destino: ', en: 'Target: ' }[state.lang] || 'Target: ';
          badge.textContent = prefix + state.targetWindow;
          badge.title = state.targetWindow;
          badge.classList.remove('hidden');
        } else {
          badge.classList.add('hidden');
        }
      }

      async function refreshTargetWindow() {
        if (!state.winBackend) return;
        try {
          const res = await apiFetch('/target');
          if (res.ok) {
            const d = await res.json();
            if (d && typeof d.targetWindow === 'string') updateTargetBadge(d.targetWindow);
          }
        } catch (e) {}
      }

      function renderChatHistory() {
        $('chat-feed').innerHTML = '';
        state.lastReply = '';
        if (state.messages.length) {
          state.messages.forEach(m => renderMsg(m.role, m.text, m.time));
          const last = [...state.messages].reverse().find(m => m.role === 'assistant');
          if (last) state.lastReply = last.text;
        } else {
          const time = formatTime();
          const msg = I18N[state.lang].welcomeMsg;
          renderMsg('assistant', msg, time);
          state.messages = [{ role: 'assistant', text: msg, time }];
        }
      }

      async function loadBackendState() {
        try {
          const res = await apiFetch('/state');
          if (res.ok) {
            const source = res.headers.get('X-Ghost-State-Source');
            const data = await res.json();
            if (source === 'file' && data && !data._empty) {
              applyStateObject(data);
              try { localStorage.setItem(STORAGE_KEY, JSON.stringify(serializeState())); } catch (e) {}
              state.backendStateLoaded = true;
              updateTabs();
              applyLanguage();
              renderChatHistory();
              return;
            }
          }
        } catch (e) {}
        state.backendStateLoaded = true;
        await flushStateToDisk(false);
      }

      async function detectBackend() {
        if (HAS_API_TOKEN && (location.hostname === 'localhost' || location.hostname === '127.0.0.1')) {
          try {
            const res = await apiFetch('/ping');
            if (res.ok) {
              const d = await res.json();
              if (d && d.ok && d.platform === 'windows') {
                state.winBackend = true;
                state.platformMode = 'windows';
                $('btn-quit').classList.remove('hidden');
                $('turnkey-win-box').classList.remove('hidden');
                $('btn-export-android').classList.remove('hidden');
                await loadBackendState();
                applyLanguage();
                updateTargetBadge(d.targetWindow || '');
                setInterval(() => {
                  if (state.winBackend && state.activeTab === 'control' && state.platformMode === 'windows' && document.visibilityState === 'visible') {
                    refreshTargetWindow();
                  }
                }, 2500);
              }
            }
          } catch (e) {}
        }
      }

      loadState();
      updateTabs();
      applyLanguage();
      renderChatHistory();
      detectBackend();
    })();
  </script>
</body>
</html>
'@

# Genera token crittografico di sessione per proteggere localhost
$sessionToken = ""
try {
    $rng = New-Object System.Security.Cryptography.RNGCryptoServiceProvider
    $tokenBytes = New-Object byte[] 16
    $rng.GetBytes($tokenBytes)
    $sessionToken = ([System.BitConverter]::ToString($tokenBytes)).Replace("-", "").ToLowerInvariant()
    $rng.Dispose()
} catch {
    $sessionToken = ([System.Guid]::NewGuid().ToString("N"))
}

$listener = $null
$url = ""
$selectedPort = 0
for ($port = 8765; $port -le 8780; $port++) {
    $tryUrl = "http://localhost:$port/"
    $tryListener = New-Object System.Net.HttpListener
    $tryListener.Prefixes.Add($tryUrl)
    try {
        $tryListener.Start()
        $listener = $tryListener
        $url = $tryUrl
        $selectedPort = $port
        break
    } catch {
        try { $tryListener.Close() } catch {}
    }
}

if (-not $listener) {
    Write-Host "Impossibile avviare il server locale di Ghost (porte 8765-8780 occupate)." -ForegroundColor Red
    exit 1
}

$allowedOrigins = @(
    "http://localhost:$selectedPort",
    "http://127.0.0.1:$selectedPort"
)
$scriptDir = Split-Path -Parent $env:SELF
if ([string]::IsNullOrWhiteSpace($scriptDir)) { $scriptDir = (Get-Location).Path }
$dataFilePath = Join-Path $scriptDir "ghost_data.json"

$servedHtml = $html.Replace('__GHOST_TOKEN__', $sessionToken)
$cleanIosHtml = $html.Replace('__GHOST_TOKEN__', '')

# Risorse integrate in chiaro (100% Open Source MIT · Zero Base64)
$embeddedAndroidHtml = @'
<!DOCTYPE html>
<html lang="it">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, maximum-scale=1.0, user-scalable=no, viewport-fit=cover" />
  <meta name="mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-capable" content="yes" />
  <meta name="apple-mobile-web-app-status-bar-style" content="black-translucent" />
  <meta name="application-name" content="Ghost" />
  <meta name="theme-color" content="#09090B" />
  <meta name="description" content="Ghost Android v1.1 — Un regalo da Emanuele Zavagnin (MIT · Zero API)" />
  <link rel="manifest" href="manifest.json" />
  <link rel="icon" type="image/svg+xml" href="data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 64 64'%3E%3Crect width='64' height='64' rx='14' fill='%2309090B'/%3E%3Ctext x='32' y='44' text-anchor='middle' fill='%23FFFFFF' font-family='Arial' font-weight='900' font-size='36'%3EG%3C/text%3E%3Ccircle cx='50' cy='50' r='6' fill='%23E1252C'/%3E%3C/svg%3E" />
  <title>Ghost Android — Un regalo da Emanuele Zavagnin</title>
  <style>
    :root {
      --white: #FFFFFF;
      --surface: #FAFAFB;
      --panel: #F3F3F5;
      --panel-hover: #EAEAEF;
      --black: #09090B;
      --obsidian: #141418;
      --charcoal: #222228;
      --muted: #52525B;
      --muted-light: #71717A;
      --border: #E4E4E9;
      --border-dark: #18181D;
      --red: #CC1D24;
      --red-bright: #E1252C;
      --red-dark: #9E141A;
      --red-soft: #FDF2F2;
      --red-border: #F8C9CB;
      --shadow-sm: 0 2px 8px rgba(9, 9, 11, 0.05);
      --shadow-md: 0 10px 28px rgba(9, 9, 11, 0.12);
      --shadow-red: 0 8px 24px rgba(204, 29, 36, 0.28);
      --sat: env(safe-area-inset-top, 0px);
      --sab: env(safe-area-inset-bottom, 0px);
    }

    * { box-sizing: border-box; margin: 0; padding: 0; }

    html, body {
      height: 100%;
      background: var(--panel);
      color: var(--black);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", "SF Pro Display", Roboto, Helvetica, Arial, sans-serif;
      -webkit-font-smoothing: antialiased;
      -webkit-tap-highlight-color: transparent;
      overscroll-behavior-y: none;
    }

    body {
      height: 100dvh;
      display: flex;
      flex-direction: column;
      overflow: hidden;
    }

    button, input, select, textarea { font-family: inherit; color: inherit; }
    button { cursor: pointer; }
    .hidden { display: none !important; }
    .mono { font-family: ui-monospace, SFMono-Regular, Menlo, Monaco, Consolas, monospace; }

    .scroll::-webkit-scrollbar { width: 6px; height: 6px; }
    .scroll::-webkit-scrollbar-track { background: transparent; }
    .scroll::-webkit-scrollbar-thumb { background: #CFCFD6; border-radius: 999px; }
    .scroll::-webkit-scrollbar-thumb:hover { background: var(--black); }

    /* ==================== TOP ACCENT & HEADER ==================== */
    .top-stripe {
      height: 3px;
      width: 100%;
      background: linear-gradient(90deg, var(--black) 0%, var(--red) 45%, var(--red-bright) 60%, var(--black) 100%);
      flex-shrink: 0;
    }

    header {
      flex-shrink: 0;
      background: var(--white);
      border-bottom: 1.5px solid var(--border);
      padding: max(10px, var(--sat)) 20px 10px 20px;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
      z-index: 20;
      box-shadow: 0 1px 4px rgba(9, 9, 11, 0.04);
    }

    .brand {
      display: flex;
      align-items: center;
      gap: 11px;
      min-width: 0;
    }

    .logo {
      width: 40px;
      height: 40px;
      border-radius: 11px;
      background: linear-gradient(145deg, var(--charcoal) 0%, var(--black) 100%);
      color: var(--white);
      display: flex;
      align-items: center;
      justify-content: center;
      font-weight: 900;
      font-size: 18px;
      letter-spacing: -0.05em;
      position: relative;
      flex-shrink: 0;
      border: 1.5px solid var(--black);
      box-shadow: 0 4px 12px rgba(9, 9, 11, 0.22);
    }

    .logo::after {
      content: "";
      position: absolute;
      bottom: 4px;
      right: 4px;
      width: 7px;
      height: 7px;
      border-radius: 50%;
      background: var(--red-bright);
      box-shadow: 0 0 8px rgba(225, 37, 44, 0.8);
    }

    .brand-row {
      display: flex;
      align-items: center;
      gap: 7px;
      flex-wrap: wrap;
    }

    .brand h1 {
      font-size: 17px;
      font-weight: 900;
      letter-spacing: -0.03em;
      color: var(--black);
    }

    .brand-sub {
      font-size: 11px;
      color: var(--muted);
      font-weight: 500;
      margin-top: 1px;
    }

    .host-badge {
      display: inline-flex;
      align-items: center;
      gap: 5px;
      padding: 2px 9px;
      border-radius: 999px;
      font-size: 10.5px;
      font-weight: 700;
      background: var(--red-soft);
      color: var(--red-dark);
      border: 1px solid var(--red-border);
    }

    .host-dot {
      width: 6px;
      height: 6px;
      border-radius: 50%;
      background: var(--red);
    }
    .host-badge.connected {
      background: var(--black);
      color: var(--white);
      border-color: var(--black);
    }
    .host-badge.connected .host-dot {
      background: var(--red-bright);
      box-shadow: 0 0 6px var(--red-bright);
    }

    .timer-pill {
      display: inline-flex;
      align-items: center;
      gap: 6px;
      padding: 3px 10px;
      border-radius: 999px;
      background: var(--red);
      color: var(--white);
      font-size: 11.5px;
      font-weight: 800;
      box-shadow: 0 3px 10px rgba(204, 29, 36, 0.32);
    }

    .timer-pill button {
      background: rgba(9, 9, 11, 0.28);
      border: none;
      color: var(--white);
      width: 18px;
      height: 18px;
      border-radius: 50%;
      font-size: 12px;
      line-height: 1;
      display: inline-flex;
      align-items: center;
      justify-content: center;
    }
    .timer-pill button:hover { background: var(--black); }

    .tabs {
      display: inline-flex;
      background: var(--panel);
      padding: 4px;
      border-radius: 12px;
      border: 1px solid var(--border);
      gap: 4px;
    }

    .tab-btn {
      border: none;
      background: transparent;
      color: var(--muted);
      padding: 7px 14px;
      border-radius: 9px;
      font-size: 12px;
      font-weight: 700;
      letter-spacing: -0.01em;
      transition: all 0.16s ease;
    }
    .tab-btn:hover { color: var(--black); }
    .tab-btn.active {
      background: var(--black);
      color: var(--white);
      box-shadow: 0 3px 8px rgba(9, 9, 11, 0.2);
    }

    .header-right {
      display: flex;
      align-items: center;
      gap: 8px;
    }

    .lang-group {
      display: inline-flex;
      background: var(--panel);
      padding: 3px;
      border-radius: 10px;
      border: 1px solid var(--border);
      gap: 2px;
    }

    .lang-btn {
      border: none;
      background: transparent;
      color: var(--muted);
      padding: 5px 8px;
      border-radius: 7px;
      font-size: 11px;
      font-weight: 800;
      min-width: 30px;
      transition: all 0.15s ease;
    }
    .lang-btn:hover { color: var(--black); }
    .lang-btn.active {
      background: var(--red);
      color: var(--white);
    }

    .icon-btn {
      width: 36px;
      height: 36px;
      border-radius: 10px;
      border: 1.5px solid var(--border);
      background: var(--white);
      color: var(--black);
      display: inline-flex;
      align-items: center;
      justify-content: center;
      transition: all 0.15s ease;
    }
    .icon-btn:hover { border-color: var(--black); background: var(--black); color: var(--white); }

    .quit-btn {
      height: 36px;
      padding: 0 13px;
      border-radius: 10px;
      border: 1.5px solid var(--red);
      background: var(--red-soft);
      color: var(--red-dark);
      font-size: 12px;
      font-weight: 800;
      transition: all 0.15s ease;
    }
    .quit-btn:hover { background: var(--red); color: var(--white); }

    /* ==================== MAIN WORKSPACE ==================== */
    main {
      flex: 1;
      min-height: 0;
      overflow: hidden;
    }

    #view-assistant {
      display: flex;
      height: 100%;
    }

    .studio-col {
      width: 424px;
      flex-shrink: 0;
      background: var(--white);
      border-right: 1.5px solid var(--border);
      display: flex;
      flex-direction: column;
      overflow-y: auto;
    }

    .orb-panel {
      padding: 18px 18px 16px;
      border-bottom: 1px solid var(--border);
      display: flex;
      flex-direction: column;
      align-items: center;
      text-align: center;
      background: linear-gradient(180deg, var(--white) 0%, var(--surface) 100%);
    }

    .voice-hud {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      padding: 7px 11px;
      border-radius: 10px;
      background: var(--white);
      border: 1.5px solid var(--border);
      margin-bottom: 16px;
      font-size: 11.5px;
      font-weight: 700;
      box-shadow: var(--shadow-sm);
    }

    .hud-left {
      display: flex;
      align-items: center;
      gap: 8px;
      min-width: 0;
    }

    .hud-dot {
      width: 8px;
      height: 8px;
      border-radius: 50%;
      background: var(--black);
      flex-shrink: 0;
    }
    .hud-dot.listening {
      background: var(--red-bright);
      animation: dot-pulse 1s infinite;
    }
    .hud-dot.speaking {
      background: var(--red);
    }

    .hud-locale {
      padding: 2px 7px;
      border-radius: 6px;
      background: var(--black);
      color: var(--white);
      font-size: 10px;
      font-weight: 700;
      flex-shrink: 0;
    }

    @keyframes dot-pulse {
      0%, 100% { opacity: 1; transform: scale(1); }
      50% { opacity: 0.35; transform: scale(1.35); }
    }

    @keyframes orb-breathe {
      0%, 100% { transform: scale(1); box-shadow: 0 0 0 3px rgba(204, 29, 36, 0.24), 0 12px 30px rgba(9, 9, 11, 0.24); }
      50% { transform: scale(1.03); box-shadow: 0 0 0 7px rgba(204, 29, 36, 0.12), 0 16px 38px rgba(9, 9, 11, 0.32); }
    }

    @keyframes orb-listen {
      0%, 100% { transform: scale(1); box-shadow: 0 0 0 0 rgba(225, 37, 44, 0.6), 0 0 38px rgba(225, 37, 44, 0.45); }
      50% { transform: scale(1.06); box-shadow: 0 0 0 20px rgba(225, 37, 44, 0), 0 0 54px rgba(225, 37, 44, 0.65); }
    }

    @keyframes eq-bar {
      0%, 100% { height: 7px; opacity: 0.55; }
      50% { height: 34px; opacity: 1; }
    }

    .orb-btn {
      width: 108px;
      height: 108px;
      border-radius: 50%;
      border: 2.5px solid var(--red);
      display: flex;
      align-items: center;
      justify-content: center;
      color: var(--white);
      position: relative;
      transition: transform 0.15s ease, background 0.2s ease;
    }
    .orb-btn:active { transform: scale(0.95); }

    .orb-idle {
      background: radial-gradient(circle at 30% 26%, #2C2C34 0%, var(--obsidian) 60%, var(--black) 100%);
      animation: orb-breathe 3.8s ease-in-out infinite;
    }

    .orb-listening {
      background: radial-gradient(circle at 30% 26%, #F24047 0%, var(--red) 62%, var(--red-dark) 100%);
      border-color: var(--white);
      animation: orb-listen 1.25s ease-in-out infinite;
    }

    .orb-speaking {
      background: radial-gradient(circle at 30% 26%, #26262E 0%, var(--black) 82%);
      border-color: var(--red-bright);
      box-shadow: 0 0 0 5px rgba(204, 29, 36, 0.22), 0 0 38px rgba(204, 29, 36, 0.36);
    }

    .eq-wave {
      display: flex;
      align-items: center;
      justify-content: center;
      gap: 4px;
      height: 38px;
    }

    .eq-wave span {
      width: 3.5px;
      height: 8px;
      border-radius: 999px;
      background: var(--red-bright);
      animation: eq-bar 0.72s ease-in-out infinite;
    }
    .orb-listening .eq-wave span { background: var(--white); }
    .eq-wave span:nth-child(2) { animation-delay: 0.10s; }
    .eq-wave span:nth-child(3) { animation-delay: 0.20s; }
    .eq-wave span:nth-child(4) { animation-delay: 0.14s; }
    .eq-wave span:nth-child(5) { animation-delay: 0.06s; }
    .eq-wave span:nth-child(6) { animation-delay: 0.18s; }

    .interim-box {
      width: 100%;
      min-height: 22px;
      margin-top: 11px;
      padding: 2px 8px;
      font-size: 12px;
      font-weight: 700;
      color: var(--red-dark);
      overflow: hidden;
      text-overflow: ellipsis;
      white-space: nowrap;
    }

    .mic-alert {
      width: 100%;
      margin-top: 8px;
      padding: 9px 11px;
      border-radius: 10px;
      background: var(--red-soft);
      border: 1.5px solid var(--red);
      color: var(--black);
      font-size: 11.5px;
      line-height: 1.45;
      text-align: left;
    }

    .orb-actions {
      width: 100%;
      display: flex;
      gap: 8px;
      margin-top: 10px;
    }

    .btn-red {
      flex: 1;
      min-height: 44px;
      padding: 8px 14px;
      border-radius: 11px;
      border: 1.5px solid var(--red);
      background: linear-gradient(180deg, var(--red-bright) 0%, var(--red) 100%);
      color: var(--white);
      font-size: 13px;
      font-weight: 800;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 7px;
      box-shadow: 0 4px 12px rgba(204, 29, 36, 0.22);
      transition: all 0.15s ease;
    }
    .btn-red:hover { background: var(--red-dark); border-color: var(--red-dark); }
    .btn-red.active-rec {
      background: var(--black);
      border-color: var(--red);
      box-shadow: 0 0 0 3px rgba(204, 29, 36, 0.3);
    }

    .btn-black {
      min-height: 44px;
      padding: 8px 14px;
      border-radius: 11px;
      border: 1.5px solid var(--black);
      background: var(--black);
      color: var(--white);
      font-size: 13px;
      font-weight: 700;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 6px;
      transition: all 0.15s ease;
    }
    .btn-black:hover { background: var(--charcoal); }

    .btn-outline {
      min-height: 44px;
      padding: 8px 14px;
      border-radius: 11px;
      border: 1.5px solid var(--black);
      background: var(--white);
      color: var(--black);
      font-size: 13px;
      font-weight: 700;
      display: inline-flex;
      align-items: center;
      justify-content: center;
      gap: 6px;
      transition: all 0.15s ease;
    }
    .btn-outline:hover { background: var(--black); color: var(--white); }

    .toggle-row {
      width: 100%;
      margin-top: 11px;
      padding: 9px 12px;
      border-radius: 11px;
      background: var(--white);
      border: 1px solid var(--border);
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      text-align: left;
    }

    .toggle-label { font-size: 12px; font-weight: 700; color: var(--black); }
    .toggle-sub { font-size: 11px; color: var(--muted); }

    .switch {
      width: 44px;
      height: 24px;
      border-radius: 999px;
      border: none;
      background: #D4D4DC;
      position: relative;
      flex-shrink: 0;
      transition: background 0.2s;
    }
    .switch.on { background: var(--red); }
    .switch::after {
      content: "";
      position: absolute;
      top: 2px;
      left: 2px;
      width: 20px;
      height: 20px;
      border-radius: 50%;
      background: var(--white);
      box-shadow: 0 1px 3px rgba(0, 0, 0, 0.28);
      transition: transform 0.2s;
    }
    .switch.on::after { transform: translateX(20px); }

    /* 12 Quick Commands */
    .cmd-panel {
      padding: 14px 16px 18px;
      flex: 1;
    }

    .section-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      margin-bottom: 10px;
    }

    .section-title {
      font-size: 11px;
      font-weight: 900;
      text-transform: uppercase;
      letter-spacing: 0.08em;
      color: var(--muted);
    }

    .section-hint { font-size: 11px; color: var(--muted-light); font-weight: 600; }

    .cmd-grid {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 7px;
    }

    .cmd-btn {
      min-height: 54px;
      padding: 7px 9px;
      border-radius: 11px;
      border: 1.5px solid var(--border);
      background: var(--white);
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      text-align: left;
      transition: all 0.14s ease;
    }
    .cmd-btn:hover { border-color: var(--red); background: var(--red-soft); transform: translateY(-1px); }
    .cmd-btn:active { transform: scale(0.97); }

    .cmd-top {
      width: 100%;
      display: flex;
      align-items: center;
      justify-content: space-between;
    }

    .cmd-num {
      display: inline-flex;
      align-items: center;
      justify-content: center;
      min-width: 22px;
      height: 22px;
      padding: 0 5px;
      border-radius: 6px;
      background: var(--black);
      color: var(--white);
      font-size: 11px;
      font-weight: 800;
      transition: background 0.14s ease;
    }
    .cmd-btn:hover .cmd-num { background: var(--red); }

    .cmd-key { font-size: 10px; color: var(--muted-light); }
    .cmd-lbl {
      font-size: 11px;
      font-weight: 700;
      color: var(--black);
      margin-top: 4px;
      white-space: nowrap;
      overflow: hidden;
      text-overflow: ellipsis;
    }

    .tip-box {
      margin-top: 12px;
      padding: 10px 12px;
      border-radius: 11px;
      background: var(--panel);
      border-left: 3px solid var(--red);
      font-size: 11px;
      line-height: 1.5;
      color: var(--muted);
    }
    .tip-box strong { color: var(--black); }

    /* ==================== CHAT COLUMN ==================== */
    .chat-col {
      flex: 1;
      min-width: 0;
      display: flex;
      flex-direction: column;
      background: var(--panel);
    }

    .chat-feed {
      flex: 1;
      overflow-y: auto;
      padding: 18px 22px;
      display: flex;
      flex-direction: column;
      gap: 13px;
    }

    .msg-row { display: flex; }
    .msg-row.user { justify-content: flex-end; }
    .msg-row.assistant { justify-content: flex-start; }

    .bubble {
      max-width: 82%;
      padding: 13px 16px;
      border-radius: 16px;
      font-size: 14px;
      line-height: 1.56;
      white-space: pre-wrap;
      word-break: break-word;
    }

    .msg-row.user .bubble {
      background: var(--black);
      color: var(--white);
      border-bottom-right-radius: 4px;
      box-shadow: 0 4px 14px rgba(9, 9, 11, 0.16);
    }

    .msg-row.assistant .bubble {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-left: 3.5px solid var(--red);
      color: var(--black);
      border-bottom-left-radius: 4px;
      box-shadow: var(--shadow-sm);
    }

    .bubble-head {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 14px;
      margin-bottom: 5px;
    }

    .bubble-author {
      font-size: 10.5px;
      font-weight: 900;
      text-transform: uppercase;
      letter-spacing: 0.08em;
    }
    .msg-row.user .bubble-author { color: #A1A1AA; }
    .msg-row.assistant .bubble-author { color: var(--red); }

    .bubble-time { font-size: 10px; color: #A1A1AA; }

    .bubble-actions {
      margin-top: 9px;
      padding-top: 7px;
      border-top: 1px solid var(--panel);
      display: flex;
      flex-wrap: wrap;
      gap: 6px;
    }

    .mini-btn {
      border: 1px solid var(--border);
      background: var(--panel);
      color: var(--black);
      padding: 4px 10px;
      border-radius: 7px;
      font-size: 11px;
      font-weight: 700;
      transition: all 0.14s ease;
    }
    .mini-btn:hover { background: var(--black); color: var(--white); border-color: var(--black); }

    .chips-bar {
      padding: 8px 22px;
      border-top: 1px solid var(--border);
      display: flex;
      gap: 7px;
      overflow-x: auto;
      background: var(--panel);
      flex-shrink: 0;
    }

    .chip {
      flex-shrink: 0;
      border: 1.5px solid var(--border);
      background: var(--white);
      color: var(--black);
      padding: 6px 13px;
      border-radius: 999px;
      font-size: 12px;
      font-weight: 700;
      transition: all 0.14s ease;
    }
    .chip:hover { border-color: var(--red); color: var(--red); background: var(--red-soft); }

    .chat-input-bar {
      background: var(--white);
      border-top: 1.5px solid var(--border);
      padding: 11px 22px max(12px, var(--sab));
      flex-shrink: 0;
    }

    .chat-form {
      max-width: 920px;
      margin: 0 auto;
      display: flex;
      gap: 8px;
    }

    .chat-input {
      flex: 1;
      min-height: 46px;
      padding: 8px 15px;
      border-radius: 12px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      font-size: 14px;
      outline: none;
      transition: all 0.15s;
    }
    .chat-input:focus {
      background: var(--white);
      border-color: var(--black);
      box-shadow: 0 0 0 3px rgba(9, 9, 11, 0.06);
    }

    .send-btn {
      min-width: 82px;
      min-height: 46px;
      padding: 0 18px;
      border-radius: 12px;
      border: none;
      background: var(--red);
      color: var(--white);
      font-weight: 800;
      font-size: 13px;
      transition: background 0.15s;
    }
    .send-btn:hover { background: var(--red-dark); }

    /* ==================== CONTROL & NOTES VIEWS ==================== */
    .page-scroll {
      height: 100%;
      overflow-y: auto;
      padding: 18px 22px max(28px, var(--sab));
    }

    .container {
      max-width: 1120px;
      margin: 0 auto;
    }

    .card {
      background: var(--white);
      border: 1.5px solid var(--border);
      border-radius: 16px;
      padding: 17px 19px;
      margin-bottom: 16px;
      box-shadow: var(--shadow-sm);
    }

    .ctrl-header {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 12px;
    }

    .ctrl-title { font-size: 18px; font-weight: 900; letter-spacing: -0.025em; }
    .ctrl-sub { font-size: 12px; color: var(--muted); margin-top: 3px; }

    .ctrl-toolbar {
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 8px;
    }

    .seg-switch {
      display: inline-flex;
      border: 2px solid var(--black);
      border-radius: 11px;
      overflow: hidden;
      background: var(--white);
    }

    .seg-btn {
      border: none;
      background: var(--white);
      color: var(--black);
      padding: 8px 15px;
      font-size: 12px;
      font-weight: 800;
    }
    .seg-btn.active { background: var(--black); color: var(--white); }

    .ctrl-mic-btn {
      display: inline-flex;
      align-items: center;
      gap: 8px;
      padding: 8px 16px;
      border: 2px solid var(--red);
      border-radius: 11px;
      background: var(--red);
      color: var(--white);
      font-size: 13px;
      font-weight: 800;
      transition: all 0.15s;
    }
    .ctrl-mic-btn:hover { background: var(--red-dark); border-color: var(--red-dark); }
    .ctrl-mic-btn .rec-dot {
      width: 9px;
      height: 9px;
      border-radius: 50%;
      background: var(--white);
    }
    .ctrl-mic-btn.active {
      background: var(--black);
      border-color: var(--red);
      animation: orb-listen 1.2s infinite;
    }
    .ctrl-mic-btn.active .rec-dot { background: var(--red-bright); }

    .status-bar {
      margin-top: 14px;
      padding: 10px 14px;
      border-radius: 11px;
      background: var(--panel);
      border: 1px solid var(--border);
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 8px;
      font-size: 13px;
    }

    .mode-badge {
      padding: 4px 10px;
      border-radius: 8px;
      background: var(--black);
      color: var(--white);
      font-size: 11px;
      font-weight: 700;
    }

    .grid-5 { display: grid; grid-template-columns: repeat(5, 1fr); gap: 10px; }
    .grid-4 { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; }
    .grid-6 { display: grid; grid-template-columns: repeat(6, 1fr); gap: 9px; }

    .slot-card, .action-card {
      background: var(--white);
      border: 2px solid var(--border);
      border-radius: 14px;
      padding: 12px;
      display: flex;
      flex-direction: column;
      gap: 7px;
      cursor: pointer;
      transition: all 0.14s ease;
    }
    .slot-card:hover, .action-card:hover { border-color: var(--black); transform: translateY(-1px); }
    .action-card { border-color: var(--black); }
    .action-card.danger { border-color: var(--red); }

    .slot-card.flash, .action-card.flash {
      background: var(--red) !important;
      border-color: var(--red) !important;
      color: var(--white) !important;
      transform: scale(0.97);
    }
    .slot-card.flash .slot-tag { background: var(--black) !important; color: var(--white) !important; }
    .slot-card.flash input {
      background: var(--black) !important;
      border-color: var(--black) !important;
      color: var(--white) !important;
    }
    .action-card.flash .act-desc { color: #FEE2E2 !important; }

    .slot-top {
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 4px;
    }

    .slot-num { font-size: 14px; font-weight: 900; }
    .slot-tag {
      font-size: 10px;
      font-weight: 800;
      padding: 2px 7px;
      border-radius: 6px;
      background: var(--panel);
      color: var(--black);
    }

    .field-input {
      width: 100%;
      padding: 6px 9px;
      border-radius: 8px;
      border: 1px solid var(--border);
      background: var(--panel);
      font-size: 12px;
      outline: none;
    }
    .field-input:focus { border-color: var(--black); background: var(--white); }

    .act-title { font-size: 13.5px; font-weight: 900; }
    .act-desc { font-size: 11px; color: var(--muted); line-height: 1.35; }

    .tool-tile {
      border: 1.5px solid var(--border);
      background: var(--white);
      border-radius: 12px;
      padding: 11px 8px;
      font-size: 12px;
      font-weight: 800;
      display: flex;
      flex-direction: column;
      align-items: center;
      justify-content: center;
      gap: 4px;
      text-align: center;
      transition: all 0.14s ease;
    }
    .tool-tile:hover { border-color: var(--red); background: var(--red-soft); color: var(--red-dark); transform: translateY(-1px); }
    .tool-tile:active { transform: scale(0.96); }
    .tool-tile span.sub { font-size: 10px; color: var(--muted-light); font-weight: 600; }
    .tool-tile.danger { border-color: var(--red-border); color: var(--red-dark); }
    .tool-tile.danger:hover { background: var(--red); color: var(--white); border-color: var(--red); }
    .tool-tile.danger:hover span.sub { color: #FEE2E2; }

    .log-list {
      list-style: none;
      max-height: 132px;
      overflow-y: auto;
      display: flex;
      flex-direction: column;
      gap: 6px;
      font-size: 12px;
    }
    .log-list li {
      display: flex;
      justify-content: space-between;
      gap: 10px;
      color: var(--black);
      padding-bottom: 4px;
      border-bottom: 1px solid var(--panel);
    }

    /* ==================== NOTES & WORD STUDIO ==================== */
    .two-col {
      display: grid;
      grid-template-columns: 1fr 1fr;
      gap: 16px;
    }

    .textarea-box {
      width: 100%;
      min-height: 180px;
      padding: 12px;
      border-radius: 12px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      font-size: 13px;
      line-height: 1.56;
      resize: vertical;
      outline: none;
    }
    .textarea-box:focus { border-color: var(--black); background: var(--white); }

    .note-item {
      padding: 10px 12px;
      border-radius: 11px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      display: flex;
      align-items: flex-start;
      justify-content: space-between;
      gap: 10px;
      margin-bottom: 8px;
    }

    .note-text { font-size: 13px; font-weight: 500; line-height: 1.45; white-space: pre-wrap; word-break: break-word; }
    .note-meta { font-size: 10px; color: var(--muted-light); margin-top: 4px; }

    .btn-row {
      display: flex;
      flex-wrap: wrap;
      gap: 8px;
      margin-top: 10px;
    }

    .stats-bar {
      margin-top: 8px;
      font-size: 11px;
      color: var(--muted);
      font-weight: 700;
    }

    /* ==================== SETTINGS MODAL ==================== */
    .modal-backdrop {
      position: fixed;
      inset: 0;
      background: rgba(9, 9, 11, 0.62);
      backdrop-filter: blur(3px);
      display: flex;
      align-items: center;
      justify-content: center;
      padding: 16px;
      z-index: 50;
    }

    .modal {
      background: var(--white);
      border: 2px solid var(--black);
      border-radius: 18px;
      width: 100%;
      max-width: 460px;
      max-height: 90dvh;
      display: flex;
      flex-direction: column;
      overflow: hidden;
      box-shadow: 0 24px 64px rgba(0, 0, 0, 0.34);
    }

    .modal-head {
      padding: 15px 18px;
      border-bottom: 2px solid var(--red);
      display: flex;
      align-items: center;
      justify-content: space-between;
      background: var(--black);
      color: var(--white);
    }
    .modal-head h3 { font-size: 15px; font-weight: 800; letter-spacing: -0.01em; }

    .modal-close {
      width: 30px;
      height: 30px;
      border-radius: 8px;
      border: 1px solid rgba(255, 255, 255, 0.25);
      background: transparent;
      color: var(--white);
      font-size: 14px;
      font-weight: 700;
    }
    .modal-close:hover { background: var(--red); border-color: var(--red); }

    .modal-body {
      padding: 18px;
      overflow-y: auto;
      display: flex;
      flex-direction: column;
      gap: 14px;
    }

    .field-label {
      display: block;
      font-size: 11px;
      font-weight: 800;
      text-transform: uppercase;
      letter-spacing: 0.06em;
      color: var(--muted);
      margin-bottom: 6px;
    }

    .select-box {
      width: 100%;
      min-height: 42px;
      padding: 8px 10px;
      border-radius: 10px;
      border: 1.5px solid var(--border);
      background: var(--panel);
      font-size: 13px;
      font-weight: 600;
    }

    .pace-grid {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 7px;
    }

    .pace-btn {
      min-height: 38px;
      border-radius: 10px;
      border: 1.5px solid var(--border);
      background: var(--white);
      font-size: 12px;
      font-weight: 700;
    }
    .pace-btn.active { background: var(--red); border-color: var(--red); color: var(--white); }

    /* ==================== TOAST ==================== */
    #toast {
      position: fixed;
      bottom: 72px;
      left: 50%;
      transform: translateX(-50%);
      background: var(--black);
      color: var(--white);
      border: 1.5px solid var(--red);
      padding: 9px 17px;
      border-radius: 11px;
      font-size: 13px;
      font-weight: 700;
      box-shadow: 0 12px 30px rgba(0, 0, 0, 0.3);
      z-index: 60;
      max-width: 90vw;
      text-align: center;
    }

    /* ==================== RESPONSIVE ==================== */
    @media (max-width: 960px) {
      #view-assistant { flex-direction: column; }
      .studio-col { width: 100%; max-height: 50vh; border-right: none; border-bottom: 1.5px solid var(--border); }
      .grid-5 { grid-template-columns: repeat(3, 1fr); }
      .grid-6 { grid-template-columns: repeat(3, 1fr); }
      .grid-4 { grid-template-columns: repeat(2, 1fr); }
      .two-col { grid-template-columns: 1fr; }
    }

    @media (max-width: 600px) {
      .grid-5 { grid-template-columns: repeat(2, 1fr); }
      .grid-6 { grid-template-columns: repeat(2, 1fr); }
      header { padding: max(8px, var(--sat)) 12px 8px; }
      .tabs { width: 100%; justify-content: center; order: 3; }
      .tab-btn { flex: 1; padding: 7px 6px; font-size: 11px; }
    }
  
    /* Android-specific polish */
    .protocol-banner {
      background: #141418;
      color: #FFFFFF;
      border-bottom: 2px solid var(--red);
      padding: 8px 14px;
      font-size: 11.5px;
      line-height: 1.45;
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      flex-shrink: 0;
    }
    .protocol-banner strong { color: #FCA5A5; }
    .protocol-banner button {
      background: rgba(255,255,255,0.14);
      border: 1px solid rgba(255,255,255,0.28);
      color: #FFFFFF;
      border-radius: 7px;
      padding: 4px 9px;
      font-size: 11px;
      font-weight: 700;
      flex-shrink: 0;
    }
    .intent-bar {
      margin-top: 10px;
      padding: 10px 12px;
      border-radius: 12px;
      background: var(--black);
      color: var(--white);
      border: 1.5px solid var(--red);
      display: flex;
      align-items: center;
      justify-content: space-between;
      gap: 10px;
      font-size: 12.5px;
      font-weight: 700;
    }
    .intent-bar a {
      background: var(--red);
      color: #FFFFFF;
      text-decoration: none;
      padding: 7px 14px;
      border-radius: 9px;
      font-weight: 800;
      font-size: 12px;
      white-space: nowrap;
      flex-shrink: 0;
    }
    .intent-bar a:active { transform: scale(0.96); }
  </style>
</head>
<body>
  <div class="top-stripe"></div>

  <!-- Avviso automatico se aperto come file locale su Android (dove Chrome limita il microfono) -->
  <div id="protocol-banner" class="protocol-banner hidden">
    <div id="ui-protocol-msg"></div>
    <button id="btn-close-proto" type="button">OK</button>
  </div>

  <!-- ==================== HEADER ==================== -->
  <header>
    <div class="brand">
      <div class="logo">G</div>
      <div>
        <div class="brand-row">
          <h1>Ghost</h1>
          <span id="host-badge-wrap" class="host-badge connected">
            <span class="host-dot"></span>
            <span id="ui-host-badge">Android</span>
          </span>
          <span id="timer-pill" class="timer-pill hidden">
            <span class="mono" id="timer-display">00:00</span>
            <button id="btn-cancel-timer" type="button" aria-label="Stop timer">×</button>
          </span>
        </div>
        <div class="brand-sub" id="ui-subtitle">Assistente Vocale Android · Un regalo da Emanuele Zavagnin (MIT)</div>
      </div>
    </div>

    <div class="tabs" role="tablist">
      <button id="tab-assistant" class="tab-btn active" type="button" role="tab">Assistente</button>
      <button id="tab-control" class="tab-btn" type="button" role="tab">Controllo Android</button>
      <button id="tab-notes" class="tab-btn" type="button" role="tab">Note &amp; Studio Word</button>
    </div>

    <div class="header-right">
      <div class="lang-group" role="group" aria-label="Language">
        <button type="button" data-lang="it" class="lang-btn active">IT</button>
        <button type="button" data-lang="fr" class="lang-btn">FR</button>
        <button type="button" data-lang="es" class="lang-btn">ES</button>
        <button type="button" data-lang="en" class="lang-btn">EN</button>
      </div>
      <button id="btn-settings" class="icon-btn" type="button" aria-label="Impostazioni voce" title="Impostazioni">
        <svg width="18" height="18" fill="none" stroke="currentColor" stroke-width="2" viewBox="0 0 24 24">
          <path stroke-linecap="round" stroke-linejoin="round" d="M10.5 6h9.75M10.5 6a1.5 1.5 0 11-3 0m3 0a1.5 1.5 0 10-3 0M3.75 6H7.5m3 12h9.75m-9.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-3.75 0H7.5m9-6h3.75m-3.75 0a1.5 1.5 0 01-3 0m3 0a1.5 1.5 0 00-3 0m-9.75 0h9.75"/>
        </svg>
      </button>
    </div>
  </header>

  <!-- ==================== VIEW 1: ASSISTENTE ==================== -->
  <main id="view-assistant">
    <section class="studio-col scroll">
      <div class="orb-panel">
        <div class="voice-hud">
          <div class="hud-left">
            <span id="hud-dot" class="hud-dot"></span>
            <span id="status-text">Pronta ad ascoltare</span>
          </div>
          <span id="hud-locale" class="hud-locale mono">it-IT</span>
        </div>

        <button id="btn-mic-orb" class="orb-btn orb-idle" type="button" aria-label="Attiva microfono">
          <svg id="orb-mic-icon" width="38" height="38" fill="none" stroke="currentColor" stroke-width="1.9" viewBox="0 0 24 24">
            <path stroke-linecap="round" stroke-linejoin="round" d="M12 18.75a6 6 0 006-6v-1.5m-6 7.5a6 6 0 01-6-6v-1.5m6 7.5v3.75m-3.75 0h7.5M12 15.75a3 3 0 01-3-3V4.5a3 3 0 116 0v8.25a3 3 0 01-3 3z"/>
          </svg>
          <div id="orb-wave" class="eq-wave hidden">
            <span></span><span></span><span></span><span></span><span></span><span></span>
          </div>
        </button>

        <div class="interim-box" id="interim-text"></div>
        <div id="mic-alert" class="mic-alert hidden"></div>

        <!-- Barra rapida apertura app su Android Chrome -->
        <div id="assistant-intent-bar" class="intent-bar hidden" style="width:100%;">
          <span id="assistant-intent-label"></span>
          <a id="assistant-intent-link" href="#">Apri</a>
        </div>

        <div class="orb-actions">
          <button id="btn-mic-toggle" class="btn-red" type="button">
            <span id="ui-btn-mic">Parla con Ghost</span>
          </button>
          <button id="btn-stop-audio" class="btn-outline" type="button">
            <span id="ui-btn-stop">Silenzio</span>
          </button>
        </div>

        <div class="toggle-row">
          <div>
            <div class="toggle-label" id="ui-hf-label">Ascolto continuo (Mani libere)</div>
            <div class="toggle-sub" id="ui-hf-sub">Riattiva il microfono dopo ogni risposta</div>
          </div>
          <button id="toggle-handsfree" class="switch" type="button" role="switch" aria-checked="false"></button>
        </div>

        <div class="toggle-row" id="wakelock-row">
          <div>
            <div class="toggle-label" id="ui-wl-label">Mantieni schermo acceso</div>
            <div class="toggle-sub" id="ui-wl-sub">Evita lo spegnimento dello schermo Android</div>
          </div>
          <button id="toggle-wakelock" class="switch" type="button" role="switch" aria-checked="false"></button>
        </div>
      </div>

      <div class="cmd-panel">
        <div class="section-head">
          <span class="section-title" id="ui-cmd-title">Comandi Rapidi (1–12)</span>
          <span class="section-hint" id="ui-cmd-hint">Voce · Tocco · Numero</span>
        </div>
        <div id="commands-grid" class="cmd-grid"></div>
        <div class="tip-box" id="ui-cross-tip"></div>
      </div>
    </section>

    <section class="chat-col">
      <div id="chat-feed" class="chat-feed scroll"></div>
      <div id="quick-chips" class="chips-bar scroll"></div>
      <div class="chat-input-bar">
        <form id="chat-form" class="chat-form">
          <input id="chat-input" class="chat-input" type="text" autocomplete="off" />
          <button class="send-btn" type="submit" id="ui-btn-send">Invia</button>
        </form>
      </div>
    </section>
  </main>

  <!-- ==================== VIEW 2: CONTROLLO ANDROID ==================== -->
  <main id="view-control" class="hidden">
    <div class="page-scroll scroll">
      <div class="container">
        <div class="card">
          <div class="ctrl-header">
            <div>
              <h2 class="ctrl-title" id="ui-ctrl-title"></h2>
              <p class="ctrl-sub" id="ui-ctrl-sub"></p>
            </div>
            <div class="ctrl-toolbar">
              <button id="ctrlMicBtn" class="ctrl-mic-btn" type="button">
                <span class="rec-dot"></span>
                <span id="ctrlMicLabel"></span>
              </button>
              <button id="resetAndroidBtn" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 12px;"></button>
            </div>
          </div>

          <div id="ctrl-mic-alert" class="mic-alert hidden" style="margin-top:12px;"></div>

          <div id="ctrl-intent-bar" class="intent-bar hidden">
            <span id="ctrl-intent-label"></span>
            <a id="ctrl-intent-link" href="#">Apri</a>
          </div>

          <div class="status-bar">
            <div id="ctrlStatusText"></div>
            <span class="mode-badge" id="modeBadge"></span>
          </div>
        </div>

        <div style="margin-bottom:16px;">
          <div class="section-head"><span class="section-title" id="slotsTitle"></span></div>
          <div id="slotsGrid" class="grid-5"></div>
        </div>

        <div style="margin-bottom:16px;">
          <div class="section-head"><span class="section-title" id="actionsTitle"></span></div>
          <div id="actionsGrid" class="grid-4"></div>
        </div>

        <div class="card">
          <div class="section-head"><span class="section-title" id="ui-log-title"></span></div>
          <ul id="logList" class="log-list scroll"></ul>
        </div>

        <details id="androidHelp" class="card" style="font-size:12px;color:#52525B;line-height:1.55;">
          <summary id="ui-android-help-summary" style="font-weight:800;color:#09090B;cursor:pointer;"></summary>
          <div id="ui-android-help-body" style="margin-top:8px;"></div>
        </details>
      </div>
    </div>
  </main>

  <!-- ==================== VIEW 3: NOTE & STUDIO WORD ==================== -->
  <main id="view-notes" class="hidden">
    <div class="page-scroll scroll">
      <div class="container two-col">
        <div class="card">
          <div class="section-head">
            <span class="section-title" id="ui-notes-title"></span>
            <span class="section-hint mono" id="ui-notes-count">0</span>
          </div>
          <div style="display:flex;gap:8px;margin-bottom:12px;flex-wrap:wrap;">
            <input id="note-input" class="field-input" style="flex:1;min-width:160px;min-height:42px;font-size:13px;" type="text" />
            <button id="btn-dictate-note" class="btn-red" style="flex:0;min-height:42px;padding:0 13px;font-size:12px;white-space:nowrap;" type="button"></button>
            <button id="btn-add-note" class="btn-black" style="min-height:42px;padding:0 15px;" type="button">+</button>
          </div>
          <div id="notes-list" style="max-height:340px;overflow-y:auto;" class="scroll"></div>
          <div class="btn-row">
            <button id="btn-read-notes" class="btn-outline" type="button" style="min-height:36px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-share-notes" class="btn-outline" type="button" style="min-height:36px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-export-notes" class="btn-outline" type="button" style="min-height:36px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-clear-notes" class="btn-outline" type="button" style="min-height:36px;font-size:12px;padding:6px 11px;border-color:#CC1D24;color:#CC1D24;"></button>
          </div>
        </div>

        <div class="card">
          <div class="section-head">
            <span class="section-title" id="ui-studio-title"></span>
          </div>
          <textarea id="reader-textarea" class="textarea-box scroll"></textarea>
          <div class="stats-bar mono" id="reader-stats"></div>
          <div class="btn-row">
            <button id="btn-load-clip" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-read-box" class="btn-black" type="button" style="min-height:38px;font-size:12px;padding:6px 12px;"></button>
            <button id="btn-stop-box" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-clean-box" class="btn-red" type="button" style="flex:0;min-height:38px;font-size:12px;padding:6px 13px;white-space:nowrap;"></button>
            <button id="btn-share-box" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-copy-box" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
            <button id="btn-clear-box" class="btn-outline" type="button" style="min-height:38px;font-size:12px;padding:6px 11px;"></button>
          </div>
          <div class="tip-box" id="ui-cleaner-tip"></div>
        </div>
      </div>
    </div>
  </main>

  <!-- ==================== VOICE SETTINGS MODAL ==================== -->
  <div id="settings-modal" class="modal-backdrop hidden">
    <div class="modal">
      <div class="modal-head">
        <h3 id="ui-settings-title">Impostazioni Voce — Ghost Android</h3>
        <button id="btn-close-settings" class="modal-close" type="button" aria-label="Chiudi">✕</button>
      </div>
      <div class="modal-body scroll">
        <div class="toggle-row" style="margin-top:0;">
          <div>
            <div class="toggle-label" id="ui-autospeak-label"></div>
            <div class="toggle-sub" id="ui-autospeak-sub"></div>
          </div>
          <button id="toggle-autospeak" class="switch on" type="button" role="switch" aria-checked="true"></button>
        </div>

        <div class="toggle-row" style="margin-top:0;">
          <div>
            <div class="toggle-label" id="ui-ctrlspeak-label"></div>
            <div class="toggle-sub" id="ui-ctrlspeak-sub"></div>
          </div>
          <button id="toggle-ctrlspeak" class="switch on" type="button" role="switch" aria-checked="true"></button>
        </div>

        <div class="toggle-row" style="margin-top:0;">
          <div>
            <div class="toggle-label" id="ui-haptic-label"></div>
            <div class="toggle-sub" id="ui-haptic-sub"></div>
          </div>
          <button id="toggle-haptic" class="switch on" type="button" role="switch" aria-checked="true"></button>
        </div>

        <div>
          <label class="field-label" id="ui-voice-label" for="select-voice"></label>
          <select id="select-voice" class="select-box"></select>
        </div>

        <div>
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
            <label class="field-label" id="ui-pace-label" style="margin:0;"></label>
            <span class="mono" id="pace-badge" style="font-size:12px;font-weight:800;">0.96x</span>
          </div>
          <div class="pace-grid">
            <button type="button" data-pace="0.88" class="pace-btn"></button>
            <button type="button" data-pace="0.96" class="pace-btn active"></button>
            <button type="button" data-pace="1.08" class="pace-btn"></button>
          </div>
        </div>

        <div>
          <div style="display:flex;justify-content:space-between;align-items:center;margin-bottom:6px;">
            <label class="field-label" id="ui-pitch-label" for="range-pitch" style="margin:0;"></label>
            <span class="mono" id="pitch-badge" style="font-size:12px;font-weight:800;">1.00</span>
          </div>
          <input id="range-pitch" type="range" min="0.85" max="1.15" step="0.05" value="1.00" style="width:100%;accent-color:#CC1D24;cursor:pointer;" />
        </div>

        <div class="tip-box" id="json-storage-status" style="margin-top:0;"></div>

        <div class="tip-box" id="oss-credit-box" style="margin-top:0;background:#09090B;color:#FFFFFF;border-left:3px solid #E1252C;"></div>

        <div style="display:flex;flex-direction:column;gap:8px;padding-top:4px;">
          <button id="btn-install-pwa" class="btn-black hidden" type="button"></button>
          <button id="btn-test-voice" class="btn-red" type="button"></button>
          <div style="display:grid;grid-template-columns:1fr 1fr;gap:8px;">
            <button id="btn-export-json" class="btn-outline" type="button" style="font-size:12px;padding:8px 10px;"></button>
            <button id="btn-import-json" class="btn-outline" type="button" style="font-size:12px;padding:8px 10px;"></button>
          </div>
          <input id="input-import-json" type="file" accept=".json,application/json" class="hidden" />
          <button id="btn-clear-chat" class="btn-outline" type="button"></button>
        </div>
      </div>
    </div>
  </div>

  <!-- ==================== TOAST ==================== -->
  <div id="toast" class="hidden"></div>

  <!-- ==================== GHOST ANDROID ENGINE ==================== -->
  <script>
    (() => {
      'use strict';

      const STORAGE_KEY = 'ghost_android_app_state';
      const SLOTS = [1, 2, 3, 4, 5, 6, 7, 8, 9, 0];
      const LANG_ORDER = ['it', 'fr', 'es', 'en'];
      const PACE_ORDER = [0.88, 0.96, 1.08];

      const isAndroid = /Android/i.test(navigator.userAgent);
      const isMobile = isAndroid || /iPad|iPhone|iPod|Mobile/i.test(navigator.userAgent);
      const isLocalFile = location.protocol === 'file:' || location.protocol === 'content:';

      const I18N = {
        it: {
          locale: 'it-IT',
          langName: 'Italiano',
          badgeAndroid: 'Android',
          badgeWeb: 'Android Web',
          subtitle: 'Assistente Vocale Android · Un regalo da Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">Un regalo da Emanuele Zavagnin (2026)</strong><br>Ghost Android v1.1 — Software libero e gratuito (Licenza MIT), zero chiavi API, 100% locale.',
          protoWarning: '<strong>Nota Chrome Android:</strong> aprendo il file in locale, Chrome può bloccare il microfono. Per microfono e installazione sulla Home, aprilo via <strong>HTTPS (GitHub Pages)</strong>.',
          tabAssistant: 'Assistente',
          tabControl: 'Controllo Android',
          tabNotes: 'Note & Studio Word',
          statusIdle: 'Pronta ad ascoltare',
          statusListening: 'Ti ascolto...',
          statusSpeaking: 'Ghost sta parlando...',
          statusDictating: 'Dettatura nota in corso...',
          btnMicStart: 'Parla con Ghost',
          btnMicStop: 'Ferma ascolto',
          btnStop: 'Silenzio',
          btnSend: 'Invia',
          btnOpenNow: 'Apri ora',
          hfLabel: 'Ascolto continuo (Mani libere)',
          hfSub: 'Riattiva il microfono dopo ogni risposta',
          wlLabel: 'Mantieni schermo acceso',
          wlSub: 'Evita che lo schermo si spenga mentre usi Ghost',
          wlUnsupported: 'Blocco schermo attivo non supportato su questo browser.',
          cmdTitle: 'Comandi Rapidi (1–12)',
          cmdHint: 'Voce · Tocco · Numero',
          crossTip: 'Di\' <strong>"che ore sono"</strong>, <strong>"250 per 12"</strong>, <strong>"350 cv in kw"</strong>, <strong>"timer 3 minuti"</strong>, <strong>"nota ..."</strong>, <strong>"apri 5"</strong>, <strong>"apri whatsapp"</strong>, <strong>"fotocamera"</strong>, <strong>"mappe"</strong> o <strong>"batteria"</strong>.',
          inputPlaceholder: 'Scrivi o tocca il cerchio rosso per parlare...',
          settingsTitle: 'Impostazioni Voce — Ghost Android',
          autospeakLabel: 'Risposta vocale automatica',
          autospeakSub: 'Ghost legge ad alta voce ogni risposta',
          ctrlspeakLabel: 'Conferma vocale nel Controllo',
          ctrlspeakSub: 'Pronuncia una breve conferma per i comandi Android',
          hapticLabel: 'Feedback vibrazione (Aptico)',
          hapticSub: 'Leggera vibrazione al tocco dei comandi su Android',
          voiceLabel: 'Voce Dispositivo Android',
          paceLabel: 'Ritmo della voce',
          pitchLabel: 'Tono della voce',
          paceNames: { '0.88': 'Calma', '0.96': 'Equilibrata', '1.08': 'Fluida' },
          installPwaBtn: '📲 Installa Ghost su Android',
          testVoiceBtn: 'Ascolta voce di prova',
          exportJsonBtn: 'Backup (.json)',
          importJsonBtn: 'Ripristina (.json)',
          jsonStatusAndroid: '<strong>Archiviazione locale Android:</strong> note, chat e app rapide sono salvate solo sul tuo dispositivo (esportabili in <code>.json</code>).',
          jsonImported: 'Backup JSON ripristinato con successo.',
          jsonImportErr: 'File JSON non valido o danneggiato.',
          clearChatBtn: 'Cancella cronologia chat',
          testVoicePhrase: 'Ciao, sono Ghost per Android, un regalo da Emanuele Zavagnin. Sono pronta ad ascoltarti.',
          welcomeMsg: 'Ciao! Sono Ghost per Android, un regalo da Emanuele Zavagnin: gratuito, 100% locale e senza chiave API. Tocca il pulsante rosso per parlare: posso aprire le tue app Android, fare calcoli e conversioni, impostare timer, salvare note vocali, leggere e condividere testi puliti per Word.',
          youLabel: 'Tu',
          replay: 'Riascolta',
          copy: 'Copia',
          share: 'Condividi',
          copied: 'Copiato negli appunti',
          shared: 'Condivisione avviata',
          exported: 'File esportato e scaricato',
          noLastReply: 'Non c\'è ancora nessuna risposta da ripetere.',
          chatCleared: 'Nuova conversazione avviata.',
          langChanged: 'Lingua impostata su Italiano.',
          paceChanged: (n, r) => `Ritmo voce: ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Microfono bloccato:</strong> consenti il microfono in Chrome (icona lucchetto nella barra). Se hai aperto un file locale, usa la pagina HTTPS di GitHub Pages.',
          micErrNoDevice: '<strong>Nessun microfono rilevato:</strong> controlla il microfono dello smartphone.',
          micErrNoSpeech: 'Nessuna voce rilevata. Riprova parlando vicino al microfono.',
          micErrNetwork: 'Riconoscimento vocale Google temporaneamente non raggiungibile.',
          micErrUnsupported: '<strong>Voce non supportata in questo browser:</strong> usa Google Chrome o Microsoft Edge su Android.',
          commands: [
            { num: 1, key: '1', label: 'Microfono' },
            { num: 2, key: '2', label: 'Ripeti' },
            { num: 3, key: '3', label: 'Silenzio' },
            { num: 4, key: '4', label: 'Nuova chat' },
            { num: 5, key: '5', label: 'Lingua' },
            { num: 6, key: '6', label: 'Ora e Data' },
            { num: 7, key: '7', label: 'Leggi Appunti' },
            { num: 8, key: '8', label: 'Batteria/Stato' },
            { num: 9, key: '9', label: 'Ritmo voce' },
            { num: 10, key: '0', label: 'Copia' },
            { num: 11, key: '-', label: 'Esporta' },
            { num: 12, key: '=', label: 'Guida' }
          ],
          quickChips: ['Che ore sono?', 'Batteria', 'Timer 3 minuti', '350 cv in kw', 'Apri WhatsApp', 'Fotocamera', 'Guida'],
          helpSpeech: 'Comandi rapidi da 1 a 12: 1 microfono, 2 ripeti, 3 silenzio, 4 nuova chat, 5 lingua, 6 ora e data, 7 leggi appunti, 8 batteria e stato, 9 ritmo voce, 10 copia, 11 esporta, 12 guida. Su Android puoi anche dire apri 1 fino a 9 o 0, apri WhatsApp, Gmail, YouTube, Mappe, Word, Gemini, fotocamera, telefono, messaggi, sveglia, Wi-Fi o impostazioni.',
          timeAnswer: (time, date) => `Sono le ${time}. Oggi è ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} corrispondono a ${v2} ${u2}.`,
          timerSet: (lbl) => `Timer impostato per ${lbl}. Ti avviserò allo scadere.`,
          timerDone: 'Il timer è scaduto!',
          timerCancelled: 'Timer annullato.',
          timerNone: 'Nessun timer attivo al momento.',
          timerRemaining: (txt) => `Restano ${txt} sul timer.`,
          noteSaved: (txt) => `Nota salvata: "${txt}"`,
          notesEmpty: 'Non hai ancora nessuna nota salvata.',
          notesHeader: (n) => `Hai ${n} note salvate:`,
          notesCleared: 'Tutte le note sono state cancellate.',
          clipEmpty: 'Appunti vuoti o protetti dal browser. Incolla il testo nella scheda Note & Studio Word.',
          clipCleaned: 'Testo ripulito dai simboli Markdown e copiato pronto per Word.',
          sysAndroidReply: (battStr, notesN, timerStr, lang, onlineStr) => `Stato Ghost Android: ${battStr}${onlineStr}, lingua ${lang}, ${notesN} note salvate, ${timerStr}.`,
          battFmt: (pct, chg) => `batteria ${pct}%${chg ? ' (in carica)' : ''}, `,
          onlineYes: 'connesso',
          onlineNo: 'offline',
          searchOpened: (eng, q) => `Apro la ricerca su ${eng} per: "${q}".`,
          greetingReply: 'Ciao! Sono Ghost per Android, pronta ad ascoltarti. Dimmi un comando, un\'app da aprire, un calcolo o una nota.',
          thanksReply: 'Prego! Sono sempre qui quando hai bisogno.',
          fallbackReply: (q) => `Ho sentito "${q}". Non corrisponde a un comando diretto: puoi dire "cerca ${q}", "nota ${q}", "apri 1" oppure "guida".`,
          ctrlTitleAndroid: 'Controllo Vocale — Android',
          ctrlSub: 'Pronuncia un numero (1–9, 0) o un comando rapido Android (IT / FR / ES / EN)',
          ctrlMicStart: 'Attiva Microfono Diretto',
          ctrlMicStop: 'In Ascolto... (Ferma)',
          ctrlResetAndroid: 'Reset Android',
          ctrlStatusLbl: 'Stato',
          ctrlReady: 'Pronto. Attiva il microfono diretto o tocca una scheda.',
          ctrlListening: (l) => `In ascolto (${l}) — Di' "1", "5", "fotocamera", "telefono", "mappe", "wifi"...`,
          ctrlHeard: (txt) => `Riconosciuto: "${txt}"`,
          ctrlMicOff: 'Microfono diretto spento.',
          ctrlBadgeAndroid: 'Android · Intent Launcher & Deep Links',
          ctrlSlotsAndroid: 'Applicazioni Rapide Android (1 … 9, 0)',
          ctrlActionsAndroid: 'Comandi Rapidi Sistema Android',
          logTitle: 'Ultimi Comandi Eseguiti',
          logEmpty: 'Nessun comando eseguito ancora.',
          androidNoTarget: (l) => `Nessun package o link impostato per ${l}`,
          androidResetDone: 'App e comandi Android predefiniti ripristinati.',
          androidLaunchLog: (l, r) => `[Android] Avvio ${l} (${r})`,
          intentPrompt: (l) => `Pronto ad aprire ${l}:`,
          androidHelpSummary: 'Guida rapida Android: installazione Home, Package Name e Intent',
          androidHelpBody: '<p><strong>Installa come App su Android:</strong> apri questa pagina in <strong>Google Chrome</strong> (via HTTPS su GitHub Pages), tocca i 3 puntini <strong>⋮</strong> in alto a destra e scegli <strong>"Aggiungi a schermata Home"</strong> o <strong>"Installa app"</strong>.</p><p style="margin-top:6px;"><strong>Personalizza le 10 App:</strong> nel secondo campo di ogni scheda puoi scrivere un <strong>nome package Android</strong> (es. <code>com.whatsapp</code>, <code>com.spotify.music</code>), un <strong>URI intent://</strong>, oppure un link diretto (<code>https://...</code>, <code>tel:+33...</code>, <code>mailto:...</code>). Ghost genera automaticamente il comando di avvio per Chrome Android.</p>',
          numWords: { 1:'Uno',2:'Due',3:'Tre',4:'Quattro',5:'Cinque',6:'Sei',7:'Sette',8:'Otto',9:'Nove',0:'Zero' },
          actLabels: {
            phone: 'Telefono', sms: 'Messaggi SMS', email: 'Email', maps: 'Mappe / GPS',
            camera: 'Fotocamera', alarm: 'Sveglia', wifi: 'Impostazioni Wi-Fi', settings: 'Impostazioni'
          },
          actDescs: {
            phone: 'tel: · IT: telefono/chiama · FR: téléphone · EN: call',
            sms: 'sms: · IT: messaggi/sms · FR: messages · EN: sms',
            email: 'mailto: · IT: email/posta · FR: mail · EN: email',
            maps: 'geo: · IT: mappe/navigatore · FR: cartes · EN: maps',
            camera: 'Intent Camera · IT: fotocamera · FR: caméra · EN: camera',
            alarm: 'Intent Alarms · IT: sveglia · FR: réveil · EN: alarm',
            wifi: 'Intent Wi-Fi · IT/FR/ES/EN: wifi / wi-fi',
            settings: 'Intent Settings · IT: impostazioni · FR: paramètres'
          },
          notesTitle: 'Blocco Note Vocale & Testo',
          notePlaceholder: 'Scrivi una nota o clicca "Detta Nota"...',
          btnDictateNote: '🎙 Detta Nota',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Leggi Tutte',
          btnShareNotes: 'Condividi',
          btnExportNotes: 'Esporta .txt',
          btnClearNotes: 'Svuota',
          studioTitle: 'Lettore Vocale & Pulitore Testo per Word',
          readerPlaceholder: 'Incolla qui un testo o carica gli appunti per farlo leggere a voce, ripulirlo per Word o condividerlo su Android...',
          btnLoadClip: 'Carica Appunti',
          btnReadBox: 'Leggi a Voce',
          btnCleanBox: 'Pulisci per Word',
          btnShareBox: 'Condividi',
          btnCopyBox: 'Copia',
          btnClearBox: 'Svuota',
          cleanerTip: '<strong>Pulitore Word & Condivisione Android:</strong> rimuove <code>**</code>, <code>###</code>, backtick, link Markdown e spazi doppi; puoi poi inviare il testo direttamente a Word, Gmail o WhatsApp.',
          statsFmt: (w, c, s) => `${w} parole · ${c} caratteri · lettura ~${s}s`
        },

        fr: {
          locale: 'fr-FR',
          langName: 'Français',
          badgeAndroid: 'Android',
          badgeWeb: 'Android Web',
          subtitle: 'Assistante Vocale Android · Un cadeau d\'Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">Un cadeau d\'Emanuele Zavagnin (2026)</strong><br>Ghost Android v1.1 — Logiciel libre et gratuit (Licence MIT), zéro clé API, 100 % local.',
          protoWarning: '<strong>Note Chrome Android :</strong> en ouvrant le fichier localement, Chrome peut bloquer le micro. Pour le micro et l\'installation sur l\'écran d\'accueil, ouvrez-le via <strong>HTTPS (GitHub Pages)</strong>.',
          tabAssistant: 'Assistante',
          tabControl: 'Contrôle Android',
          tabNotes: 'Notes & Studio Word',
          statusIdle: 'Prête à vous écouter',
          statusListening: 'Je vous écoute...',
          statusSpeaking: 'Ghost parle...',
          statusDictating: 'Dictée de note en cours...',
          btnMicStart: 'Parler à Ghost',
          btnMicStop: 'Arrêter l\'écoute',
          btnStop: 'Silence',
          btnSend: 'Envoyer',
          btnOpenNow: 'Ouvrir',
          hfLabel: 'Écoute continue (Mains libres)',
          hfSub: 'Réactive le micro après chaque réponse',
          wlLabel: 'Garder l\'écran allumé',
          wlSub: 'Empêche la mise en veille pendant l\'utilisation',
          wlUnsupported: 'Maintien de l\'écran non pris en charge par ce navigateur.',
          cmdTitle: 'Commandes Rapides (1–12)',
          cmdHint: 'Voix · Touche · Chiffre',
          crossTip: 'Dites <strong>"quelle heure est-il"</strong>, <strong>"250 fois 12"</strong>, <strong>"350 cv en kw"</strong>, <strong>"minuteur 3 minutes"</strong>, <strong>"note ..."</strong>, <strong>"ouvre 5"</strong>, <strong>"ouvre whatsapp"</strong>, <strong>"caméra"</strong> ou <strong>"batterie"</strong>.',
          inputPlaceholder: 'Écrivez ou touchez le cercle rouge pour parler...',
          settingsTitle: 'Paramètres Voix — Ghost Android',
          autospeakLabel: 'Réponse vocale automatique',
          autospeakSub: 'Ghost lit chaque réponse à voix haute',
          ctrlspeakLabel: 'Confirmation vocale (Contrôle)',
          ctrlspeakSub: 'Prononce une brève confirmation pour Android',
          hapticLabel: 'Retour haptique (Vibration)',
          hapticSub: 'Légère vibration au toucher sur Android',
          voiceLabel: 'Voix Appareil Android',
          paceLabel: 'Rythme de la voix',
          pitchLabel: 'Hauteur de la voix',
          paceNames: { '0.88': 'Calme', '0.96': 'Équilibré', '1.08': 'Fluide' },
          installPwaBtn: '📲 Installer Ghost sur Android',
          testVoiceBtn: 'Écouter un exemple',
          exportJsonBtn: 'Sauvegarde (.json)',
          importJsonBtn: 'Restaurer (.json)',
          jsonStatusAndroid: '<strong>Stockage local Android :</strong> notes, chat et raccourcis sont enregistrés uniquement sur votre appareil (exportables en <code>.json</code>).',
          jsonImported: 'Sauvegarde JSON restaurée avec succès.',
          jsonImportErr: 'Fichier JSON invalide ou corrompu.',
          clearChatBtn: 'Effacer l\'historique du chat',
          testVoicePhrase: 'Bonjour, je suis Ghost pour Android, un cadeau offert par Emanuele Zavagnin, prêt à vous aider.',
          welcomeMsg: 'Bonjour ! Je suis Ghost pour Android, un cadeau offert par Emanuele Zavagnin : gratuit, 100 % local et sans clé API. Touchez le bouton rouge pour parler : lancement d\'applications Android, calculs, conversions, minuteurs, notes vocales et nettoyage Word.',
          youLabel: 'Vous',
          replay: 'Réécouter',
          copy: 'Copier',
          share: 'Partager',
          copied: 'Copié dans le presse-papiers',
          shared: 'Partage ouvert',
          exported: 'Fichier exporté et téléchargé',
          noLastReply: 'Aucune réponse précédente à répéter.',
          chatCleared: 'Nouvelle conversation démarrée.',
          langChanged: 'Langue définie sur le Français.',
          paceChanged: (n, r) => `Rythme vocal : ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Micro bloqué :</strong> autorisez le micro dans Chrome (icône cadenas). Pour un accès complet, ouvrez via HTTPS (GitHub Pages).',
          micErrNoDevice: '<strong>Aucun micro détecté :</strong> vérifiez votre téléphone.',
          micErrNoSpeech: 'Aucune voix détectée. Réessayez plus près du micro.',
          micErrNetwork: 'Reconnaissance vocale Google temporairement indisponible.',
          micErrUnsupported: '<strong>Voix non prise en charge :</strong> utilisez Google Chrome ou Microsoft Edge sur Android.',
          commands: [
            { num: 1, key: '1', label: 'Micro' },
            { num: 2, key: '2', label: 'Répéter' },
            { num: 3, key: '3', label: 'Silence' },
            { num: 4, key: '4', label: 'Nouveau' },
            { num: 5, key: '5', label: 'Langue' },
            { num: 6, key: '6', label: 'Heure/Date' },
            { num: 7, key: '7', label: 'Lire Copié' },
            { num: 8, key: '8', label: 'Batterie' },
            { num: 9, key: '9', label: 'Rythme' },
            { num: 10, key: '0', label: 'Copier' },
            { num: 11, key: '-', label: 'Exporter' },
            { num: 12, key: '=', label: 'Guide' }
          ],
          quickChips: ['Quelle heure est-il ?', 'Batterie', 'Minuteur 3 minutes', '350 cv en kw', 'Ouvre WhatsApp', 'Caméra', 'Guide'],
          helpSpeech: 'Commandes 1 à 12 : 1 micro, 2 répéter, 3 silence, 4 nouveau chat, 5 langue, 6 heure et date, 7 lire le presse-papiers, 8 batterie et état, 9 rythme vocal, 10 copier, 11 exporter, 12 guide. Sur Android dites aussi ouvre 1 à 9 ou 0, WhatsApp, Gmail, YouTube, Maps, caméra, téléphone, messages, réveil ou Wi-Fi.',
          timeAnswer: (time, date) => `Il est ${time}. Nous sommes le ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} équivalent à ${v2} ${u2}.`,
          timerSet: (lbl) => `Minuteur réglé sur ${lbl}. Je vous préviendrai à la fin.`,
          timerDone: 'Le minuteur est terminé !',
          timerCancelled: 'Minuteur annulé.',
          timerNone: 'Aucun minuteur actif.',
          timerRemaining: (txt) => `Il reste ${txt} sur le minuteur.`,
          noteSaved: (txt) => `Note enregistrée : "${txt}"`,
          notesEmpty: 'Aucune note enregistrée pour le moment.',
          notesHeader: (n) => `Vous avez ${n} notes enregistrées :`,
          notesCleared: 'Toutes les notes ont été effacées.',
          clipEmpty: 'Presse-papiers vide ou bloqué. Collez le texte dans Notes & Studio Word.',
          clipCleaned: 'Texte nettoyé du Markdown et copié prêt pour Word.',
          sysAndroidReply: (battStr, notesN, timerStr, lang, onlineStr) => `État Ghost Android : ${battStr}${onlineStr}, langue ${lang}, ${notesN} notes enregistrées, ${timerStr}.`,
          battFmt: (pct, chg) => `batterie ${pct}%${chg ? ' (en charge)' : ''}, `,
          onlineYes: 'connecté',
          onlineNo: 'hors ligne',
          searchOpened: (eng, q) => `Ouverture de la recherche ${eng} pour : "${q}".`,
          greetingReply: 'Bonjour ! Je suis Ghost pour Android, prête à vous écouter.',
          thanksReply: 'Avec plaisir ! Toujours prête.',
          fallbackReply: (q) => `J'ai entendu "${q}". Essayez "cherche ${q}", "note ${q}", "ouvre 1" ou "guide".`,
          ctrlTitleAndroid: 'Contrôle Vocal — Android',
          ctrlSub: 'Prononcez un chiffre (1–9, 0) ou une commande Android (IT / FR / ES / EN)',
          ctrlMicStart: 'Activer Micro Direct',
          ctrlMicStop: 'À l\'écoute... (Arrêter)',
          ctrlResetAndroid: 'Réinit. Android',
          ctrlStatusLbl: 'État',
          ctrlReady: 'Prêt. Activez le micro direct ou touchez une carte.',
          ctrlListening: (l) => `À l'écoute (${l}) — Dites "1", "5", "caméra", "téléphone", "cartes", "wifi"...`,
          ctrlHeard: (txt) => `Reconnu : "${txt}"`,
          ctrlMicOff: 'Micro direct éteint.',
          ctrlBadgeAndroid: 'Android · Intent Launcher & Deep Links',
          ctrlSlotsAndroid: 'Applications Rapides Android (1 … 9, 0)',
          ctrlActionsAndroid: 'Commandes Rapides Système Android',
          logTitle: 'Dernières Commandes Exécutées',
          logEmpty: 'Aucune commande exécutée.',
          androidNoTarget: (l) => `Aucun package ou lien défini pour ${l}`,
          androidResetDone: 'Paramètres Android restaurés.',
          androidLaunchLog: (l, r) => `[Android] Lancement ${l} (${r})`,
          intentPrompt: (l) => `Prêt à ouvrir ${l} :`,
          androidHelpSummary: 'Guide rapide Android : Écran d\'accueil, Package Name et Intent',
          androidHelpBody: '<p><strong>Installer comme App sur Android :</strong> ouvrez cette page dans <strong>Google Chrome</strong> (via HTTPS sur GitHub Pages), touchez le menu <strong>⋮</strong> en haut à droite puis <strong>« Ajouter à l\'écran d\'accueil »</strong> ou <strong>« Installer l\'application »</strong>.</p><p style="margin-top:6px;"><strong>Personnaliser les 10 Apps :</strong> indiquez un <strong>nom de package Android</strong> (ex. <code>com.whatsapp</code>), un <strong>URI intent://</strong> ou un lien direct (<code>https://...</code>, <code>tel:</code>, <code>mailto:</code>).</p>',
          numWords: { 1:'Un',2:'Deux',3:'Trois',4:'Quatre',5:'Cinq',6:'Six',7:'Sept',8:'Huit',9:'Neuf',0:'Zéro' },
          actLabels: {
            phone: 'Téléphone', sms: 'Messages SMS', email: 'Email', maps: 'Cartes / GPS',
            camera: 'Caméra', alarm: 'Réveil', wifi: 'Paramètres Wi-Fi', settings: 'Paramètres'
          },
          actDescs: {
            phone: 'tel: · téléphone / appelle / call',
            sms: 'sms: · messages / sms',
            email: 'mailto: · mail / email',
            maps: 'geo: · cartes / maps / GPS',
            camera: 'Intent Camera · caméra / appareil photo',
            alarm: 'Intent Alarms · réveil / alarme',
            wifi: 'Intent Wi-Fi · wifi / wi-fi',
            settings: 'Intent Settings · paramètres / réglages'
          },
          notesTitle: 'Bloc-notes Vocal & Texte',
          notePlaceholder: 'Écrivez une note ou cliquez sur "Dicter"...',
          btnDictateNote: '🎙 Dicter Note',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Tout Lire',
          btnShareNotes: 'Partager',
          btnExportNotes: 'Exporter .txt',
          btnClearNotes: 'Vider',
          studioTitle: 'Lecteur Vocal & Nettoyeur Texte pour Word',
          readerPlaceholder: 'Collez un texte ici ou chargez le presse-papiers pour le lire, le nettoyer pour Word ou le partager sur Android...',
          btnLoadClip: 'Charger Copié',
          btnReadBox: 'Lire à Voix Haute',
          btnCleanBox: 'Nettoyer pour Word',
          btnShareBox: 'Partager',
          btnCopyBox: 'Copier',
          btnClearBox: 'Vider',
          cleanerTip: '<strong>Nettoyeur Word & Partage Android :</strong> supprime <code>**</code>, <code>###</code>, backticks, liens Markdown et doubles espaces, puis partagez directement vers Word, Gmail ou WhatsApp.',
          statsFmt: (w, c, s) => `${w} mots · ${c} caractères · lecture ~${s}s`
        },

        es: {
          locale: 'es-ES',
          langName: 'Español',
          badgeAndroid: 'Android',
          badgeWeb: 'Android Web',
          subtitle: 'Asistente de Voz Android · Un regalo de Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">Un regalo de Emanuele Zavagnin (2026)</strong><br>Ghost Android v1.1 — Software libre y gratuito (Licencia MIT), cero claves API, 100 % local.',
          protoWarning: '<strong>Nota Chrome Android:</strong> al abrir un archivo local, Chrome puede bloquear el micrófono. Para micrófono e instalación en Inicio, ábrelo vía <strong>HTTPS (GitHub Pages)</strong>.',
          tabAssistant: 'Asistente',
          tabControl: 'Control Android',
          tabNotes: 'Notas y Estudio Word',
          statusIdle: 'Lista para escuchar',
          statusListening: 'Te escucho...',
          statusSpeaking: 'Ghost está hablando...',
          statusDictating: 'Dictando nota...',
          btnMicStart: 'Hablar con Ghost',
          btnMicStop: 'Detener escucha',
          btnStop: 'Silencio',
          btnSend: 'Enviar',
          btnOpenNow: 'Abrir ahora',
          hfLabel: 'Escucha continua (Manos libres)',
          hfSub: 'Reactiva el micrófono tras cada respuesta',
          wlLabel: 'Mantener pantalla encendida',
          wlSub: 'Evita que la pantalla se apague mientras usas Ghost',
          wlUnsupported: 'Pantalla siempre activa no compatible en este navegador.',
          cmdTitle: 'Comandos Rápidos (1–12)',
          cmdHint: 'Voz · Toque · Número',
          crossTip: 'Di <strong>"qué hora es"</strong>, <strong>"250 por 12"</strong>, <strong>"350 cv a kw"</strong>, <strong>"temporizador 3 minutos"</strong>, <strong>"nota ..."</strong>, <strong>"abre 5"</strong>, <strong>"abre whatsapp"</strong>, <strong>"cámara"</strong> o <strong>"batería"</strong>.',
          inputPlaceholder: 'Escribe o toca el círculo rojo para hablar...',
          settingsTitle: 'Ajustes de Voz — Ghost Android',
          autospeakLabel: 'Respuesta de voz automática',
          autospeakSub: 'Ghost lee cada respuesta en voz alta',
          ctrlspeakLabel: 'Confirmación vocal (Control)',
          ctrlspeakSub: 'Pronuncia una breve confirmación en Android',
          hapticLabel: 'Vibración háptica',
          hapticSub: 'Suave vibración al tocar botones en Android',
          voiceLabel: 'Voz Dispositivo Android',
          paceLabel: 'Ritmo de la voz',
          pitchLabel: 'Tono de la voz',
          paceNames: { '0.88': 'Calma', '0.96': 'Equilibrada', '1.08': 'Fluida' },
          installPwaBtn: '📲 Instalar Ghost en Android',
          testVoiceBtn: 'Escuchar voz de prueba',
          exportJsonBtn: 'Respaldo (.json)',
          importJsonBtn: 'Restaurar (.json)',
          jsonStatusAndroid: '<strong>Almacenamiento local Android:</strong> notas, chat y accesos se guardan solo en tu dispositivo (exportables en <code>.json</code>).',
          jsonImported: 'Respaldo JSON restaurado correctamente.',
          jsonImportErr: 'Archivo JSON no válido o dañado.',
          clearChatBtn: 'Borrar historial del chat',
          testVoicePhrase: 'Hola, soy Ghost para Android, un regalo de Emanuele Zavagnin, listo para ayudarte.',
          welcomeMsg: '¡Hola! Soy Ghost para Android, un regalo de Emanuele Zavagnin: gratuito, 100 % local y sin clave API. Toca el botón rojo para hablar: abre tus apps Android, haz cálculos, conversiones, temporizadores, notas de voz y limpieza para Word.',
          youLabel: 'Tú',
          replay: 'Repetir',
          copy: 'Copiar',
          share: 'Compartir',
          copied: 'Copiado al portapapeles',
          shared: 'Compartir abierto',
          exported: 'Archivo exportado y descargado',
          noLastReply: 'No hay respuesta anterior para repetir.',
          chatCleared: 'Nueva conversación iniciada.',
          langChanged: 'Idioma cambiado a Español.',
          paceChanged: (n, r) => `Ritmo de voz: ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Micrófono bloqueado:</strong> permite el micrófono en Chrome. Para acceso completo, abre la página HTTPS en GitHub Pages.',
          micErrNoDevice: '<strong>No se detecta micrófono:</strong> revisa el micrófono del teléfono.',
          micErrNoSpeech: 'No se detectó voz. Intenta hablar más cerca.',
          micErrNetwork: 'Reconocimiento de voz temporalmente inaccesible.',
          micErrUnsupported: '<strong>Voz no compatible:</strong> usa Google Chrome o Microsoft Edge en Android.',
          commands: [
            { num: 1, key: '1', label: 'Micrófono' },
            { num: 2, key: '2', label: 'Repetir' },
            { num: 3, key: '3', label: 'Silencio' },
            { num: 4, key: '4', label: 'Nuevo chat' },
            { num: 5, key: '5', label: 'Idioma' },
            { num: 6, key: '6', label: 'Hora/Fecha' },
            { num: 7, key: '7', label: 'Leer Copiado' },
            { num: 8, key: '8', label: 'Batería' },
            { num: 9, key: '9', label: 'Ritmo' },
            { num: 10, key: '0', label: 'Copiar' },
            { num: 11, key: '-', label: 'Exportar' },
            { num: 12, key: '=', label: 'Guía' }
          ],
          quickChips: ['¿Qué hora es?', 'Batería', 'Temporizador 3 minutos', '350 cv a kw', 'Abre WhatsApp', 'Cámara', 'Guía'],
          helpSpeech: 'Comandos 1 a 12: 1 micrófono, 2 repetir, 3 silencio, 4 nuevo chat, 5 idioma, 6 hora y fecha, 7 leer portapapeles, 8 batería y estado, 9 ritmo, 10 copiar, 11 exportar, 12 guía. En Android di también abre 1 a 9 o 0, WhatsApp, Gmail, YouTube, Maps, cámara, teléfono, mensajes, alarma o Wi-Fi.',
          timeAnswer: (time, date) => `Son las ${time}. Hoy es ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} equivalen a ${v2} ${u2}.`,
          timerSet: (lbl) => `Temporizador configurado para ${lbl}. Te avisaré al terminar.`,
          timerDone: '¡El temporizador ha terminado!',
          timerCancelled: 'Temporizador cancelado.',
          timerNone: 'No hay ningún temporizador activo.',
          timerRemaining: (txt) => `Quedan ${txt} en el temporizador.`,
          noteSaved: (txt) => `Nota guardada: "${txt}"`,
          notesEmpty: 'Todavía no tienes notas guardadas.',
          notesHeader: (n) => `Tienes ${n} notas guardadas:`,
          notesCleared: 'Todas las notas han sido borradas.',
          clipEmpty: 'Portapapeles vacío o bloqueado. Pega el texto en Notas y Estudio Word.',
          clipCleaned: 'Texto limpiado de Markdown y copiado listo para Word.',
          sysAndroidReply: (battStr, notesN, timerStr, lang, onlineStr) => `Estado Ghost Android: ${battStr}${onlineStr}, idioma ${lang}, ${notesN} notas guardadas, ${timerStr}.`,
          battFmt: (pct, chg) => `batería ${pct}%${chg ? ' (cargando)' : ''}, `,
          onlineYes: 'conectado',
          onlineNo: 'sin conexión',
          searchOpened: (eng, q) => `Abriendo búsqueda en ${eng} para: "${q}".`,
          greetingReply: '¡Hola! Soy Ghost para Android, lista para escucharte.',
          thanksReply: '¡De nada! Siempre lista.',
          fallbackReply: (q) => `Escuché "${q}". Prueba "busca ${q}", "nota ${q}", "abre 1" o "guía".`,
          ctrlTitleAndroid: 'Control de Voz — Android',
          ctrlSub: 'Di un número (1–9, 0) o un comando rápido Android (IT / FR / ES / EN)',
          ctrlMicStart: 'Activar Micro Directo',
          ctrlMicStop: 'Escuchando... (Parar)',
          ctrlResetAndroid: 'Restaurar Android',
          ctrlStatusLbl: 'Estado',
          ctrlReady: 'Listo. Activa el micro directo o toca una tarjeta.',
          ctrlListening: (l) => `Escuchando (${l}) — Di "1", "5", "cámara", "teléfono", "mapas", "wifi"...`,
          ctrlHeard: (txt) => `Reconocido: "${txt}"`,
          ctrlMicOff: 'Micro directo apagado.',
          ctrlBadgeAndroid: 'Android · Intent Launcher y Deep Links',
          ctrlSlotsAndroid: 'Aplicaciones Rápidas Android (1 … 9, 0)',
          ctrlActionsAndroid: 'Comandos Rápidos de Sistema Android',
          logTitle: 'Últimos Comandos Ejecutados',
          logEmpty: 'Ningún comando ejecutado todavía.',
          androidNoTarget: (l) => `Sin paquete o enlace configurado para ${l}`,
          androidResetDone: 'Ajustes Android restaurados.',
          androidLaunchLog: (l, r) => `[Android] Inicio ${l} (${r})`,
          intentPrompt: (l) => `Listo para abrir ${l}:`,
          androidHelpSummary: 'Guía rápida Android: Pantalla de Inicio, Package Name e Intent',
          androidHelpBody: '<p><strong>Instalar como App en Android:</strong> abre esta página en <strong>Google Chrome</strong> (vía HTTPS en GitHub Pages), toca <strong>⋮</strong> arriba a la derecha y elige <strong>"Añadir a pantalla de inicio"</strong> o <strong>"Instalar aplicación"</strong>.</p><p style="margin-top:6px;"><strong>Personalizar las 10 Apps:</strong> escribe un <strong>nombre de paquete Android</strong> (ej. <code>com.whatsapp</code>), un <strong>URI intent://</strong> o un enlace directo (<code>https://...</code>, <code>tel:</code>, <code>mailto:</code>).</p>',
          numWords: { 1:'Uno',2:'Dos',3:'Tres',4:'Cuatro',5:'Cinco',6:'Seis',7:'Siete',8:'Ocho',9:'Nueve',0:'Cero' },
          actLabels: {
            phone: 'Teléfono', sms: 'Mensajes SMS', email: 'Email', maps: 'Mapas / GPS',
            camera: 'Cámara', alarm: 'Alarma', wifi: 'Ajustes Wi-Fi', settings: 'Ajustes'
          },
          actDescs: {
            phone: 'tel: · teléfono / llamar',
            sms: 'sms: · mensajes / sms',
            email: 'mailto: · correo / email',
            maps: 'geo: · mapas / GPS',
            camera: 'Intent Camera · cámara / foto',
            alarm: 'Intent Alarms · alarma / reloj',
            wifi: 'Intent Wi-Fi · wifi / wi-fi',
            settings: 'Intent Settings · ajustes / configuración'
          },
          notesTitle: 'Bloc de Notas Voz y Texto',
          notePlaceholder: 'Escribe una nota o pulsa "Dictar Nota"...',
          btnDictateNote: '🎙 Dictar Nota',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Leer Todas',
          btnShareNotes: 'Compartir',
          btnExportNotes: 'Exportar .txt',
          btnClearNotes: 'Vaciar',
          studioTitle: 'Lector de Voz y Limpiador para Word',
          readerPlaceholder: 'Pega texto aquí o carga el portapapeles para leerlo, limpiarlo para Word o compartirlo en Android...',
          btnLoadClip: 'Cargar Copiado',
          btnReadBox: 'Leer en Voz Alta',
          btnCleanBox: 'Limpiar para Word',
          btnShareBox: 'Compartir',
          btnCopyBox: 'Copiar',
          btnClearBox: 'Vaciar',
          cleanerTip: '<strong>Limpiador Word y Compartir Android:</strong> elimina <code>**</code>, <code>###</code>, backticks, enlaces Markdown y espacios dobles, y compártelo directo a Word, Gmail o WhatsApp.',
          statsFmt: (w, c, s) => `${w} palabras · ${c} caracteres · lectura ~${s}s`
        },

        en: {
          locale: 'en-US',
          langName: 'English',
          badgeAndroid: 'Android',
          badgeWeb: 'Android Web',
          subtitle: 'Android Voice Assistant · A gift from Emanuele Zavagnin (MIT)',
          ossCredit: '🎁 <strong style="color:#FFFFFF;">A gift from Emanuele Zavagnin (2026)</strong><br>Ghost Android v1.1 — Free &amp; open-source software (MIT License), zero API keys, 100% local.',
          protoWarning: '<strong>Chrome Android Note:</strong> opening a local file may block microphone access in Chrome. For full mic &amp; Home Screen app install, open via <strong>HTTPS (GitHub Pages)</strong>.',
          tabAssistant: 'Assistant',
          tabControl: 'Android Control',
          tabNotes: 'Notes & Word Studio',
          statusIdle: 'Ready to listen',
          statusListening: 'Listening...',
          statusSpeaking: 'Ghost is speaking...',
          statusDictating: 'Dictating note...',
          btnMicStart: 'Speak to Ghost',
          btnMicStop: 'Stop listening',
          btnStop: 'Silence',
          btnSend: 'Send',
          btnOpenNow: 'Open now',
          hfLabel: 'Continuous listening (Hands-free)',
          hfSub: 'Resumes mic after each response',
          wlLabel: 'Keep screen awake',
          wlSub: 'Prevents Android display from turning off',
          wlUnsupported: 'Screen Wake Lock is not supported in this browser.',
          cmdTitle: 'Quick Commands (1–12)',
          cmdHint: 'Voice · Tap · Number',
          crossTip: 'Say <strong>"what time is it"</strong>, <strong>"250 times 12"</strong>, <strong>"350 hp to kw"</strong>, <strong>"timer 3 minutes"</strong>, <strong>"note ..."</strong>, <strong>"open 5"</strong>, <strong>"open whatsapp"</strong>, <strong>"camera"</strong>, or <strong>"battery"</strong>.',
          inputPlaceholder: 'Type or tap the red circle to speak...',
          settingsTitle: 'Voice Settings — Ghost Android',
          autospeakLabel: 'Automatic voice response',
          autospeakSub: 'Ghost reads every reply aloud',
          ctrlspeakLabel: 'Spoken confirmation (Control)',
          ctrlspeakSub: 'Speaks a short confirmation for Android actions',
          hapticLabel: 'Haptic vibration feedback',
          hapticSub: 'Subtle vibration when tapping controls on Android',
          voiceLabel: 'Android Device Voice',
          paceLabel: 'Voice pace',
          pitchLabel: 'Voice pitch',
          paceNames: { '0.88': 'Calm', '0.96': 'Balanced', '1.08': 'Fluid' },
          installPwaBtn: '📲 Install Ghost on Android',
          testVoiceBtn: 'Play sample voice',
          exportJsonBtn: 'Backup (.json)',
          importJsonBtn: 'Restore (.json)',
          jsonStatusAndroid: '<strong>Android local storage:</strong> notes, chat, and shortcuts stay locally on your device (exportable as <code>.json</code>).',
          jsonImported: 'JSON backup restored successfully.',
          jsonImportErr: 'Invalid or corrupted JSON file.',
          clearChatBtn: 'Clear chat history',
          testVoicePhrase: 'Hello, I am Ghost for Android, a gift from Emanuele Zavagnin, ready to help you.',
          welcomeMsg: 'Hello! I am Ghost for Android, a gift from Emanuele Zavagnin: free, 100% local, and with zero API keys required. Tap the red button to talk: launch Android apps, do math and conversions, set timers, dictate voice notes, and clean text for Word.',
          youLabel: 'You',
          replay: 'Replay',
          copy: 'Copy',
          share: 'Share',
          copied: 'Copied to clipboard',
          shared: 'Share sheet opened',
          exported: 'File exported and downloaded',
          noLastReply: 'No previous reply to repeat.',
          chatCleared: 'New conversation started.',
          langChanged: 'Language set to English.',
          paceChanged: (n, r) => `Voice pace: ${n} (${r}x).`,
          micErrNotAllowed: '<strong>Microphone blocked:</strong> allow mic permission in Chrome. For full mic support, open over HTTPS (GitHub Pages).',
          micErrNoDevice: '<strong>No microphone detected:</strong> check your device microphone.',
          micErrNoSpeech: 'No speech detected. Try speaking closer to the mic.',
          micErrNetwork: 'Google speech recognition service is temporarily unreachable.',
          micErrUnsupported: '<strong>Voice not supported in this browser:</strong> use Google Chrome or Microsoft Edge on Android.',
          commands: [
            { num: 1, key: '1', label: 'Mic' },
            { num: 2, key: '2', label: 'Repeat' },
            { num: 3, key: '3', label: 'Silence' },
            { num: 4, key: '4', label: 'New chat' },
            { num: 5, key: '5', label: 'Language' },
            { num: 6, key: '6', label: 'Time/Date' },
            { num: 7, key: '7', label: 'Read Clip' },
            { num: 8, key: '8', label: 'Battery' },
            { num: 9, key: '9', label: 'Pace' },
            { num: 10, key: '0', label: 'Copy' },
            { num: 11, key: '-', label: 'Export' },
            { num: 12, key: '=', label: 'Guide' }
          ],
          quickChips: ['What time is it?', 'Battery', 'Timer 3 minutes', '350 hp to kw', 'Open WhatsApp', 'Camera', 'Guide'],
          helpSpeech: 'Quick commands 1 to 12: 1 mic, 2 repeat, 3 silence, 4 new chat, 5 language, 6 time and date, 7 read clipboard, 8 battery status, 9 voice pace, 10 copy, 11 export, 12 guide. On Android you can also say open 1 to 9 or 0, open WhatsApp, Gmail, YouTube, Maps, Word, Gemini, camera, phone, messages, alarm, Wi-Fi, or settings.',
          timeAnswer: (time, date) => `It is ${time}. Today is ${date}.`,
          calcAnswer: (expr, res) => `${expr} = ${res}`,
          convAnswer: (v1, u1, v2, u2) => `${v1} ${u1} equals ${v2} ${u2}.`,
          timerSet: (lbl) => `Timer set for ${lbl}. I will alert you when time is up.`,
          timerDone: 'Your timer is up!',
          timerCancelled: 'Timer cancelled.',
          timerNone: 'No active timer right now.',
          timerRemaining: (txt) => `${txt} remaining on the timer.`,
          noteSaved: (txt) => `Note saved: "${txt}"`,
          notesEmpty: 'You have no saved notes yet.',
          notesHeader: (n) => `You have ${n} saved notes:`,
          notesCleared: 'All notes cleared.',
          clipEmpty: 'Clipboard is empty or restricted. Paste text in Notes & Word Studio.',
          clipCleaned: 'Text cleaned of Markdown symbols and copied ready for Word.',
          sysAndroidReply: (battStr, notesN, timerStr, lang, onlineStr) => `Ghost Android status: ${battStr}${onlineStr}, language ${lang}, ${notesN} saved notes, ${timerStr}.`,
          battFmt: (pct, chg) => `battery ${pct}%${chg ? ' (charging)' : ''}, `,
          onlineYes: 'online',
          onlineNo: 'offline',
          searchOpened: (eng, q) => `Opening ${eng} search for: "${q}".`,
          greetingReply: 'Hello! I am Ghost for Android, ready to listen.',
          thanksReply: 'You are welcome! Always here when you need me.',
          fallbackReply: (q) => `I heard "${q}". Try "search ${q}", "note ${q}", "open 1", or "guide".`,
          ctrlTitleAndroid: 'Voice Control — Android',
          ctrlSub: 'Say a number (1–9, 0) or quick Android command (IT / FR / ES / EN)',
          ctrlMicStart: 'Activate Direct Mic',
          ctrlMicStop: 'Listening... (Stop)',
          ctrlResetAndroid: 'Reset Android',
          ctrlStatusLbl: 'Status',
          ctrlReady: 'Ready. Activate Direct Mic or tap a card.',
          ctrlListening: (l) => `Listening (${l}) — Say "1", "5", "camera", "phone", "maps", "wifi"...`,
          ctrlHeard: (txt) => `Recognized: "${txt}"`,
          ctrlMicOff: 'Direct mic off.',
          ctrlBadgeAndroid: 'Android · Intent Launcher & Deep Links',
          ctrlSlotsAndroid: 'Quick Android Apps (1 … 9, 0)',
          ctrlActionsAndroid: 'Quick Android System Actions',
          logTitle: 'Recent Executed Commands',
          logEmpty: 'No commands executed yet.',
          androidNoTarget: (l) => `No package or link set for ${l}`,
          androidResetDone: 'Android defaults restored.',
          androidLaunchLog: (l, r) => `[Android] Launching ${l} (${r})`,
          intentPrompt: (l) => `Ready to open ${l}:`,
          androidHelpSummary: 'Android Quick Guide: Home Screen Install, Package Names & Intents',
          androidHelpBody: '<p><strong>Install as an Android App:</strong> open this page in <strong>Google Chrome</strong> (via HTTPS on GitHub Pages), tap the <strong>⋮</strong> menu at the top right, and choose <strong>"Add to Home screen"</strong> or <strong>"Install app"</strong>.</p><p style="margin-top:6px;"><strong>Customize the 10 Apps:</strong> enter an <strong>Android package name</strong> (e.g. <code>com.whatsapp</code>), an <strong>intent:// URI</strong>, or a direct link (<code>https://...</code>, <code>tel:</code>, <code>mailto:</code>).</p>',
          numWords: { 1:'One',2:'Two',3:'Three',4:'Four',5:'Five',6:'Six',7:'Seven',8:'Eight',9:'Nine',0:'Zero' },
          actLabels: {
            phone: 'Phone', sms: 'Messages SMS', email: 'Email', maps: 'Maps / GPS',
            camera: 'Camera', alarm: 'Alarm / Clock', wifi: 'Wi-Fi Settings', settings: 'Settings'
          },
          actDescs: {
            phone: 'tel: · phone / call',
            sms: 'sms: · messages / sms',
            email: 'mailto: · mail / email',
            maps: 'geo: · maps / navigation',
            camera: 'Intent Camera · camera / photo',
            alarm: 'Intent Alarms · alarm / clock',
            wifi: 'Intent Wi-Fi · wifi / wi-fi',
            settings: 'Intent Settings · settings'
          },
          notesTitle: 'Voice & Text Notepad',
          notePlaceholder: 'Type a note or click "Dictate Note"...',
          btnDictateNote: '🎙 Dictate Note',
          btnDictateStop: '⏹ Stop',
          btnReadNotes: 'Read All',
          btnShareNotes: 'Share',
          btnExportNotes: 'Export .txt',
          btnClearNotes: 'Clear',
          studioTitle: 'Voice Reader & Word Text Cleaner',
          readerPlaceholder: 'Paste text here or load clipboard to read aloud, clean for Word, or share on Android...',
          btnLoadClip: 'Load Clipboard',
          btnReadBox: 'Read Aloud',
          btnCleanBox: 'Clean for Word',
          btnShareBox: 'Share',
          btnCopyBox: 'Copy',
          btnClearBox: 'Clear',
          cleanerTip: '<strong>Word Cleaner & Android Share:</strong> strips <code>**</code>, <code>###</code>, backticks, Markdown links, and extra spaces, then share straight to Word, Gmail, or WhatsApp.',
          statsFmt: (w, c, s) => `${w} words · ${c} chars · ~${s}s read`
        }
      };

      const FEMALE_VOICE_PREFS = {
        it: ['google italiano', 'it-it-x-it', 'elsa', 'alice', 'federica', 'isabella', 'silvia'],
        fr: ['google français', 'fr-fr-x-fr', 'denise', 'amélie', 'amelie', 'audrey', 'hortense'],
        es: ['google español', 'es-es-x-ee', 'elvira', 'helena', 'mónica', 'monica', 'paulina'],
        en: ['google us english', 'en-us-x-sfg', 'aria', 'jenny', 'samantha', 'karen', 'zira']
      };

      const DEFAULT_ANDROID_SLOTS = {
        1: { name: 'Word', target: 'com.microsoft.office.word' },
        2: { name: 'Google Foto', target: 'com.google.android.apps.photos' },
        3: { name: 'Note (Keep)', target: 'com.google.android.keep' },
        4: { name: 'Gmail', target: 'com.google.android.gm' },
        5: { name: 'WhatsApp', target: 'com.whatsapp' },
        6: { name: 'Gemini', target: 'com.google.android.apps.bard' },
        7: { name: 'Calendario', target: 'com.google.android.calendar' },
        8: { name: 'Google Maps', target: 'com.google.android.apps.maps' },
        9: { name: 'YouTube', target: 'com.google.android.youtube' },
        0: { name: 'Impostazioni', target: 'com.android.settings' }
      };

      const DEFAULT_ANDROID_ACTIONS = {
        phone: 'tel:',
        sms: 'sms:',
        email: 'mailto:',
        maps: 'geo:0,0?q=',
        camera: 'intent:#Intent;action=android.media.action.STILL_IMAGE_CAMERA;end',
        alarm: 'intent:#Intent;action=android.intent.action.SHOW_ALARMS;end',
        wifi: 'intent:#Intent;action=android.settings.WIFI_SETTINGS;end',
        settings: 'intent:#Intent;action=android.settings.SETTINGS;end'
      };

      const ANDROID_ACTIONS_META = [
        { id: 'phone', danger: false },
        { id: 'sms', danger: false },
        { id: 'email', danger: false },
        { id: 'maps', danger: false },
        { id: 'camera', danger: false },
        { id: 'alarm', danger: false },
        { id: 'wifi', danger: false },
        { id: 'settings', danger: true }
      ];

      const state = {
        lang: 'it',
        activeTab: 'assistant',
        handsFree: false,
        wakeLockEnabled: false,
        autoSpeak: true,
        ctrlSpeak: true,
        haptic: true,
        voiceURI: '',
        pace: 0.96,
        pitch: 1.0,
        messages: [],
        notes: [],
        androidSlots: JSON.parse(JSON.stringify(DEFAULT_ANDROID_SLOTS)),
        androidActions: Object.assign({}, DEFAULT_ANDROID_ACTIONS),
        ctrlLogs: [],
        lastReply: '',
        orbState: 'idle',
        isListeningAI: false,
        isListeningCtrl: false,
        isDictatingNote: false,
        audioUnlocked: false,
        timerEnd: null,
        timerInterval: null
      };

      const $ = (id) => document.getElementById(id);
      function escapeHtml(str) {
        return String(str ?? '')
          .replace(/&/g, '&amp;')
          .replace(/</g, '&lt;')
          .replace(/>/g, '&gt;')
          .replace(/"/g, '&quot;')
          .replace(/'/g, '&#39;');
      }

      function vibrate(ms = 22) {
        if (!state.haptic) return;
        try { if (navigator.vibrate) navigator.vibrate(ms); } catch (e) {}
      }

      // ==================== WAKE LOCK (ANDROID SCREEN ON) ====================
      let wakeLockSentinel = null;
      async function requestWakeLock() {
        if (!('wakeLock' in navigator)) return false;
        try {
          if (wakeLockSentinel) return true;
          wakeLockSentinel = await navigator.wakeLock.request('screen');
          wakeLockSentinel.addEventListener('release', () => { wakeLockSentinel = null; });
          return true;
        } catch (e) {
          wakeLockSentinel = null;
          return false;
        }
      }
      async function releaseWakeLock() {
        try {
          if (wakeLockSentinel) {
            await wakeLockSentinel.release();
            wakeLockSentinel = null;
          }
        } catch (e) {}
      }
      document.addEventListener('visibilitychange', () => {
        if (document.visibilityState === 'visible' && state.wakeLockEnabled) {
          requestWakeLock();
        }
      });

      // ==================== PWA INSTALL PROMPT ====================
      let deferredInstallPrompt = null;
      window.addEventListener('beforeinstallprompt', (e) => {
        e.preventDefault();
        deferredInstallPrompt = e;
        $('btn-install-pwa').classList.remove('hidden');
      });
      window.addEventListener('appinstalled', () => {
        deferredInstallPrompt = null;
        $('btn-install-pwa').classList.add('hidden');
      });

      // ==================== STATE PERSISTENCE ====================
      function applyStateObject(p) {
        if (!p || typeof p !== 'object') return false;
        if (I18N[p.lang]) state.lang = p.lang;
        if (['assistant', 'control', 'notes'].includes(p.activeTab)) state.activeTab = p.activeTab;
        if (typeof p.handsFree === 'boolean') state.handsFree = p.handsFree;
        if (typeof p.wakeLockEnabled === 'boolean') state.wakeLockEnabled = p.wakeLockEnabled;
        if (typeof p.autoSpeak === 'boolean') state.autoSpeak = p.autoSpeak;
        if (typeof p.ctrlSpeak === 'boolean') state.ctrlSpeak = p.ctrlSpeak;
        if (typeof p.haptic === 'boolean') state.haptic = p.haptic;
        if (typeof p.voiceURI === 'string' && p.voiceURI) state.voiceURI = p.voiceURI;
        if (typeof p.pace === 'number' && Number.isFinite(p.pace)) state.pace = p.pace;
        if (typeof p.pitch === 'number' && Number.isFinite(p.pitch)) state.pitch = p.pitch;
        if (Array.isArray(p.messages)) state.messages = p.messages.slice(-50);
        if (Array.isArray(p.notes)) state.notes = p.notes.slice(-100);
        if (p.androidSlots && typeof p.androidSlots === 'object') {
          state.androidSlots = Object.assign(JSON.parse(JSON.stringify(DEFAULT_ANDROID_SLOTS)), p.androidSlots);
        }
        if (p.androidActions && typeof p.androidActions === 'object') {
          state.androidActions = Object.assign({}, DEFAULT_ANDROID_ACTIONS, p.androidActions);
        }
        return true;
      }

      function serializeState() {
        return {
          updatedAt: Date.now(),
          platform: 'android',
          lang: state.lang,
          activeTab: state.activeTab,
          handsFree: state.handsFree,
          wakeLockEnabled: state.wakeLockEnabled,
          autoSpeak: state.autoSpeak,
          ctrlSpeak: state.ctrlSpeak,
          haptic: state.haptic,
          voiceURI: state.voiceURI,
          pace: state.pace,
          pitch: state.pitch,
          messages: state.messages.slice(-50),
          notes: state.notes.slice(-100),
          androidSlots: state.androidSlots,
          androidActions: state.androidActions
        };
      }

      function loadState() {
        try {
          const raw = localStorage.getItem(STORAGE_KEY);
          if (!raw) return;
          applyStateObject(JSON.parse(raw));
        } catch (e) {}
      }

      function saveState() {
        try {
          localStorage.setItem(STORAGE_KEY, JSON.stringify(serializeState()));
        } catch (e) {}
      }

      let toastTimer = null;
      function showToast(msg) {
        const el = $('toast');
        el.textContent = msg;
        el.classList.remove('hidden');
        clearTimeout(toastTimer);
        toastTimer = setTimeout(() => el.classList.add('hidden'), 3200);
      }

      function unlockAudio() {
        if (state.audioUnlocked) return;
        try {
          const Ctx = window.AudioContext || window.webkitAudioContext;
          if (Ctx) {
            const ctx = new Ctx();
            if (ctx.state === 'suspended') ctx.resume();
          }
          if ('speechSynthesis' in window) {
            const u = new SpeechSynthesisUtterance('');
            u.volume = 0;
            window.speechSynthesis.speak(u);
          }
          state.audioUnlocked = true;
        } catch (e) {}
      }

      function formatTime() {
        return new Date().toLocaleTimeString(I18N[state.lang].locale, { hour: '2-digit', minute: '2-digit' });
      }

      function cleanMarkdownText(text) {
        return text
          .replace(/```[\s\S]*?```/g, (m) => m.replace(/```[a-zA-Z]*\n?/g, '').replace(/```/g, ''))
          .replace(/`([^`]+)`/g, '$1')
          .replace(/\*\*([^*]+)\*\*/g, '$1')
          .replace(/\*([^*]+)\*/g, '$1')
          .replace(/__([^_]+)__/g, '$1')
          .replace(/^#{1,6}\s+/gm, '')
          .replace(/^\s*[-*•]\s+/gm, '- ')
          .replace(/\[([^\]]+)\]\([^)]+\)/g, '$1')
          .replace(/[ \t]{2,}/g, ' ')
          .replace(/\n{3,}/g, '\n\n')
          .trim();
      }

      async function copyText(text) {
        vibrate(18);
        if (navigator.clipboard && window.isSecureContext) {
          try {
            await navigator.clipboard.writeText(text);
            showToast(I18N[state.lang].copied);
            return;
          } catch (e) {}
        }
        const ta = document.createElement('textarea');
        ta.value = text;
        ta.style.position = 'fixed';
        ta.style.opacity = '0';
        document.body.appendChild(ta);
        ta.select();
        try {
          document.execCommand('copy');
          showToast(I18N[state.lang].copied);
        } catch (e) {}
        document.body.removeChild(ta);
      }

      async function shareText(text, title = 'Ghost Android') {
        vibrate(18);
        if (navigator.share) {
          try {
            await navigator.share({ title, text });
            showToast(I18N[state.lang].shared);
            return;
          } catch (e) {
            if (e && e.name === 'AbortError') return;
          }
        }
        await copyText(text);
      }

      async function readClipboardText() {
        try {
          if (navigator.clipboard && navigator.clipboard.readText) {
            return await navigator.clipboard.readText();
          }
        } catch (e) {}
        return '';
      }

      function playChime() {
        vibrate([120, 80, 120]);
        try {
          const Ctx = window.AudioContext || window.webkitAudioContext;
          if (!Ctx) return;
          const ctx = new Ctx();
          [523.25, 659.25, 783.99].forEach((freq, i) => {
            const osc = ctx.createOscillator();
            const gain = ctx.createGain();
            osc.type = 'sine';
            osc.frequency.value = freq;
            gain.gain.setValueAtTime(0.001, ctx.currentTime + i * 0.16);
            gain.gain.exponentialRampToValueAtTime(0.2, ctx.currentTime + i * 0.16 + 0.03);
            gain.gain.exponentialRampToValueAtTime(0.001, ctx.currentTime + i * 0.16 + 0.45);
            osc.connect(gain);
            gain.connect(ctx.destination);
            osc.start(ctx.currentTime + i * 0.16);
            osc.stop(ctx.currentTime + i * 0.16 + 0.48);
          });
        } catch (e) {}
      }

      // ==================== SPEECH SYNTHESIS ====================
      let speakToken = 0;

      function populateVoices() {
        if (!('speechSynthesis' in window)) return;
        const voices = window.speechSynthesis.getVoices();
        const match = voices.filter(v => v.lang.toLowerCase().startsWith(state.lang));
        const list = match.length ? match : voices;
        const sel = $('select-voice');
        sel.innerHTML = '';
        list.forEach(v => {
          const opt = document.createElement('option');
          opt.value = v.voiceURI;
          opt.textContent = `${v.name} (${v.lang})`;
          sel.appendChild(opt);
        });
        if (list.some(v => v.voiceURI === state.voiceURI)) {
          sel.value = state.voiceURI;
          return;
        }
        const prefs = FEMALE_VOICE_PREFS[state.lang] || [];
        let best = list.find(v => prefs.some(p => v.name.toLowerCase().includes(p) || v.voiceURI.toLowerCase().includes(p))) || list[0];
        if (best) {
          state.voiceURI = best.voiceURI;
          sel.value = best.voiceURI;
        }
      }

      function stopSpeaking() {
        speakToken++;
        if ('speechSynthesis' in window) window.speechSynthesis.cancel();
        if (state.orbState === 'speaking') setOrbState('idle');
      }

      function splitIntoSentences(text) {
        const clean = cleanMarkdownText(text).replace(/\n+/g, '. ');
        const parts = clean.match(/[^.!?]+[.!?]*/g) || [clean];
        return parts.map(p => p.trim()).filter(Boolean);
      }

      function speak(text, allowHandsFreeResume = true) {
        if (!text || !('speechSynthesis' in window)) return;
        stopSpeaking();
        const myToken = speakToken;
        const chunks = splitIntoSentences(text);
        if (!chunks.length) return;

        const voices = window.speechSynthesis.getVoices();
        const selectedVoice = voices.find(v => v.voiceURI === state.voiceURI);
        let idx = 0;

        setOrbState('speaking');

        const speakNext = () => {
          if (myToken !== speakToken) return;
          if (idx >= chunks.length) {
            setOrbState('idle');
            if (allowHandsFreeResume && state.activeTab === 'assistant' && state.handsFree && !state.isListeningAI) {
              setTimeout(() => {
                if (myToken === speakToken && state.activeTab === 'assistant' && state.handsFree && state.orbState === 'idle') {
                  startListeningAI(true);
                }
              }, 520);
            }
            return;
          }
          const u = new SpeechSynthesisUtterance(chunks[idx++]);
          u.lang = I18N[state.lang].locale;
          u.rate = state.pace;
          u.pitch = state.pitch;
          if (selectedVoice) u.voice = selectedVoice;
          u.onend = speakNext;
          u.onerror = () => { if (myToken === speakToken) setOrbState('idle'); };
          window.speechSynthesis.speak(u);
        };

        speakNext();
      }

      function setOrbState(s) {
        state.orbState = s;
        const t = I18N[state.lang];
        const orb = $('btn-mic-orb');
        const dot = $('hud-dot');
        orb.classList.remove('orb-idle', 'orb-listening', 'orb-speaking');
        dot.classList.remove('listening', 'speaking');
        $('orb-mic-icon').classList.remove('hidden');
        $('orb-wave').classList.add('hidden');
        $('btn-mic-toggle').classList.remove('active-rec');

        if (s === 'listening') {
          orb.classList.add('orb-listening');
          dot.classList.add('listening');
          $('orb-mic-icon').classList.add('hidden');
          $('orb-wave').classList.remove('hidden');
          $('status-text').textContent = t.statusListening;
          $('ui-btn-mic').textContent = t.btnMicStop;
          $('btn-mic-toggle').classList.add('active-rec');
        } else if (s === 'speaking') {
          orb.classList.add('orb-speaking');
          dot.classList.add('speaking');
          $('orb-mic-icon').classList.add('hidden');
          $('orb-wave').classList.remove('hidden');
          $('status-text').textContent = t.statusSpeaking;
          $('ui-btn-mic').textContent = t.btnMicStart;
        } else {
          orb.classList.add('orb-idle');
          $('status-text').textContent = t.statusIdle;
          $('ui-btn-mic').textContent = t.btnMicStart;
        }
      }

      // ==================== MATH & UNIT CONVERTER ====================
      function safeEvaluateExpression(expr) {
        const tokens = expr.match(/\d+(?:\.\d+)?|[+\-*/()]/g);
        if (!tokens || tokens.join('') !== expr) return null;
        let pos = 0;
        const peek = () => tokens[pos];
        const consume = () => tokens[pos++];

        function parseExpr() {
          let left = parseTerm();
          if (left === null) return null;
          while (peek() === '+' || peek() === '-') {
            const op = consume();
            const right = parseTerm();
            if (right === null) return null;
            left = op === '+' ? left + right : left - right;
          }
          return left;
        }
        function parseTerm() {
          let left = parseFactor();
          if (left === null) return null;
          while (peek() === '*' || peek() === '/') {
            const op = consume();
            const right = parseFactor();
            if (right === null || (op === '/' && right === 0)) return null;
            left = op === '*' ? left * right : left / right;
          }
          return left;
        }
        function parseFactor() {
          if (peek() === '-') { consume(); const v = parseFactor(); return v === null ? null : -v; }
          if (peek() === '+') { consume(); return parseFactor(); }
          if (peek() === '(') {
            consume();
            const v = parseExpr();
            if (peek() !== ')') return null;
            consume();
            return v;
          }
          const n = consume();
          if (!n || !/^\d+(?:\.\d+)?$/.test(n)) return null;
          return parseFloat(n);
        }

        const res = parseExpr();
        if (res === null || pos !== tokens.length || !Number.isFinite(res)) return null;
        return res;
      }

      function tryUnitConversion(input) {
        const s = input.toLowerCase().replace(',', '.').replace(/\bgradi\b|\bdegrés\b|\bgrados\b|\bdegrees\b/g, '').trim();
        const uPat = '(km\\/h|kmh|mph|cv|cavalli|hp|kw|kilowatt|nm|newton\\s*metri|lb-?ft|°?c|celsius|°?f|fahrenheit|km|mi|miglia|miles|kg|lb|libbre|lbs|cm|in|pollici|inches|m|ft|piedi|feet)';
        const re = new RegExp('(\\d+(?:\\.\\d+)?)\\s*' + uPat + '\\s*(?:in|to|en|a|->|=)\\s*' + uPat + '\\b', 'i');
        const m = s.match(re);
        if (!m) return null;
        const val = parseFloat(m[1]);
        const norm = (u) => {
          u = u.replace('°', '').replace(/\s+/g, '').toLowerCase();
          if (u === 'kmh' || u === 'km/h') return 'km/h';
          if (u === 'mph') return 'mph';
          if (u === 'cv' || u === 'hp' || u === 'cavalli') return 'CV';
          if (u === 'kw' || u === 'kilowatt') return 'kW';
          if (u === 'nm' || u === 'newtonmetri') return 'Nm';
          if (u === 'lbft' || u === 'lb-ft') return 'lb-ft';
          if (u === 'c' || u === 'celsius') return '°C';
          if (u === 'f' || u === 'fahrenheit') return '°F';
          if (u === 'km') return 'km';
          if (u === 'mi' || u === 'miglia' || u === 'miles') return 'mi';
          if (u === 'kg') return 'kg';
          if (u === 'lb' || u === 'libbre' || u === 'lbs') return 'lb';
          if (u === 'cm') return 'cm';
          if (u === 'in' || u === 'pollici' || u === 'inches') return 'in';
          if (u === 'm') return 'm';
          if (u === 'ft' || u === 'piedi' || u === 'feet') return 'ft';
          return u;
        };
        const u1 = norm(m[2]), u2 = norm(m[3]);
        let res = null;
        if (u1 === 'km/h' && u2 === 'mph') res = val * 0.621371;
        else if (u1 === 'mph' && u2 === 'km/h') res = val / 0.621371;
        else if (u1 === 'CV' && u2 === 'kW') res = val * 0.735499;
        else if (u1 === 'kW' && u2 === 'CV') res = val / 0.735499;
        else if (u1 === 'Nm' && u2 === 'lb-ft') res = val * 0.737562;
        else if (u1 === 'lb-ft' && u2 === 'Nm') res = val / 0.737562;
        else if (u1 === '°C' && u2 === '°F') res = (val * 9 / 5) + 32;
        else if (u1 === '°F' && u2 === '°C') res = (val - 32) * 5 / 9;
        else if (u1 === 'km' && u2 === 'mi') res = val * 0.621371;
        else if (u1 === 'mi' && u2 === 'km') res = val / 0.621371;
        else if (u1 === 'kg' && u2 === 'lb') res = val * 2.20462;
        else if (u1 === 'lb' && u2 === 'kg') res = val / 2.20462;
        else if (u1 === 'cm' && u2 === 'in') res = val / 2.54;
        else if (u1 === 'in' && u2 === 'cm') res = val * 2.54;
        else if (u1 === 'm' && u2 === 'ft') res = val * 3.28084;
        else if (u1 === 'ft' && u2 === 'm') res = val / 3.28084;
        if (res === null) return null;
        const fmt = (n) => Number(n.toFixed(2)).toString().replace('.', state.lang === 'en' ? '.' : ',');
        return I18N[state.lang].convAnswer(fmt(val), u1, fmt(res), u2);
      }

      function tryMathCalculation(input) {
        let s = input.toLowerCase().trim();
        const pct = s.match(/(\d+(?:[.,]\d+)?)\s*(?:%|per\s*cento|pour\s*cent|por\s*ciento|percent)\s*(?:di|de|of)\s*(\d+(?:[.,]\d+)?)/i);
        if (pct) {
          const p = parseFloat(pct[1].replace(',', '.'));
          const base = parseFloat(pct[2].replace(',', '.'));
          return I18N[state.lang].calcAnswer(`${p}% × ${base}`, Number(((p / 100) * base).toFixed(4)));
        }
        const sq = s.match(/(?:radice\s*(?:quadrata)?\s*(?:di)?|racine\s*(?:carrée)?\s*(?:de)?|raíz\s*(?:cuadrada)?\s*(?:de)?|sqrt|square\s*root\s*(?:of)?)\s*(\d+(?:[.,]\d+)?)/i);
        if (sq) {
          const n = parseFloat(sq[1].replace(',', '.'));
          return I18N[state.lang].calcAnswer(`√${n}`, Number(Math.sqrt(n).toFixed(4)));
        }
        s = s.replace(/^(?:quanto\s+fa|calcola|combien\s+fait|calcule|cuánto\s+es|cuanto\s+es|calcula|calculate|what\s+is)\s+/i, '');
        s = s.replace(/\?/g, '').replace(/,/g, '.');
        s = s.replace(/\b(?:più|piu|plus|más|mas)\b/g, '+')
             .replace(/\b(?:meno|moins|menos|minus)\b/g, '-')
             .replace(/×/g, '*').replace(/÷/g, '/')
             .replace(/\b(?:per|fois|por|times|x)\b/g, '*')
             .replace(/\b(?:diviso|divisé\s+par|dividido\s+por|entre|divided\s+by)\b/g, '/');

        if (!/[+\-*/]/.test(s) || !/\d/.test(s)) return null;
        const cleaned = s.replace(/\s+/g, '');
        const val = safeEvaluateExpression(cleaned);
        if (val !== null) {
          return I18N[state.lang].calcAnswer(cleaned.replace(/\*/g, '×').replace(/\//g, '÷'), Number(val.toFixed(4)));
        }
        return null;
      }

      // ==================== TIMER ====================
      function formatDuration(sec) {
        const h = Math.floor(sec / 3600);
        const m = Math.floor((sec % 3600) / 60);
        const s = sec % 60;
        const p = (n) => String(n).padStart(2, '0');
        return h > 0 ? `${p(h)}:${p(m)}:${p(s)}` : `${p(m)}:${p(s)}`;
      }

      function cancelTimer(announce = false) {
        if (state.timerInterval) clearInterval(state.timerInterval);
        state.timerInterval = null;
        state.timerEnd = null;
        $('timer-pill').classList.add('hidden');
        if (announce) replyAssistant(I18N[state.lang].timerCancelled);
      }

      function startTimer(seconds, label) {
        cancelTimer(false);
        state.timerEnd = Date.now() + seconds * 1000;
        $('timer-pill').classList.remove('hidden');
        const tick = () => {
          const left = Math.max(0, Math.ceil((state.timerEnd - Date.now()) / 1000));
          $('timer-display').textContent = formatDuration(left);
          if (left <= 0) {
            cancelTimer(false);
            playChime();
            replyAssistant(I18N[state.lang].timerDone);
            showToast(I18N[state.lang].timerDone);
          }
        };
        tick();
        state.timerInterval = setInterval(tick, 500);
        replyAssistant(I18N[state.lang].timerSet(label));
      }

      // ==================== CHAT & NOTES ====================
      function renderMsg(role, text, time) {
        const t = I18N[state.lang];
        const row = document.createElement('div');
        row.className = 'msg-row ' + role;
        const bubble = document.createElement('div');
        bubble.className = 'bubble';

        const head = document.createElement('div');
        head.className = 'bubble-head';
        head.innerHTML = `<span class="bubble-author">${role === 'user' ? t.youLabel : 'GHOST'}</span><span class="bubble-time mono">${time}</span>`;
        const body = document.createElement('div');
        body.textContent = text;
        bubble.appendChild(head);
        bubble.appendChild(body);

        if (role === 'assistant') {
          const act = document.createElement('div');
          act.className = 'bubble-actions';
          const b1 = document.createElement('button');
          b1.type = 'button';
          b1.className = 'mini-btn';
          b1.textContent = '🔊 ' + t.replay;
          b1.onclick = () => { unlockAudio(); vibrate(15); speak(text, false); };

          const b2 = document.createElement('button');
          b2.type = 'button';
          b2.className = 'mini-btn';
          b2.textContent = '📋 ' + t.copy;
          b2.onclick = () => copyText(text);

          const b3 = document.createElement('button');
          b3.type = 'button';
          b3.className = 'mini-btn';
          b3.textContent = '📤 ' + t.share;
          b3.onclick = () => shareText(text);

          act.appendChild(b1);
          act.appendChild(b2);
          act.appendChild(b3);
          bubble.appendChild(act);
        }

        row.appendChild(bubble);
        $('chat-feed').appendChild(row);
        $('chat-feed').scrollTop = $('chat-feed').scrollHeight;
      }

      function addMessage(role, text, isWelcome = false) {
        const time = formatTime();
        renderMsg(role, text, time);
        if (role === 'assistant' && !isWelcome) state.lastReply = text;
        state.messages.push({ role, text, time });
        saveState();
      }

      function replyAssistant(text) {
        addMessage('assistant', text);
        if (state.autoSpeak) speak(text, true);
      }

      function renderNotes() {
        const list = $('notes-list');
        $('ui-notes-count').textContent = String(state.notes.length);
        list.innerHTML = '';
        if (!state.notes.length) {
          list.innerHTML = `<div style="font-size:12px;color:#71717A;padding:12px 0;">${I18N[state.lang].notesEmpty}</div>`;
          return;
        }
        state.notes.forEach((n, idx) => {
          const item = document.createElement('div');
          item.className = 'note-item';
          const left = document.createElement('div');
          left.style.minWidth = '0';
          const txt = document.createElement('div');
          txt.className = 'note-text';
          txt.textContent = n.text;
          const meta = document.createElement('div');
          meta.className = 'note-meta mono';
          meta.textContent = n.time;
          left.appendChild(txt);
          left.appendChild(meta);

          const right = document.createElement('div');
          right.style.display = 'flex';
          right.style.gap = '4px';
          right.style.flexShrink = '0';

          const bSpeak = document.createElement('button');
          bSpeak.className = 'mini-btn';
          bSpeak.textContent = '🔊';
          bSpeak.onclick = () => { unlockAudio(); vibrate(15); speak(n.text, false); };

          const bShare = document.createElement('button');
          bShare.className = 'mini-btn';
          bShare.textContent = '📤';
          bShare.onclick = () => shareText(n.text);

          const bDel = document.createElement('button');
          bDel.className = 'mini-btn';
          bDel.textContent = '✕';
          bDel.onclick = () => { state.notes.splice(idx, 1); saveState(); renderNotes(); };

          right.appendChild(bSpeak);
          right.appendChild(bShare);
          right.appendChild(bDel);
          item.appendChild(left);
          item.appendChild(right);
          list.appendChild(item);
        });
      }

      function addNote(text) {
        const clean = text.trim();
        if (!clean) return;
        state.notes.unshift({ text: clean, time: new Date().toLocaleString(I18N[state.lang].locale) });
        saveState();
        renderNotes();
      }

      function exportTextFile(filename, content, mime = 'text/plain;charset=utf-8') {
        const blob = new Blob([content], { type: mime });
        const url = URL.createObjectURL(blob);
        const a = document.createElement('a');
        a.href = url;
        a.download = filename;
        a.rel = 'noopener';
        document.body.appendChild(a);
        a.click();
        document.body.removeChild(a);
        setTimeout(() => URL.revokeObjectURL(url), 10000);
        showToast(I18N[state.lang].exported);
      }

      function exportChat() {
        const t = I18N[state.lang];
        const lines = [`GHOST ANDROID by Emanuele Zavagnin (MIT) — ${t.langName} (${new Date().toLocaleString(t.locale)})\n==================================================\n`];
        state.messages.forEach(m => lines.push(`[${m.time}] ${m.role === 'user' ? t.youLabel.toUpperCase() : 'GHOST'}:\n${m.text}\n`));
        if (state.notes.length) {
          lines.push('\n--- NOTES ---\n');
          state.notes.forEach((n, i) => lines.push(`${i + 1}. [${n.time}] ${n.text}`));
        }
        exportTextFile(`Ghost_Android_${new Date().toISOString().slice(0, 10)}.txt`, lines.join('\n'));
      }

      function updateReaderStats() {
        const txt = $('reader-textarea').value.trim();
        const words = txt ? txt.split(/\s+/).length : 0;
        const chars = txt.length;
        const secs = Math.max(0, Math.round(words / 2.5));
        $('reader-stats').textContent = I18N[state.lang].statsFmt(words, chars, secs);
      }

      // ==================== ANDROID INTENT LAUNCHER ====================
      function setCtrlStatus(msg) {
        $('ctrlStatusText').innerHTML = `${escapeHtml(I18N[state.lang].ctrlStatusLbl)}: <strong>${escapeHtml(msg)}</strong>`;
      }

      function addLog(text) {
        const time = new Date().toTimeString().slice(0, 8);
        state.ctrlLogs.unshift({ text, time });
        if (state.ctrlLogs.length > 14) state.ctrlLogs.pop();
        renderLogs();
      }

      function renderLogs() {
        const ul = $('logList');
        if (!state.ctrlLogs.length) {
          ul.innerHTML = `<li style="color:#71717A;border:none;"><span>${I18N[state.lang].logEmpty}</span><span class="mono">--:--:--</span></li>`;
          return;
        }
        ul.innerHTML = state.ctrlLogs.map(x => `<li><span>${escapeHtml(x.text)}</span><span class="mono" style="color:#71717A;flex-shrink:0;">${escapeHtml(x.time)}</span></li>`).join('');
      }

      function flashEl(id) {
        const el = $(id);
        if (!el) return;
        el.classList.add('flash');
        setTimeout(() => el.classList.remove('flash'), 500);
      }

      function buildAndroidUrl(raw) {
        const v = (raw || '').trim();
        if (!v) return null;
        if (/^[a-zA-Z][a-zA-Z0-9+.-]*:/.test(v)) return v;
        if (/^[a-zA-Z0-9_]+(\.[a-zA-Z0-9_]+)+$/.test(v)) {
          return 'intent:#Intent;action=android.intent.action.MAIN;category=android.intent.category.LAUNCHER;package=' + encodeURIComponent(v) + ';end';
        }
        return 'https://' + v;
      }

      let intentBarTimer = null;
      function showIntentBar(url, label) {
        const t = I18N[state.lang];
        const bars = [
          { wrap: $('assistant-intent-bar'), lbl: $('assistant-intent-label'), lnk: $('assistant-intent-link') },
          { wrap: $('ctrl-intent-bar'), lbl: $('ctrl-intent-label'), lnk: $('ctrl-intent-link') }
        ];
        bars.forEach(b => {
          b.lbl.textContent = t.intentPrompt(label);
          b.lnk.textContent = t.btnOpenNow;
          b.lnk.href = url;
          b.wrap.classList.remove('hidden');
        });
        clearTimeout(intentBarTimer);
        intentBarTimer = setTimeout(() => {
          bars.forEach(b => b.wrap.classList.add('hidden'));
        }, 12000);
      }

      function launchAndroid(raw, label, fromDirectTap = false) {
        const t = I18N[state.lang];
        vibrate(25);
        const url = buildAndroidUrl(raw);
        if (!url) {
          const e = t.androidNoTarget(label);
          setCtrlStatus(e);
          showToast(e);
          return;
        }
        const msg = t.androidLaunchLog(label, raw);
        setCtrlStatus(msg);
        addLog(msg);
        showToast(msg);
        showIntentBar(url, label);
        if (state.ctrlSpeak) speak(label, false);
        try {
          window.location.href = url;
        } catch (e) {}
      }

      function triggerSlot(n, fromDirectTap = false) {
        flashEl('slot-card-' + n);
        const s = state.androidSlots[n] || { name: 'App ' + n, target: '' };
        launchAndroid(s.target, s.name || ('Slot ' + n), fromDirectTap);
      }

      function triggerAction(name, fromDirectTap = false) {
        const t = I18N[state.lang];
        flashEl('act-card-' + name);
        const target = state.androidActions[name] || DEFAULT_ANDROID_ACTIONS[name];
        launchAndroid(target, t.actLabels[name] || name, fromDirectTap);
      }

      // ==================== RENDER GRIDS & UI ====================
      function renderCommandsGrid() {
        const grid = $('commands-grid');
        grid.innerHTML = '';
        I18N[state.lang].commands.forEach(c => {
          const b = document.createElement('button');
          b.type = 'button';
          b.className = 'cmd-btn';
          b.innerHTML = `<div class="cmd-top"><span class="cmd-num mono">${c.num}</span><span class="cmd-key mono">[${c.key}]</span></div><span class="cmd-lbl">${c.label}</span>`;
          b.onclick = () => { unlockAudio(); vibrate(18); executeQuickCommand(c.num); };
          grid.appendChild(b);
        });
      }

      function renderQuickChips() {
        const bar = $('quick-chips');
        bar.innerHTML = '';
        I18N[state.lang].quickChips.forEach(q => {
          const b = document.createElement('button');
          b.type = 'button';
          b.className = 'chip';
          b.textContent = q;
          b.onclick = () => { unlockAudio(); vibrate(15); processAssistantInput(q, true); };
          bar.appendChild(b);
        });
      }

      function renderControlGrids() {
        const t = I18N[state.lang];

        const sg = $('slotsGrid');
        sg.innerHTML = '';
        SLOTS.forEach(n => {
          const card = document.createElement('div');
          card.id = 'slot-card-' + n;
          card.className = 'slot-card';
          card.onclick = () => { unlockAudio(); triggerSlot(n, true); };
          card.innerHTML = `<div class="slot-top"><span class="slot-num">“${n}” (${t.numWords[n]})</span><span class="slot-tag mono">Android ${n}</span></div>`;

          const d = state.androidSlots[n] || { name: '', target: '' };
          const i1 = document.createElement('input');
          i1.className = 'field-input';
          i1.placeholder = 'App ' + n;
          i1.value = d.name || '';
          i1.onclick = (e) => e.stopPropagation();
          i1.oninput = (e) => { state.androidSlots[n].name = e.target.value; saveState(); };

          const i2 = document.createElement('input');
          i2.className = 'field-input mono';
          i2.style.fontSize = '11px';
          i2.placeholder = 'com.package / URL';
          i2.value = d.target || '';
          i2.onclick = (e) => e.stopPropagation();
          i2.oninput = (e) => { state.androidSlots[n].target = e.target.value; saveState(); };

          card.appendChild(i1);
          card.appendChild(i2);
          sg.appendChild(card);
        });

        const ag = $('actionsGrid');
        ag.innerHTML = '';
        ANDROID_ACTIONS_META.forEach(a => {
          const card = document.createElement('div');
          card.id = 'act-card-' + a.id;
          card.className = 'action-card' + (a.danger ? ' danger' : '');
          card.onclick = () => { unlockAudio(); triggerAction(a.id, true); };
          card.innerHTML = `<div class="act-title">“${t.actLabels[a.id]}”</div><div class="act-desc">${t.actDescs[a.id]}</div>`;

          const inp = document.createElement('input');
          inp.className = 'field-input mono';
          inp.style.fontSize = '11px';
          inp.value = state.androidActions[a.id] || '';
          inp.onclick = (e) => e.stopPropagation();
          inp.oninput = (e) => { state.androidActions[a.id] = e.target.value; saveState(); };
          card.appendChild(inp);

          ag.appendChild(card);
        });
      }

      function updateControlChrome() {
        const t = I18N[state.lang];
        $('ui-ctrl-title').textContent = t.ctrlTitleAndroid;
        $('ui-ctrl-sub').textContent = t.ctrlSub;
        $('modeBadge').textContent = t.ctrlBadgeAndroid;
        $('slotsTitle').textContent = t.ctrlSlotsAndroid;
        $('actionsTitle').textContent = t.ctrlActionsAndroid;
        $('ui-log-title').textContent = t.logTitle;
        $('resetAndroidBtn').textContent = t.ctrlResetAndroid;
        $('ui-android-help-summary').textContent = t.androidHelpSummary;
        $('ui-android-help-body').innerHTML = t.androidHelpBody;
        $('ctrlMicLabel').textContent = state.isListeningCtrl ? t.ctrlMicStop : t.ctrlMicStart;
        $('ctrlMicBtn').classList.toggle('active', state.isListeningCtrl);
        renderControlGrids();
        renderLogs();
      }

      function updateTabs() {
        ['assistant', 'control', 'notes'].forEach(tab => {
          $('view-' + tab).classList.toggle('hidden', state.activeTab !== tab);
          $('tab-' + tab).classList.toggle('active', state.activeTab === tab);
        });
      }

      function applyLanguage() {
        const t = I18N[state.lang];
        document.documentElement.lang = state.lang;
        $('ui-host-badge').textContent = isAndroid ? t.badgeAndroid : t.badgeWeb;
        $('hud-locale').textContent = t.locale;
        $('ui-subtitle').textContent = t.subtitle;
        $('ui-protocol-msg').innerHTML = t.protoWarning;
        $('tab-assistant').textContent = t.tabAssistant;
        $('tab-control').textContent = t.tabControl;
        $('tab-notes').textContent = t.tabNotes;
        $('ui-btn-stop').textContent = t.btnStop;
        $('ui-btn-send').textContent = t.btnSend;
        $('ui-hf-label').textContent = t.hfLabel;
        $('ui-hf-sub').textContent = t.hfSub;
        $('ui-wl-label').textContent = t.wlLabel;
        $('ui-wl-sub').textContent = t.wlSub;
        $('ui-cmd-title').textContent = t.cmdTitle;
        $('ui-cmd-hint').textContent = t.cmdHint;
        $('ui-cross-tip').innerHTML = t.crossTip;
        $('chat-input').placeholder = t.inputPlaceholder;

        $('ui-settings-title').textContent = t.settingsTitle;
        $('ui-autospeak-label').textContent = t.autospeakLabel;
        $('ui-autospeak-sub').textContent = t.autospeakSub;
        $('ui-ctrlspeak-label').textContent = t.ctrlspeakLabel;
        $('ui-ctrlspeak-sub').textContent = t.ctrlspeakSub;
        $('ui-haptic-label').textContent = t.hapticLabel;
        $('ui-haptic-sub').textContent = t.hapticSub;
        $('ui-voice-label').textContent = t.voiceLabel;
        $('ui-pace-label').textContent = t.paceLabel;
        $('ui-pitch-label').textContent = t.pitchLabel;
        $('btn-install-pwa').textContent = t.installPwaBtn;
        $('btn-test-voice').textContent = t.testVoiceBtn;
        $('btn-export-json').textContent = '💾 ' + t.exportJsonBtn;
        $('btn-import-json').textContent = '📂 ' + t.importJsonBtn;
        $('json-storage-status').innerHTML = t.jsonStatusAndroid;
        if ($('oss-credit-box')) $('oss-credit-box').innerHTML = t.ossCredit;
        $('btn-clear-chat').textContent = t.clearChatBtn;

        $('ui-notes-title').textContent = t.notesTitle;
        $('note-input').placeholder = t.notePlaceholder;
        $('btn-dictate-note').textContent = state.isDictatingNote ? t.btnDictateStop : t.btnDictateNote;
        $('btn-read-notes').textContent = '🔊 ' + t.btnReadNotes;
        $('btn-share-notes').textContent = '📤 ' + t.btnShareNotes;
        $('btn-export-notes').textContent = '⬇ ' + t.btnExportNotes;
        $('btn-clear-notes').textContent = '🗑 ' + t.btnClearNotes;
        $('ui-studio-title').textContent = t.studioTitle;
        $('reader-textarea').placeholder = t.readerPlaceholder;
        $('btn-load-clip').textContent = '📋 ' + t.btnLoadClip;
        $('btn-read-box').textContent = '🔊 ' + t.btnReadBox;
        $('btn-stop-box').textContent = '⏹ ' + t.btnStop;
        $('btn-clean-box').textContent = '✨ ' + t.btnCleanBox;
        $('btn-share-box').textContent = '📤 ' + t.btnShareBox;
        $('btn-copy-box').textContent = '📄 ' + t.btnCopyBox;
        $('btn-clear-box').textContent = '✕ ' + t.btnClearBox;
        $('ui-cleaner-tip').innerHTML = t.cleanerTip;

        document.querySelectorAll('.lang-btn').forEach(b => b.classList.toggle('active', b.dataset.lang === state.lang));
        document.querySelectorAll('.pace-btn').forEach(b => {
          b.textContent = `${t.paceNames[b.dataset.pace]} (${b.dataset.pace}x)`;
          b.classList.toggle('active', parseFloat(b.dataset.pace) === state.pace);
        });

        $('pace-badge').textContent = state.pace + 'x';
        $('pitch-badge').textContent = state.pitch.toFixed(2);
        $('range-pitch').value = String(state.pitch);
        $('toggle-handsfree').classList.toggle('on', state.handsFree);
        $('toggle-handsfree').setAttribute('aria-checked', String(state.handsFree));
        $('toggle-wakelock').classList.toggle('on', state.wakeLockEnabled);
        $('toggle-wakelock').setAttribute('aria-checked', String(state.wakeLockEnabled));
        $('toggle-autospeak').classList.toggle('on', state.autoSpeak);
        $('toggle-autospeak').setAttribute('aria-checked', String(state.autoSpeak));
        $('toggle-ctrlspeak').classList.toggle('on', state.ctrlSpeak);
        $('toggle-ctrlspeak').setAttribute('aria-checked', String(state.ctrlSpeak));
        $('toggle-haptic').classList.toggle('on', state.haptic);
        $('toggle-haptic').setAttribute('aria-checked', String(state.haptic));

        renderCommandsGrid();
        renderQuickChips();
        renderNotes();
        updateReaderStats();
        populateVoices();
        setOrbState(state.orbState);
        updateControlChrome();
        setCtrlStatus(state.isListeningCtrl ? t.ctrlListening(t.locale) : t.ctrlReady);
      }

      // ==================== VOICE COMMAND PARSER ====================
      const SLOT_MAP = {
        '0':0,'10':0,'zero':0,'zéro':0,'cero':0,'dieci':0,'dix':0,'diez':0,'ten':0,
        '1':1,'uno':1,'una':1,'un':1,'une':1,'one':1,
        '2':2,'due':2,'deux':2,'dos':2,'two':2,
        '3':3,'tre':3,'trois':3,'tres':3,'three':3,
        '4':4,'quattro':4,'quatre':4,'cuatro':4,'four':4,
        '5':5,'cinque':5,'cinq':5,'cinco':5,'five':5,
        '6':6,'sei':6,'six':6,'seis':6,
        '7':7,'sette':7,'sept':7,'siete':7,'seven':7,
        '8':8,'otto':8,'huit':8,'ocho':8,'eight':8,
        '9':9,'nove':9,'neuf':9,'nueve':9,'nine':9
      };

      const CMD_NUM_MAP = Object.assign({}, SLOT_MAP, {
        '10':10,'dieci':10,'dix':10,'diez':10,'ten':10,
        '11':11,'undici':11,'onze':11,'once':11,'eleven':11,
        '12':12,'dodici':12,'douze':12,'doce':12,'twelve':12
      });

      function detectLangSwitch(clean) {
        if (/^(italiano|italian|italien|parla italiano)$/.test(clean)) return 'it';
        if (/^(francese|français|francais|french|francés|parle français)$/.test(clean)) return 'fr';
        if (/^(spagnolo|español|espanol|spanish|espagnol|habla español)$/.test(clean)) return 'es';
        if (/^(inglese|english|anglais|inglés|ingles|speak english)$/.test(clean)) return 'en';
        return null;
      }

      function detectAndroidAction(clean) {
        if (/^(telefono|chiama|chiamata|téléphone|appelle|teléfono|llamar|phone|call)$/.test(clean)) return 'phone';
        if (/^(sms|messaggi|messaggio|messages|mensajes|text message)$/.test(clean)) return 'sms';
        if (/^(email|mail|posta|correo|e-mail)$/.test(clean)) return 'email';
        if (/^(mappe|navigatore|maps|cartes|mapas|gps)$/.test(clean)) return 'maps';
        if (/^(fotocamera|camera|caméra|appareil photo|cámara|foto)$/.test(clean)) return 'camera';
        if (/^(sveglia|orologio|réveil|alarme|alarma|reloj|alarm|clock)$/.test(clean)) return 'alarm';
        if (/^(wifi|wi-fi|impostazioni wifi|rete|réseau)$/.test(clean)) return 'wifi';
        if (/^(impostazioni|impostazioni android|paramètres|réglages|ajustes|configuración|settings)$/.test(clean)) return 'settings';
        return null;
      }

      function detectNamedAndroidSlot(targetStr) {
        const tgt = targetStr.toLowerCase();
        if (/word/.test(tgt)) return 1;
        if (/foto|photos|galleria|galerie/.test(tgt)) return 2;
        if (/keep|note|bloc/.test(tgt)) return 3;
        if (/gmail/.test(tgt)) return 4;
        if (/whatsapp|whats app/.test(tgt)) return 5;
        if (/gemini/.test(tgt)) return 6;
        if (/calendario|calendrier|calendar/.test(tgt)) return 7;
        if (/maps|mappe|cartes|mapas/.test(tgt)) return 8;
        if (/youtube/.test(tgt)) return 9;
        if (/impostazioni|paramètres|ajustes|settings/.test(tgt)) return 0;
        for (const n of SLOTS) {
          const nm = (state.androidSlots[n]?.name || '').toLowerCase().trim();
          if (nm && (tgt === nm || tgt.includes(nm))) return n;
        }
        return null;
      }

      async function runSystemStatus() {
        const t = I18N[state.lang];
        let battStr = '';
        try {
          if (navigator.getBattery) {
            const b = await navigator.getBattery();
            const pct = Math.round(b.level * 100);
            battStr = t.battFmt(pct, b.charging);
          }
        } catch (e) {}
        const timerStr = state.timerEnd
          ? t.timerRemaining(formatDuration(Math.max(0, Math.ceil((state.timerEnd - Date.now()) / 1000))))
          : t.timerNone;
        const onlineStr = navigator.onLine ? t.onlineYes : t.onlineNo;
        replyAssistant(t.sysAndroidReply(battStr, state.notes.length, timerStr, t.langName, onlineStr));
      }

      async function executeQuickCommand(num) {
        const t = I18N[state.lang];
        switch (num) {
          case 1: toggleMicAI(); break;
          case 2:
            if (!state.lastReply) replyAssistant(t.noLastReply);
            else speak(state.lastReply, false);
            break;
          case 3: stopSpeaking(); break;
          case 4:
            stopSpeaking();
            state.messages = [];
            state.lastReply = '';
            saveState();
            $('chat-feed').innerHTML = '';
            addMessage('assistant', t.welcomeMsg, true);
            showToast(t.chatCleared);
            break;
          case 5: {
            const next = LANG_ORDER[(LANG_ORDER.indexOf(state.lang) + 1) % LANG_ORDER.length];
            switchLanguage(next, true);
            break;
          }
          case 6: {
            const now = new Date();
            const time = now.toLocaleTimeString(t.locale, { hour: '2-digit', minute: '2-digit' });
            const date = now.toLocaleDateString(t.locale, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
            replyAssistant(t.timeAnswer(time, date));
            break;
          }
          case 7: {
            const clip = await readClipboardText();
            if (!clip.trim()) replyAssistant(t.clipEmpty);
            else {
              $('reader-textarea').value = clip;
              updateReaderStats();
              replyAssistant(cleanMarkdownText(clip));
            }
            break;
          }
          case 8: await runSystemStatus(); break;
          case 9: {
            const nextP = PACE_ORDER[(PACE_ORDER.indexOf(state.pace) + 1) % PACE_ORDER.length];
            state.pace = nextP;
            saveState();
            applyLanguage();
            const msg = t.paceChanged(t.paceNames[String(nextP)], nextP);
            showToast(msg);
            if (state.autoSpeak) speak(msg, false);
            break;
          }
          case 10:
            if (!state.lastReply) showToast(t.noLastReply);
            else copyText(state.lastReply);
            break;
          case 11: exportChat(); break;
          case 12: replyAssistant(t.helpSpeech); break;
        }
      }

      async function processAssistantInput(raw, fromDirectTap = false) {
        const text = raw.trim();
        if (!text) return;
        const clean = text.toLowerCase().replace(/[.,!?;:]/g, '').trim();
        const t = I18N[state.lang];

        const langSw = detectLangSwitch(clean);
        if (langSw) { switchLanguage(langSw, true); return; }

        if (/^(controllo|controllo android|contrôle|control|android control)$/.test(clean)) { setTab('control'); return; }
        if (/^(note|notes|notas|utilità|studio word|outils|tools)$/.test(clean)) { setTab('notes'); return; }

        const openSlot = clean.match(/^(?:apri|ouvre|abre|open|slot)\s+(\S+)$/);
        if (openSlot && Object.prototype.hasOwnProperty.call(SLOT_MAP, openSlot[1])) {
          triggerSlot(SLOT_MAP[openSlot[1]], fromDirectTap);
          return;
        }

        const openApp = clean.match(/^(?:apri|avvia|ouvre|lance|abre|open|launch)\s+(.+)$/);
        if (openApp) {
          const actFromOpen = detectAndroidAction(openApp[1]);
          if (actFromOpen) { triggerAction(actFromOpen, fromDirectTap); return; }
          const slotIdx = detectNamedAndroidSlot(openApp[1]);
          if (slotIdx !== null) { triggerSlot(slotIdx, fromDirectTap); return; }
        }

        const directAct = detectAndroidAction(clean);
        if (directAct) { triggerAction(directAct, fromDirectTap); return; }

        if (CMD_NUM_MAP[clean] && clean !== '0') { executeQuickCommand(CMD_NUM_MAP[clean]); return; }
        const cmdPref = clean.match(/^(?:comando|numero|commande|numéro|command|number)\s+(\S+)$/);
        if (cmdPref && CMD_NUM_MAP[cmdPref[1]] && cmdPref[1] !== '0') {
          executeQuickCommand(CMD_NUM_MAP[cmdPref[1]]);
          return;
        }

        if (/^(ripeti|répète|répéter|repite|repeat)$/.test(clean)) { executeQuickCommand(2); return; }
        if (/^(silenzio|ferma|stop|basta|silence|silencio)$/.test(clean)) { executeQuickCommand(3); return; }
        if (/^(nuova chat|nouveau chat|nuevo chat|new chat)$/.test(clean)) { executeQuickCommand(4); return; }
        if (/^(cambia lingua|changer de langue|cambiar idioma|change language)$/.test(clean)) { executeQuickCommand(5); return; }
        if (/^(copia|copia ultima risposta|copier|copiar|copy)$/.test(clean)) { executeQuickCommand(10); return; }
        if (/^(esporta|esporta chat|exporter|exportar|export)$/.test(clean)) { executeQuickCommand(11); return; }
        if (/^(guida|guida comandi|guide|guía|help|aiuto)$/.test(clean)) { executeQuickCommand(12); return; }

        addMessage('user', text);

        if (/(?:che\s+ore|che\s+ora|ora\s+esatta|che\s+giorno|data\s+di\s+oggi|quelle\s+heure|quel\s+jour|qué\s+hora|que\s+hora|what\s+time|what\s+day|today'?s\s+date)/i.test(clean)) {
          const now = new Date();
          const time = now.toLocaleTimeString(t.locale, { hour: '2-digit', minute: '2-digit' });
          const date = now.toLocaleDateString(t.locale, { weekday: 'long', day: 'numeric', month: 'long', year: 'numeric' });
          replyAssistant(t.timeAnswer(time, date));
          return;
        }

        if (/(?:stato\s+sistema|stato\s+telefono|stato\s+dispositivo|batteria|batterie|batería|bateria|battery|system\s+status)/i.test(clean)) {
          await runSystemStatus();
          return;
        }

        if (/(?:pulisci\s+appunti|pulisci\s+testo|nettoie\s+presse|limpia\s+portapapeles|clean\s+clipboard|clean\s+text)/i.test(clean)) {
          const clip = (await readClipboardText()) || $('reader-textarea').value;
          if (!clip.trim()) { replyAssistant(t.clipEmpty); return; }
          const cleaned = cleanMarkdownText(clip);
          $('reader-textarea').value = cleaned;
          updateReaderStats();
          await copyText(cleaned);
          replyAssistant(t.clipCleaned);
          return;
        }

        if (/(?:leggi\s+appunti|leggi\s+testo|lire\s+presse|leer\s+portapapeles|read\s+clipboard|read\s+text)/i.test(clean)) {
          const clip = (await readClipboardText()) || $('reader-textarea').value;
          if (!clip.trim()) replyAssistant(t.clipEmpty);
          else {
            $('reader-textarea').value = clip;
            updateReaderStats();
            replyAssistant(cleanMarkdownText(clip));
          }
          return;
        }

        if (/(?:ferma\s+timer|annulla\s+timer|stop\s+timer|arrête\s+minuteur|cancel\s+timer|cancela\s+temporizador)/i.test(clean)) {
          cancelTimer(true);
          return;
        }
        if (/(?:quanto\s+manca|stato\s+timer|temps\s+restant|time\s+left)/i.test(clean)) {
          if (!state.timerEnd) replyAssistant(t.timerNone);
          else replyAssistant(t.timerRemaining(formatDuration(Math.max(0, Math.ceil((state.timerEnd - Date.now()) / 1000)))));
          return;
        }
        const TIMER_WORDS = {
          uno:1,un:1,una:1,one:1, due:2,deux:2,dos:2,two:2, tre:3,trois:3,tres:3,three:3,
          quattro:4,quatre:4,cuatro:4,four:4, cinque:5,cinq:5,cinco:5,five:5,
          sei:6,six:6,seis:6, sette:7,sept:7,siete:7,seven:7, otto:8,huit:8,ocho:8,eight:8,
          nove:9,neuf:9,nueve:9,nine:9, dieci:10,dix:10,diez:10,ten:10,
          quindici:15,quinze:15,quince:15,fifteen:15, venti:20,vingt:20,veinte:20,twenty:20,
          trenta:30,trente:30,treinta:30,thirty:30
        };
        const tMatch = clean.match(/(?:imposta\s+(?:un\s+)?|metti\s+(?:un\s+)?)?(?:timer|minuteur|temporizador)\s+(?:di\s+|de\s+|for\s+|per\s+|da\s+)?(\d+|[a-zà-ù]+)\s*(secondi|secondo|sec|s|secondes|segundos|seconds|minuti|minuto|min|m|minutes|minutos|ore|ora|h|heures|horas|hours)/i);
        if (tMatch) {
          const rawQty = tMatch[1].toLowerCase();
          const qty = /^\d+$/.test(rawQty) ? parseInt(rawQty, 10) : (TIMER_WORDS[rawQty] || 0);
          const unit = tMatch[2].toLowerCase();
          let mult = 60;
          if (/^s/.test(unit)) mult = 1;
          else if (/^(o|h)/.test(unit)) mult = 3600;
          if (qty > 0) { startTimer(qty * mult, `${qty} ${unit}`); return; }
        }

        const noteAdd = text.match(/^(?:nota|prendi\s+nota|scrivi\s+nota|aggiungi\s+nota|note|ajoute\s+note|añade\s+nota|add\s+note)\s*[:,-]?\s*(.+)$/i);
        if (noteAdd && noteAdd[1].trim()) {
          addNote(noteAdd[1].trim());
          replyAssistant(t.noteSaved(noteAdd[1].trim()));
          return;
        }
        if (/(?:leggi\s+(?:le\s+)?note|mostra\s+note|lire\s+(?:les\s+)?notes|leer\s+notas|read\s+notes)/i.test(clean)) {
          if (!state.notes.length) replyAssistant(t.notesEmpty);
          else replyAssistant(t.notesHeader(state.notes.length) + '\n' + state.notes.map((n, i) => `${i + 1}. ${n.text}`).join('\n'));
          return;
        }
        if (/(?:cancella\s+(?:le\s+)?note|efface\s+notes|borra\s+notas|clear\s+notes)/i.test(clean)) {
          state.notes = [];
          saveState();
          renderNotes();
          replyAssistant(t.notesCleared);
          return;
        }

        const ytMatch = text.match(/^(?:youtube|cerca\s+su\s+youtube|cherche\s+sur\s+youtube|busca\s+en\s+youtube|search\s+youtube)\s+(.+)$/i);
        if (ytMatch) {
          const q = ytMatch[1].trim();
          window.open('https://www.youtube.com/results?search_query=' + encodeURIComponent(q), '_blank', 'noopener');
          replyAssistant(t.searchOpened('YouTube', q));
          return;
        }
        const wikiMatch = text.match(/^(?:wikipedia|wiki)\s+(.+)$/i);
        if (wikiMatch) {
          const q = wikiMatch[1].trim();
          window.open(`https://${state.lang}.wikipedia.org/wiki/Special:Search?search=${encodeURIComponent(q)}`, '_blank', 'noopener');
          replyAssistant(t.searchOpened('Wikipedia', q));
          return;
        }
        const searchMatch = text.match(/^(?:cerca|cerca\s+su\s+google|google|cherche|busca|search)\s+(.+)$/i);
        if (searchMatch) {
          const q = searchMatch[1].trim();
          window.open('https://www.google.com/search?q=' + encodeURIComponent(q), '_blank', 'noopener');
          replyAssistant(t.searchOpened('Google', q));
          return;
        }

        const conv = tryUnitConversion(text);
        if (conv) { replyAssistant(conv); return; }

        const calc = tryMathCalculation(text);
        if (calc) { replyAssistant(calc); return; }

        if (/^(ciao|salve|buongiorno|buonasera|bonjour|salut|hola|hello|hi|hey)\b/.test(clean)) {
          replyAssistant(t.greetingReply);
          return;
        }
        if (/^(grazie|merci|gracias|thanks|thank you)\b/.test(clean)) {
          replyAssistant(t.thanksReply);
          return;
        }

        replyAssistant(t.fallbackReply(text));
      }

      // ==================== SPEECH RECOGNITION (OPTIMIZED FOR ANDROID CHROME) ====================
      const SpeechRec = window.SpeechRecognition || window.webkitSpeechRecognition;
      let aiRec = null;
      let ctrlRec = null;
      let noteRec = null;
      let lastCtrlTime = 0;

      function showMicAlert(targetId, htmlMsg) {
        const el = $(targetId);
        if (!el) return;
        if (!htmlMsg) { el.classList.add('hidden'); el.innerHTML = ''; return; }
        el.innerHTML = htmlMsg;
        el.classList.remove('hidden');
      }

      function handleMicError(errCode, alertId) {
        const t = I18N[state.lang];
        if (errCode === 'not-allowed' || errCode === 'service-not-allowed') showMicAlert(alertId, t.micErrNotAllowed);
        else if (errCode === 'audio-capture') showMicAlert(alertId, t.micErrNoDevice);
        else if (errCode === 'no-speech') showToast(t.micErrNoSpeech);
        else if (errCode === 'network') showToast(t.micErrNetwork);
      }

      function stopListeningAI() {
        if (aiRec && state.isListeningAI) {
          try { aiRec.onend = null; aiRec.stop(); } catch (e) {}
        }
        state.isListeningAI = false;
        if (state.orbState === 'listening') setOrbState('idle');
      }

      function stopListeningCtrl() {
        state.isListeningCtrl = false;
        if (ctrlRec) {
          try { ctrlRec.onend = null; ctrlRec.stop(); } catch (e) {}
        }
        $('ctrlMicBtn').classList.remove('active');
        $('ctrlMicLabel').textContent = I18N[state.lang].ctrlMicStart;
      }

      function stopDictatingNote() {
        state.isDictatingNote = false;
        if (noteRec) {
          try { noteRec.onend = null; noteRec.stop(); } catch (e) {}
        }
        $('btn-dictate-note').textContent = I18N[state.lang].btnDictateNote;
        $('btn-dictate-note').classList.remove('active-rec');
      }

      function stopAllMics() {
        stopListeningAI();
        stopListeningCtrl();
        stopDictatingNote();
      }

      function startListeningAI(silent = false) {
        unlockAudio();
        vibrate(25);
        stopListeningCtrl();
        stopDictatingNote();
        stopSpeaking();
        showMicAlert('mic-alert', '');

        if (!SpeechRec) {
          if (!silent) showMicAlert('mic-alert', I18N[state.lang].micErrUnsupported);
          return;
        }

        try { if (aiRec) { aiRec.onend = null; aiRec.abort(); } } catch (e) {}
        aiRec = new SpeechRec();
        aiRec.lang = I18N[state.lang].locale;
        aiRec.interimResults = true;
        aiRec.continuous = false;
        aiRec.maxAlternatives = 1;

        let finalTxt = '';
        let interimTxt = '';

        aiRec.onstart = () => {
          state.isListeningAI = true;
          $('interim-text').textContent = '';
          setOrbState('listening');
        };

        aiRec.onresult = (ev) => {
          interimTxt = '';
          let builtFinal = '';
          for (let i = 0; i < ev.results.length; i++) {
            const p = ev.results[i][0].transcript;
            if (ev.results[i].isFinal) builtFinal += p + ' ';
            else interimTxt += p;
          }
          finalTxt = builtFinal;
          $('interim-text').textContent = (finalTxt + interimTxt).trim();
        };

        aiRec.onerror = (ev) => {
          state.isListeningAI = false;
          setOrbState('idle');
          if (!silent && ev.error !== 'aborted') handleMicError(ev.error, 'mic-alert');
        };

        aiRec.onend = () => {
          state.isListeningAI = false;
          const spoken = (finalTxt || interimTxt).trim();
          $('interim-text').textContent = '';
          if (spoken) processAssistantInput(spoken, false);
          else setOrbState('idle');
        };

        try { aiRec.start(); } catch (e) { state.isListeningAI = false; setOrbState('idle'); }
      }

      function toggleMicAI() {
        if (state.isListeningAI) stopListeningAI();
        else startListeningAI(false);
      }

      function parseDirectControl(text) {
        const clean = text.toLowerCase().replace(/[.,!?;:]/g, '').trim();
        if (!clean) return null;
        const lang = detectLangSwitch(clean);
        if (lang) return { type: 'lang', val: lang };
        if (/^(assistente|ghost|assistant|asistente)$/.test(clean)) return { type: 'tab', val: 'assistant' };
        if (/^(note|notes|notas)$/.test(clean)) return { type: 'tab', val: 'notes' };
        const act = detectAndroidAction(clean);
        if (act) return { type: 'action', val: act };
        const namedSlot = detectNamedAndroidSlot(clean);
        if (namedSlot !== null) return { type: 'slot', val: namedSlot };
        for (const tok of clean.split(/\s+/)) {
          if (Object.prototype.hasOwnProperty.call(SLOT_MAP, tok)) return { type: 'slot', val: SLOT_MAP[tok] };
        }
        return null;
      }

      function startListeningCtrl() {
        unlockAudio();
        vibrate(25);
        stopListeningAI();
        stopDictatingNote();
        stopSpeaking();
        showMicAlert('ctrl-mic-alert', '');

        if (!SpeechRec) {
          showMicAlert('ctrl-mic-alert', I18N[state.lang].micErrUnsupported);
          return;
        }

        try { if (ctrlRec) { ctrlRec.onend = null; ctrlRec.abort(); } } catch (e) {}
        ctrlRec = new SpeechRec();
        ctrlRec.continuous = !isMobile;
        ctrlRec.interimResults = true;
        ctrlRec.lang = I18N[state.lang].locale;
        state.isListeningCtrl = true;

        ctrlRec.onstart = () => {
          $('ctrlMicBtn').classList.add('active');
          $('ctrlMicLabel').textContent = I18N[state.lang].ctrlMicStop;
          setCtrlStatus(I18N[state.lang].ctrlListening(I18N[state.lang].locale));
        };

        ctrlRec.onresult = (ev) => {
          let latest = '';
          for (let i = ev.resultIndex; i < ev.results.length; i++) latest += ev.results[i][0].transcript + ' ';
          latest = latest.trim();
          if (!latest) return;
          setCtrlStatus(I18N[state.lang].ctrlHeard(latest));
          const cmd = parseDirectControl(latest);
          if (cmd) {
            const now = Date.now();
            if (now - lastCtrlTime > 1200) {
              lastCtrlTime = now;
              if (cmd.type === 'slot') triggerSlot(cmd.val, false);
              else if (cmd.type === 'action') triggerAction(cmd.val, false);
              else if (cmd.type === 'lang') switchLanguage(cmd.val, false);
              else if (cmd.type === 'tab') { setTab(cmd.val); return; }
              try { ctrlRec.stop(); } catch (e) {}
            }
          }
        };

        ctrlRec.onerror = (ev) => {
          if (ev.error === 'not-allowed' || ev.error === 'service-not-allowed' || ev.error === 'audio-capture') {
            stopListeningCtrl();
            handleMicError(ev.error, 'ctrl-mic-alert');
          }
        };

        ctrlRec.onend = () => {
          if (state.isListeningCtrl && state.activeTab === 'control' && document.visibilityState === 'visible') {
            setTimeout(() => {
              if (state.isListeningCtrl && state.activeTab === 'control') {
                try { ctrlRec.lang = I18N[state.lang].locale; ctrlRec.start(); } catch (e) {}
              }
            }, isAndroid ? 420 : 280);
          } else {
            stopListeningCtrl();
            setCtrlStatus(I18N[state.lang].ctrlMicOff);
          }
        };

        try { ctrlRec.start(); } catch (e) { stopListeningCtrl(); }
      }

      function toggleDictateNote() {
        unlockAudio();
        vibrate(20);
        if (state.isDictatingNote) { stopDictatingNote(); return; }
        stopListeningAI();
        stopListeningCtrl();
        stopSpeaking();

        if (!SpeechRec) { showToast(I18N[state.lang].micErrUnsupported.replace(/<[^>]+>/g, '')); return; }

        try { if (noteRec) { noteRec.onend = null; noteRec.abort(); } } catch (e) {}
        noteRec = new SpeechRec();
        noteRec.lang = I18N[state.lang].locale;
        noteRec.interimResults = true;
        noteRec.continuous = false;

        let finalTxt = '';
        let interimTxt = '';

        noteRec.onstart = () => {
          state.isDictatingNote = true;
          $('btn-dictate-note').textContent = I18N[state.lang].btnDictateStop;
          $('btn-dictate-note').classList.add('active-rec');
          showToast(I18N[state.lang].statusDictating);
        };

        noteRec.onresult = (ev) => {
          interimTxt = '';
          let builtFinal = '';
          for (let i = 0; i < ev.results.length; i++) {
            const p = ev.results[i][0].transcript;
            if (ev.results[i].isFinal) builtFinal += p + ' ';
            else interimTxt += p;
          }
          finalTxt = builtFinal;
          $('note-input').value = (finalTxt + interimTxt).trim();
        };

        noteRec.onerror = () => stopDictatingNote();

        noteRec.onend = () => {
          const spoken = (finalTxt || interimTxt).trim();
          stopDictatingNote();
          if (spoken) {
            addNote(spoken);
            $('note-input').value = '';
            showToast(I18N[state.lang].noteSaved(spoken));
          }
        };

        try { noteRec.start(); } catch (e) { stopDictatingNote(); }
      }

      function setTab(tab) {
        vibrate(14);
        stopAllMics();
        state.activeTab = tab;
        saveState();
        updateTabs();
      }

      function switchLanguage(lang, announce = false) {
        if (!I18N[lang]) return;
        vibrate(14);
        state.lang = lang;
        saveState();
        applyLanguage();
        showToast(I18N[lang].langChanged);
        if (state.isListeningCtrl && ctrlRec) { try { ctrlRec.stop(); } catch (e) {} }
        if (announce && state.autoSpeak) speak(I18N[lang].langChanged, false);
      }

      // ==================== EVENTS ====================
      $('btn-close-proto').onclick = () => $('protocol-banner').classList.add('hidden');
      $('tab-assistant').onclick = () => setTab('assistant');
      $('tab-control').onclick = () => setTab('control');
      $('tab-notes').onclick = () => setTab('notes');

      $('btn-mic-orb').onclick = toggleMicAI;
      $('btn-mic-toggle').onclick = toggleMicAI;
      $('btn-stop-audio').onclick = () => { unlockAudio(); vibrate(15); stopSpeaking(); };
      $('btn-cancel-timer').onclick = () => cancelTimer(true);

      $('toggle-handsfree').onclick = () => {
        unlockAudio();
        vibrate(15);
        state.handsFree = !state.handsFree;
        saveState();
        $('toggle-handsfree').classList.toggle('on', state.handsFree);
        $('toggle-handsfree').setAttribute('aria-checked', String(state.handsFree));
      };

      $('toggle-wakelock').onclick = async () => {
        vibrate(15);
        if (!('wakeLock' in navigator)) {
          showToast(I18N[state.lang].wlUnsupported);
          return;
        }
        state.wakeLockEnabled = !state.wakeLockEnabled;
        if (state.wakeLockEnabled) {
          const ok = await requestWakeLock();
          if (!ok) state.wakeLockEnabled = false;
        } else {
          await releaseWakeLock();
        }
        saveState();
        $('toggle-wakelock').classList.toggle('on', state.wakeLockEnabled);
        $('toggle-wakelock').setAttribute('aria-checked', String(state.wakeLockEnabled));
      };

      $('chat-form').onsubmit = (e) => {
        e.preventDefault();
        unlockAudio();
        const v = $('chat-input').value.trim();
        if (!v) return;
        $('chat-input').value = '';
        processAssistantInput(v, true);
      };

      document.querySelectorAll('.lang-btn').forEach(b => {
        b.onclick = () => { unlockAudio(); switchLanguage(b.dataset.lang, false); };
      });

      $('ctrlMicBtn').onclick = () => state.isListeningCtrl ? stopListeningCtrl() : startListeningCtrl();
      $('resetAndroidBtn').onclick = () => {
        vibrate(20);
        state.androidSlots = JSON.parse(JSON.stringify(DEFAULT_ANDROID_SLOTS));
        state.androidActions = Object.assign({}, DEFAULT_ANDROID_ACTIONS);
        saveState();
        updateControlChrome();
        showToast(I18N[state.lang].androidResetDone);
      };

      $('btn-dictate-note').onclick = toggleDictateNote;
      $('btn-add-note').onclick = () => {
        const v = $('note-input').value.trim();
        if (!v) return;
        vibrate(15);
        addNote(v);
        $('note-input').value = '';
        showToast(I18N[state.lang].noteSaved(v));
      };
      $('note-input').onkeydown = (e) => { if (e.key === 'Enter') $('btn-add-note').click(); };
      $('btn-read-notes').onclick = () => {
        unlockAudio();
        if (!state.notes.length) { showToast(I18N[state.lang].notesEmpty); return; }
        speak(state.notes.map((n, i) => `${i + 1}. ${n.text}`).join('. '), false);
      };
      $('btn-share-notes').onclick = () => {
        if (!state.notes.length) { showToast(I18N[state.lang].notesEmpty); return; }
        shareText(state.notes.map((n, i) => `${i + 1}. ${n.text}`).join('\n'), 'Ghost Note');
      };
      $('btn-export-notes').onclick = () => {
        if (!state.notes.length) { showToast(I18N[state.lang].notesEmpty); return; }
        exportTextFile(`Ghost_Android_Note_${new Date().toISOString().slice(0, 10)}.txt`,
          state.notes.map((n, i) => `${i + 1}. [${n.time}] ${n.text}`).join('\n'));
      };
      $('btn-clear-notes').onclick = () => {
        state.notes = [];
        saveState();
        renderNotes();
        showToast(I18N[state.lang].notesCleared);
      };

      $('reader-textarea').oninput = updateReaderStats;
      $('btn-load-clip').onclick = async () => {
        const c = await readClipboardText();
        if (!c.trim()) { showToast(I18N[state.lang].clipEmpty); return; }
        $('reader-textarea').value = c;
        updateReaderStats();
      };
      $('btn-read-box').onclick = () => { unlockAudio(); const v = $('reader-textarea').value.trim(); if (v) speak(v, false); };
      $('btn-stop-box').onclick = stopSpeaking;
      $('btn-clean-box').onclick = async () => {
        const v = $('reader-textarea').value;
        if (!v.trim()) return;
        const cleaned = cleanMarkdownText(v);
        $('reader-textarea').value = cleaned;
        updateReaderStats();
        await copyText(cleaned);
        showToast(I18N[state.lang].clipCleaned);
      };
      $('btn-share-box').onclick = () => { const v = $('reader-textarea').value.trim(); if (v) shareText(v, 'Ghost Studio Word'); };
      $('btn-copy-box').onclick = () => { const v = $('reader-textarea').value; if (v.trim()) copyText(v); };
      $('btn-clear-box').onclick = () => { $('reader-textarea').value = ''; updateReaderStats(); };

      $('btn-settings').onclick = () => { unlockAudio(); vibrate(14); populateVoices(); $('settings-modal').classList.remove('hidden'); };
      $('btn-close-settings').onclick = () => $('settings-modal').classList.add('hidden');
      $('settings-modal').onclick = (e) => { if (e.target === $('settings-modal')) $('settings-modal').classList.add('hidden'); };
      $('toggle-autospeak').onclick = () => {
        state.autoSpeak = !state.autoSpeak;
        saveState();
        $('toggle-autospeak').classList.toggle('on', state.autoSpeak);
        $('toggle-autospeak').setAttribute('aria-checked', String(state.autoSpeak));
      };
      $('toggle-ctrlspeak').onclick = () => {
        state.ctrlSpeak = !state.ctrlSpeak;
        saveState();
        $('toggle-ctrlspeak').classList.toggle('on', state.ctrlSpeak);
        $('toggle-ctrlspeak').setAttribute('aria-checked', String(state.ctrlSpeak));
      };
      $('toggle-haptic').onclick = () => {
        state.haptic = !state.haptic;
        saveState();
        $('toggle-haptic').classList.toggle('on', state.haptic);
        $('toggle-haptic').setAttribute('aria-checked', String(state.haptic));
        if (state.haptic) vibrate(20);
      };
      $('select-voice').onchange = (e) => { state.voiceURI = e.target.value; saveState(); };
      document.querySelectorAll('.pace-btn').forEach(b => {
        b.onclick = () => { state.pace = parseFloat(b.dataset.pace); saveState(); applyLanguage(); };
      });
      $('range-pitch').oninput = (e) => {
        state.pitch = parseFloat(e.target.value);
        $('pitch-badge').textContent = state.pitch.toFixed(2);
        saveState();
      };
      $('btn-install-pwa').onclick = async () => {
        if (!deferredInstallPrompt) return;
        deferredInstallPrompt.prompt();
        try { await deferredInstallPrompt.userChoice; } catch (e) {}
        deferredInstallPrompt = null;
        $('btn-install-pwa').classList.add('hidden');
      };
      $('btn-test-voice').onclick = () => { unlockAudio(); speak(I18N[state.lang].testVoicePhrase, false); };
      $('btn-export-json').onclick = () => {
        exportTextFile(
          `ghost_android_data_${new Date().toISOString().slice(0, 10)}.json`,
          JSON.stringify(serializeState(), null, 2),
          'application/json;charset=utf-8'
        );
      };
      $('btn-import-json').onclick = () => { $('input-import-json').click(); };
      $('input-import-json').onchange = (e) => {
        const file = e.target.files && e.target.files[0];
        e.target.value = '';
        if (!file) return;
        const reader = new FileReader();
        reader.onload = () => {
          try {
            const parsed = JSON.parse(String(reader.result || ''));
            if (!applyStateObject(parsed)) throw new Error('invalid');
            saveState();
            updateTabs();
            applyLanguage();
            renderChatHistory();
            showToast(I18N[state.lang].jsonImported);
          } catch (err) {
            showToast(I18N[state.lang].jsonImportErr);
          }
        };
        reader.readAsText(file, 'UTF-8');
      };
      $('btn-clear-chat').onclick = () => executeQuickCommand(4);

      window.addEventListener('keydown', (e) => {
        if (e.key === 'Escape' && !$('settings-modal').classList.contains('hidden')) {
          $('settings-modal').classList.add('hidden');
          return;
        }
        const tag = document.activeElement?.tagName;
        if (tag === 'INPUT' || tag === 'TEXTAREA' || tag === 'SELECT') return;
        if (e.code === 'Space' && state.activeTab === 'assistant') {
          e.preventDefault();
          toggleMicAI();
          return;
        }
        if (state.activeTab === 'assistant') {
          const map = { '1':1,'2':2,'3':3,'4':4,'5':5,'6':6,'7':7,'8':8,'9':9,'0':10,'-':11,'=':12 };
          if (map[e.key]) { e.preventDefault(); unlockAudio(); executeQuickCommand(map[e.key]); }
        } else if (state.activeTab === 'control' && /^[0-9]$/.test(e.key)) {
          e.preventDefault();
          unlockAudio();
          triggerSlot(parseInt(e.key, 10), true);
        }
      });

      if ('speechSynthesis' in window) window.speechSynthesis.onvoiceschanged = populateVoices;

      function renderChatHistory() {
        $('chat-feed').innerHTML = '';
        state.lastReply = '';
        if (state.messages.length) {
          state.messages.forEach(m => renderMsg(m.role, m.text, m.time));
          const last = [...state.messages].reverse().find(m => m.role === 'assistant');
          if (last) state.lastReply = last.text;
        } else {
          const time = formatTime();
          const msg = I18N[state.lang].welcomeMsg;
          renderMsg('assistant', msg, time);
          state.messages = [{ role: 'assistant', text: msg, time }];
        }
      }

      loadState();
      updateTabs();
      applyLanguage();
      renderChatHistory();
      if (isLocalFile) {
        $('protocol-banner').classList.remove('hidden');
      }
      if (state.wakeLockEnabled) {
        requestWakeLock();
      }
    })();
  </script>
</body>
</html>
'@

$embeddedIndexHtml = @'
<!DOCTYPE html>
<html lang="fr">
<head>
  <meta charset="UTF-8" />
  <meta name="viewport" content="width=device-width, initial-scale=1.0, viewport-fit=cover" />
  <meta name="theme-color" content="#09090B" />
  <meta name="description" content="Ghost Open Source (MIT) — Local Voice Assistant & Device Controller for Windows, iOS, and Android. Zero API keys." />
  <link rel="manifest" href="manifest.json" />
  <link rel="icon" type="image/svg+xml" href="ghost-icon.svg" />
  <title>Ghost — Un regalo da Emanuele Zavagnin (Windows · Android · iOS)</title>
  <style>
    :root {
      --bg: #09090B;
      --card: #121216;
      --card-hover: #18181E;
      --white: #FFFFFF;
      --muted: #A1A1AA;
      --border: #27272F;
      --red: #CC1D24;
      --red-bright: #E1252C;
      --red-dark: #9E141A;
    }
    * { box-sizing: border-box; margin: 0; padding: 0; }
    body {
      min-height: 100dvh;
      background: var(--bg);
      color: var(--white);
      font-family: -apple-system, BlinkMacSystemFont, "Segoe UI", Roboto, Helvetica, Arial, sans-serif;
      display: flex;
      flex-direction: column;
      -webkit-font-smoothing: antialiased;
    }
    .top-stripe {
      height: 4px;
      background: linear-gradient(90deg, #09090B 0%, var(--red) 45%, var(--red-bright) 55%, #09090B 100%);
    }
    header {
      max-width: 1060px;
      width: 100%;
      margin: 0 auto;
      padding: 20px 20px 10px;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      justify-content: space-between;
      gap: 14px;
    }
    .brand { display: flex; align-items: center; gap: 12px; }
    .logo {
      width: 46px; height: 46px; border-radius: 13px;
      background: #141418; border: 2px solid var(--red);
      display: flex; align-items: center; justify-content: center;
      font-weight: 900; font-size: 22px; position: relative;
      box-shadow: 0 0 22px rgba(204, 29, 36, 0.25);
    }
    .logo::after {
      content: ""; position: absolute; bottom: 5px; right: 5px;
      width: 8px; height: 8px; border-radius: 50%; background: var(--red-bright);
    }
    .brand h1 { font-size: 20px; font-weight: 900; letter-spacing: -0.02em; }
    .brand p { font-size: 12px; color: var(--muted); }
    .lang-group {
      display: inline-flex; gap: 4px; background: var(--card);
      border: 1px solid var(--border); padding: 4px; border-radius: 10px;
    }
    .lang-btn {
      border: none; background: transparent; color: var(--muted);
      padding: 6px 10px; border-radius: 7px; font-size: 12px; font-weight: 800; cursor: pointer;
    }
    .lang-btn.active { background: var(--red); color: var(--white); }
    main {
      max-width: 1060px;
      width: 100%;
      margin: 0 auto;
      padding: 24px 20px 44px;
      flex: 1;
    }
    .hero {
      border: 1.5px solid var(--red);
      background: linear-gradient(180deg, #14141A 0%, #0D0D11 100%);
      border-radius: 20px;
      padding: 28px 24px;
      margin-bottom: 24px;
    }
    .pills { display: flex; flex-wrap: wrap; gap: 8px; margin-bottom: 14px; }
    .pill {
      font-size: 11px; font-weight: 800; padding: 4px 10px;
      border-radius: 999px; border: 1px solid var(--border); background: #1A1A22;
    }
    .pill.red { border-color: var(--red); background: rgba(204, 29, 36, 0.16); color: #FCA5A5; }
    .hero h2 { font-size: clamp(24px, 4vw, 34px); font-weight: 900; letter-spacing: -0.03em; margin-bottom: 10px; }
    .hero p { font-size: 15px; color: #D4D4D8; line-height: 1.6; max-width: 760px; }
    .detect-bar {
      margin-top: 18px;
      display: flex;
      flex-wrap: wrap;
      align-items: center;
      gap: 12px;
    }
    .btn-primary {
      display: inline-flex; align-items: center; justify-content: center; gap: 8px;
      padding: 12px 20px; border-radius: 12px;
      background: var(--red); color: var(--white);
      text-decoration: none; font-weight: 800; font-size: 14px;
      border: 1.5px solid var(--red-bright);
      transition: transform 0.14s ease, background 0.14s ease;
    }
    .btn-primary:hover { background: var(--red-dark); transform: translateY(-1px); }
    .btn-ghost {
      display: inline-flex; align-items: center; justify-content: center; gap: 8px;
      padding: 12px 18px; border-radius: 12px;
      background: transparent; color: var(--white);
      text-decoration: none; font-weight: 700; font-size: 14px;
      border: 1.5px solid var(--border);
    }
    .btn-ghost:hover { border-color: var(--white); }
    button.btn-ghost { font-family: inherit; cursor: pointer; }
    .gift-toast {
      position: fixed; bottom: 24px; left: 50%; transform: translateX(-50%);
      background: #141418; color: #FFFFFF; border: 1.5px solid var(--red-bright);
      padding: 10px 18px; border-radius: 12px; font-size: 13px; font-weight: 800;
      box-shadow: 0 12px 32px rgba(0,0,0,0.45); z-index: 99; display: none;
    }
    .grid {
      display: grid;
      grid-template-columns: repeat(3, 1fr);
      gap: 16px;
      margin-bottom: 24px;
    }
    .card {
      background: var(--card);
      border: 1.5px solid var(--border);
      border-radius: 16px;
      padding: 20px;
      display: flex;
      flex-direction: column;
      justify-content: space-between;
      gap: 14px;
      transition: border-color 0.16s ease, transform 0.16s ease;
    }
    .card:hover { border-color: var(--red); transform: translateY(-2px); }
    .card.recommended { border-color: var(--red-bright); box-shadow: 0 0 28px rgba(204, 29, 36, 0.18); }
    .card-top { display: flex; align-items: center; justify-content: space-between; gap: 8px; }
    .card h3 { font-size: 18px; font-weight: 900; }
    .tag {
      font-size: 10.5px; font-weight: 800; padding: 3px 8px; border-radius: 6px;
      background: #1F1F27; color: #E4E4E7; border: 1px solid var(--border);
    }
    .card.recommended .tag { background: var(--red); border-color: var(--red); color: var(--white); }
    .card p { font-size: 13.5px; color: var(--muted); line-height: 1.55; }
    .card ul { margin-left: 18px; font-size: 12.5px; color: #D4D4D8; line-height: 1.65; }
    .features {
      background: var(--card);
      border: 1px solid var(--border);
      border-radius: 16px;
      padding: 20px;
      font-size: 13px;
      color: var(--muted);
      line-height: 1.6;
    }
    .features strong { color: var(--white); }
    footer {
      max-width: 1060px;
      width: 100%;
      margin: 0 auto;
      padding: 16px 20px 28px;
      border-top: 1px solid var(--border);
      display: flex;
      flex-wrap: wrap;
      justify-content: space-between;
      gap: 10px;
      font-size: 12px;
      color: var(--muted);
    }
    footer a { color: #FCA5A5; text-decoration: none; font-weight: 700; }
    footer a:hover { text-decoration: underline; }
    @media (max-width: 860px) {
      .grid { grid-template-columns: 1fr; }
    }
  </style>
</head>
<body>
  <div class="top-stripe"></div>

  <header>
    <div class="brand">
      <div class="logo">G</div>
      <div>
        <h1>Ghost <span style="color:#E1252C;">v1.1</span></h1>
        <p id="ui-header-sub">🎁 Un regalo da Emanuele Zavagnin · Licenza MIT · Zero API</p>
      </div>
    </div>
    <div class="lang-group" role="group" aria-label="Language">
      <button type="button" data-lang="fr" class="lang-btn active">FR</button>
      <button type="button" data-lang="it" class="lang-btn">IT</button>
      <button type="button" data-lang="es" class="lang-btn">ES</button>
      <button type="button" data-lang="en" class="lang-btn">EN</button>
    </div>
  </header>

  <main>
    <section class="hero">
      <div class="pills">
        <span class="pill red">MIT Open Source</span>
        <span class="pill">Zero API Keys</span>
        <span class="pill">100% Local</span>
        <span class="pill">FR · IT · ES · EN</span>
      </div>
      <h2 id="ui-hero-title"></h2>
      <p id="ui-hero-desc"></p>
      <div class="detect-bar">
        <a id="ui-auto-cta" class="btn-primary" href="Ghost_Android.html"></a>
        <button id="ui-share-btn" type="button" class="btn-ghost"></button>
        <a id="ui-card-btn" class="btn-ghost" href="BIGLIETTO_REGALO.txt" target="_blank" rel="noopener"></a>
        <a id="ui-repo-btn" class="btn-ghost" href="https://github.com/emanuelezavagnin-ops/Ghost" target="_blank" rel="noopener"></a>
      </div>
    </section>

    <section class="grid">
      <article class="card" id="card-win">
        <div>
          <div class="card-top">
            <h3>Windows</h3>
            <span class="tag" id="tag-win">Ghost.bat</span>
          </div>
          <p id="desc-win" style="margin:10px 0;"></p>
          <ul id="list-win"></ul>
        </div>
        <a class="btn-primary" href="Ghost.bat" download="Ghost.bat" id="cta-win"></a>
      </article>

      <article class="card" id="card-android">
        <div>
          <div class="card-top">
            <h3>Android</h3>
            <span class="tag" id="tag-android">Chrome / PWA</span>
          </div>
          <p id="desc-android" style="margin:10px 0;"></p>
          <ul id="list-android"></ul>
        </div>
        <a class="btn-primary" href="Ghost_Android.html" id="cta-android"></a>
      </article>

      <article class="card" id="card-ios">
        <div>
          <div class="card-top">
            <h3>iOS (iPhone / iPad)</h3>
            <span class="tag" id="tag-ios">Safari</span>
          </div>
          <p id="desc-ios" style="margin:10px 0;"></p>
          <ul id="list-ios"></ul>
        </div>
        <a class="btn-primary" href="Ghost_iOS.html" id="cta-ios"></a>
      </article>
    </section>

    <section class="features" id="ui-privacy-box"></section>
  </main>

  <footer>
    <span>🎁 © 2026 Emanuele Zavagnin · MIT License</span>
    <span>
      <a href="BIGLIETTO_REGALO.txt" target="_blank" rel="noopener">Biglietto Regalo</a> ·
      <a href="LICENSE">MIT License</a> ·
      <a href="https://github.com/emanuelezavagnin-ops/Ghost" target="_blank" rel="noopener">GitHub</a>
    </span>
  </footer>
  <div id="gift-toast" class="gift-toast"></div>

  <script>
    (() => {
      const ua = navigator.userAgent || '';
      const isIOS = /iPad|iPhone|iPod/.test(ua) || (navigator.platform === 'MacIntel' && navigator.maxTouchPoints > 1);
      const isAndroid = /Android/i.test(ua);
      const detected = isIOS ? 'ios' : (isAndroid ? 'android' : 'win');

      const I18N = {
        fr: {
          headerSub: '🎁 Un cadeau d\'Emanuele Zavagnin · Licence MIT · Zéro API',
          heroTitle: 'Assistant Vocal & Contrôle Rapide, 100 % Libre.',
          heroDesc: 'Ghost fonctionne localement sur Windows, Android et iOS sans compte, sans abonnement et sans clé API. Commandes vocales, calculs, conversions, minuteur, notes dictées et nettoyeur de texte pour Word.',
          repoBtn: 'Code source sur GitHub',
          shareBtn: '🎁 Partager ce cadeau',
          cardBtn: '💌 Carte Cadeau',
          shareTitle: 'Ghost v1.1 — Un cadeau d\'Emanuele Zavagnin',
          shareText: 'Je vous offre Ghost v1.1 : un assistant vocal 100 % gratuit et local (Windows, Android & iOS, zéro clé API, licence MIT).',
          copiedMsg: 'Lien du cadeau copié ! Prêt à coller sur WhatsApp, e-mail ou réseaux sociaux.',
          autoWin: '⬇ Télécharger Ghost.bat (Windows)',
          autoAndroid: '▶ Ouvrir Ghost pour Android',
          autoIos: '▶ Ouvrir Ghost pour iOS',
          recTag: 'Recommandé ici',
          descWin: 'Un seul fichier autonome avec serveur local protégé par jeton de session.',
          listWin: ['Barre des tâches (Win + 1..9, 0)', 'Gestion intelligente des fenêtres & audio', 'Sauvegarde locale automatique (ghost_data.json)'],
          ctaWin: '⬇ Télécharger Ghost.bat',
          descAndroid: 'Optimisé pour Google Chrome Android et installable sur l\'écran d\'accueil.',
          listAndroid: ['10 Apps rapides (packages Android & intent://)', '8 actions système (Téléphone, SMS, Caméra, Wi-Fi...)', 'Batterie, écran actif, vibration & partage natif'],
          ctaAndroid: '▶ Lancer Ghost Android',
          descIos: 'Page web autonome dédiée à Safari sur iPhone et iPad.',
          listIos: ['10 Apps rapides via URL Schemes', 'Compatible Apple Raccourcis (Shortcuts)', 'Ajoutable sur l\'écran d\'accueil en un geste'],
          ctaIos: '▶ Lancer Ghost iOS',
          privacy: '<strong>Confidentialité & Transparence :</strong> Ghost est distribué sous licence libre <strong>MIT</strong>. Aucune télémétrie, aucune clé API, aucune base de données distante : vos notes et réglages restent localement sur votre appareil.'
        },
        it: {
          headerSub: '🎁 Un regalo da Emanuele Zavagnin · Licenza MIT · Zero API',
          heroTitle: 'Assistente Vocale & Controllo Rapido, 100% Libero.',
          heroDesc: 'Ghost funziona in locale su Windows, Android e iOS senza account, senza abbonamenti e senza chiavi API. Comandi vocali, calcoli, conversioni, timer, note dettate e pulitore testo per Word.',
          repoBtn: 'Codice sorgente su GitHub',
          shareBtn: '🎁 Condividi questo regalo',
          cardBtn: '💌 Biglietto Regalo',
          shareTitle: 'Ghost v1.1 — Un regalo da Emanuele Zavagnin',
          shareText: 'Ti regalo Ghost v1.1: assistente vocale 100% gratuito e locale (Windows, Android e iOS, zero chiavi API, licenza MIT).',
          copiedMsg: 'Link del regalo copiato! Pronto da incollare su WhatsApp, Email o Social.',
          autoWin: '⬇ Scarica Ghost.bat (Windows)',
          autoAndroid: '▶ Apri Ghost per Android',
          autoIos: '▶ Apri Ghost per iOS',
          recTag: 'Consigliato qui',
          descWin: 'Un unico file autonomo con server locale protetto da token di sessione.',
          listWin: ['Barra applicazioni (Win + 1..9, 0)', 'Gestione intelligente finestre & audio', 'Salvataggio automatico locale (ghost_data.json)'],
          ctaWin: '⬇ Scarica Ghost.bat',
          descAndroid: 'Ottimizzato per Google Chrome Android e installabile sulla schermata Home.',
          listAndroid: ['10 App rapide (package Android & intent://)', '8 comandi sistema (Telefono, SMS, Fotocamera, Wi-Fi...)', 'Batteria, schermo acceso, vibrazione & condivisione'],
          ctaAndroid: '▶ Apri Ghost Android',
          descIos: 'Pagina web autonoma dedicata a Safari su iPhone e iPad.',
          listIos: ['10 App rapide tramite URL Scheme', 'Compatibile con Apple Comandi Rapidi', 'Aggiungibile alla schermata Home in un tocco'],
          ctaIos: '▶ Apri Ghost iOS',
          privacy: '<strong>Privacy & Trasparenza:</strong> Ghost è distribuito con licenza libera <strong>MIT</strong>. Nessuna telemetria, nessuna chiave API, nessun server esterno: le tue note e impostazioni restano in locale sul tuo dispositivo.'
        },
        es: {
          headerSub: '🎁 Un regalo de Emanuele Zavagnin · Licencia MIT · Cero API',
          heroTitle: 'Asistente de Voz y Control Rápido, 100 % Libre.',
          heroDesc: 'Ghost funciona localmente en Windows, Android e iOS sin cuenta, sin suscripción y sin claves API. Comandos de voz, cálculos, conversiones, temporizador, notas dictadas y limpiador para Word.',
          repoBtn: 'Código fuente en GitHub',
          shareBtn: '🎁 Compartir este regalo',
          cardBtn: '💌 Tarjeta Regalo',
          shareTitle: 'Ghost v1.1 — Un regalo de Emanuele Zavagnin',
          shareText: 'Te regalo Ghost v1.1: asistente de voz 100 % gratuito y local (Windows, Android e iOS, cero claves API, licencia MIT).',
          copiedMsg: '¡Enlace del regalo copiado! Listo para compartir por WhatsApp, correo o redes.',
          autoWin: '⬇ Descargar Ghost.bat (Windows)',
          autoAndroid: '▶ Abrir Ghost para Android',
          autoIos: '▶ Abrir Ghost para iOS',
          recTag: 'Recomendado aquí',
          descWin: 'Un único archivo autónomo con servidor local protegido por token de sesión.',
          listWin: ['Barra de tareas (Win + 1..9, 0)', 'Gestión inteligente de ventanas y audio', 'Guardado local automático (ghost_data.json)'],
          ctaWin: '⬇ Descargar Ghost.bat',
          descAndroid: 'Optimizado para Google Chrome Android e instalable en la pantalla de inicio.',
          listAndroid: ['10 Apps rápidas (paquetes Android e intent://)', '8 acciones del sistema (Teléfono, SMS, Cámara, Wi-Fi...)', 'Batería, pantalla activa, vibración y compartir'],
          ctaAndroid: '▶ Abrir Ghost Android',
          descIos: 'Página web autónoma dedicada a Safari en iPhone y iPad.',
          listIos: ['10 Apps rápidas con URL Schemes', 'Compatible con Atajos de Apple', 'Añadible a la pantalla de inicio al instante'],
          ctaIos: '▶ Abrir Ghost iOS',
          privacy: '<strong>Privacidad y Transparencia:</strong> Ghost se distribuye bajo licencia libre <strong>MIT</strong>. Sin telemetría, sin claves API y sin servidores externos: tus datos permanecen en tu dispositivo.'
        },
        en: {
          headerSub: '🎁 A gift from Emanuele Zavagnin · MIT License · Zero API',
          heroTitle: 'Voice Assistant & Quick Control, 100% Free & Open Source.',
          heroDesc: 'Ghost runs locally on Windows, Android, and iOS with no account, no subscription, and zero API keys. Voice commands, math, unit conversions, timers, dictated notes, and a Markdown cleaner for Word.',
          repoBtn: 'Source Code on GitHub',
          shareBtn: '🎁 Share this gift',
          cardBtn: '💌 Gift Card',
          shareTitle: 'Ghost v1.1 — A gift from Emanuele Zavagnin',
          shareText: 'Free local voice assistant for Windows, Android & iOS — zero API keys, MIT License.',
          copiedMsg: 'Gift link copied! Ready to paste on WhatsApp, email, or social media.',
          autoWin: '⬇ Download Ghost.bat (Windows)',
          autoAndroid: '▶ Launch Ghost for Android',
          autoIos: '▶ Launch Ghost for iOS',
          recTag: 'Recommended here',
          descWin: 'Single standalone file with a session-token protected local server.',
          listWin: ['Taskbar slots (Win + 1..9, 0)', 'Smart target-window & audio controls', 'Automatic local JSON persistence (ghost_data.json)'],
          ctaWin: '⬇ Download Ghost.bat',
          descAndroid: 'Built for Google Chrome on Android and installable as a Home Screen PWA.',
          listAndroid: ['10 quick apps (Android packages & intent://)', '8 system actions (Phone, SMS, Camera, Wi-Fi...)', 'Battery readout, Wake Lock, haptics & native share'],
          ctaAndroid: '▶ Launch Ghost Android',
          descIos: 'Standalone web app tailored for Safari on iPhone and iPad.',
          listIos: ['10 quick apps via URL Schemes', 'Compatible with Apple Shortcuts', 'One-tap Add to Home Screen support'],
          ctaIos: '▶ Launch Ghost iOS',
          privacy: '<strong>Privacy & Transparency:</strong> Ghost is released under the <strong>MIT License</strong>. No telemetry, no API keys, no remote backend: your notes and settings stay locally on your device.'
        }
      };

      const browserLang = (navigator.language || 'fr').slice(0, 2).toLowerCase();
      let currentLang = I18N[browserLang] ? browserLang : 'fr';

      function render() {
        const t = I18N[currentLang];
        document.documentElement.lang = currentLang;
        document.getElementById('ui-header-sub').textContent = t.headerSub;
        document.getElementById('ui-hero-title').textContent = t.heroTitle;
        document.getElementById('ui-hero-desc').textContent = t.heroDesc;
        document.getElementById('ui-repo-btn').textContent = t.repoBtn;
        document.getElementById('ui-share-btn').textContent = t.shareBtn;
        document.getElementById('ui-card-btn').textContent = t.cardBtn;
        document.getElementById('desc-win').textContent = t.descWin;
        document.getElementById('list-win').innerHTML = t.listWin.map(x => `<li>${x}</li>`).join('');
        document.getElementById('cta-win').textContent = t.ctaWin;
        document.getElementById('desc-android').textContent = t.descAndroid;
        document.getElementById('list-android').innerHTML = t.listAndroid.map(x => `<li>${x}</li>`).join('');
        document.getElementById('cta-android').textContent = t.ctaAndroid;
        document.getElementById('desc-ios').textContent = t.descIos;
        document.getElementById('list-ios').innerHTML = t.listIos.map(x => `<li>${x}</li>`).join('');
        document.getElementById('cta-ios').textContent = t.ctaIos;
        document.getElementById('ui-privacy-box').innerHTML = t.privacy;

        const cta = document.getElementById('ui-auto-cta');
        ['win', 'android', 'ios'].forEach(k => document.getElementById('card-' + k).classList.remove('recommended'));
        document.getElementById('card-' + detected).classList.add('recommended');
        document.getElementById('tag-win').textContent = detected === 'win' ? t.recTag : 'Ghost.bat';
        document.getElementById('tag-android').textContent = detected === 'android' ? t.recTag : 'Chrome / PWA';
        document.getElementById('tag-ios').textContent = detected === 'ios' ? t.recTag : 'Safari';

        if (detected === 'win') {
          cta.textContent = t.autoWin; cta.href = 'Ghost.bat'; cta.setAttribute('download', 'Ghost.bat');
        } else if (detected === 'android') {
          cta.textContent = t.autoAndroid; cta.href = 'Ghost_Android.html'; cta.removeAttribute('download');
        } else {
          cta.textContent = t.autoIos; cta.href = 'Ghost_iOS.html'; cta.removeAttribute('download');
        }

        document.querySelectorAll('.lang-btn').forEach(b => b.classList.toggle('active', b.dataset.lang === currentLang));
      }

      let toastT = null;
      function showGiftToast(msg) {
        const el = document.getElementById('gift-toast');
        el.textContent = msg;
        el.style.display = 'block';
        clearTimeout(toastT);
        toastT = setTimeout(() => { el.style.display = 'none'; }, 3400);
      }

      document.getElementById('ui-share-btn').onclick = async () => {
        const t = I18N[currentLang];
        const shareUrl = location.href.startsWith('http') ? location.href : 'https://emanuelezavagnin-ops.github.io/Ghost/';
        if (navigator.share) {
          try {
            await navigator.share({ title: t.shareTitle, text: t.shareText, url: shareUrl });
            return;
          } catch (e) {
            if (e && e.name === 'AbortError') return;
          }
        }
        try {
          if (navigator.clipboard && window.isSecureContext) {
            await navigator.clipboard.writeText(shareUrl);
          } else {
            const ta = document.createElement('textarea');
            ta.value = shareUrl;
            document.body.appendChild(ta);
            ta.select();
            document.execCommand('copy');
            document.body.removeChild(ta);
          }
          showGiftToast(t.copiedMsg);
        } catch (e) {
          showGiftToast(shareUrl);
        }
      };

      document.querySelectorAll('.lang-btn').forEach(b => {
        b.onclick = () => { currentLang = b.dataset.lang; render(); };
      });
      render();
    })();
  </script>
</body>
</html>
'@

$embeddedManifestJson = @'
{
  "name": "Ghost — Open Source Voice Assistant",
  "short_name": "Ghost",
  "description": "Free & Open Source (MIT) local voice assistant and device controller for Windows, Android, and iOS. Zero API keys.",
  "start_url": "./Ghost_Android.html",
  "display": "standalone",
  "orientation": "portrait-primary",
  "background_color": "#09090B",
  "theme_color": "#09090B",
  "icons": [
    {
      "src": "ghost-icon.svg",
      "sizes": "any",
      "type": "image/svg+xml",
      "purpose": "any maskable"
    }
  ]
}
'@

$embeddedIconSvg = @'
<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">
  <rect width="512" height="512" rx="112" fill="#09090B"/>
  <rect x="16" y="16" width="480" height="480" rx="98" fill="none" stroke="#CC1D24" stroke-width="14"/>
  <text x="256" y="346" text-anchor="middle" fill="#FFFFFF" font-family="Arial, Helvetica, sans-serif" font-weight="900" font-size="280">G</text>
  <circle cx="392" cy="392" r="44" fill="#E1252C"/>
</svg>
'@

$embeddedReadmeMd = @'
# Ghost — Open Source Voice Assistant & Control (Windows · Android · iOS)

![License: MIT](https://img.shields.io/badge/License-MIT-CC1D24.svg?style=flat-square)
![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20Android%20%7C%20iOS-09090B.svg?style=flat-square)
![Version](https://img.shields.io/badge/Version-1.1.0-E1252C.svg?style=flat-square)
![API Keys](https://img.shields.io/badge/API%20Keys-Zero-16A34A.svg?style=flat-square)
![Languages](https://img.shields.io/badge/Languages-FR%20%7C%20IT%20%7C%20ES%20%7C%20EN-222228.svg?style=flat-square)

**Ghost** is a free, local, **Open Source (MIT License)** voice assistant and rapid controller for **Windows, Android, and iOS** — built to run with **zero installation, zero accounts, and zero API keys**.

* **Live Portal (GitHub Pages):** `https://emanuelezavagnin-ops.github.io/Ghost/`
* **Author:** Emanuele Zavagnin (2026)

---

## 🇫🇷 Présentation (Français)

### Fonctionnalités principales
* **Multi-plateforme (Windows · Android · iOS) :**
  * **Windows (`Ghost.bat`) :** un seul fichier lance un serveur local protégé (`localhost` avec jeton de session aléatoire + requêtes `POST`), pilote la barre des tâches (`Win + 1..9, 0`), gère les fenêtres avec suivi intelligent du focus, contrôle le volume/média et sauvegarde automatiquement vos données dans `ghost_data.json`.
  * **Android (`Ghost_Android.html` + `manifest.json`) :** installable sur l'écran d'accueil (PWA) via Google Chrome, avec 10 applications rapides (noms de packages Android & `intent://`), 8 actions système (Téléphone, SMS, Email, Cartes, Caméra, Réveil, Wi-Fi, Paramètres), lecture de la batterie, maintien d'écran (`Wake Lock`), retour haptique et partage natif Android.
  * **iOS (`Ghost_iOS.html`) :** version autonome pour Safari sur iPhone/iPad, compatible avec les *URL Schemes* et *Apple Raccourcis*.
  * **Portail d'accueil (`index.html`) :** détecte automatiquement votre appareil sur GitHub Pages pour lancer ou télécharger la bonne version en un clic.
* **4 langues intégrées :** Français, Italien, Espagnol et Anglais, avec interface à fort contraste (noir, blanc, rouge).
* **Assistant & Studio Word :** mode mains libres, calculs, conversions d'unités (`cv`/`kW`, `Nm`/`lb-ft`, `km/h`/`mph`, `°C`/`°F`), minuteur, bloc-notes dicté à la voix, lecture vocale du presse-papiers et nettoyeur Markdown prêt pour Microsoft Word.

### Démarrage rapide
* **Windows :** téléchargez `Ghost.bat` et faites un double-clic (Chrome ou Edge recommandés).
* **Android :** ouvrez `Ghost_Android.html` sur GitHub Pages dans Google Chrome → menu **⋮ → Installer l'application / Ajouter à l'écran d'accueil**.
* **iOS :** ouvrez `Ghost_iOS.html` sur GitHub Pages dans Safari → **Partager → Sur l'écran d'accueil**.

---

## 🇮🇹 Presentazione (Italiano)

### Funzionalità principali
* **Multipiattaforma (Windows · Android · iOS):**
  * **Windows (`Ghost.bat`):** un unico file avvia un server locale protetto (`localhost` con token di sessione + richieste `POST`), gestisce barra applicazioni (`Win + 1..9, 0`), finestre con tracciamento intelligente del focus, controlli audio/media, avvio app e salvataggio automatico in `ghost_data.json`.
  * **Android (`Ghost_Android.html` + `manifest.json`):** installabile come app sulla schermata Home (PWA) da Chrome, con 10 app rapide via nome package Android (`com.whatsapp`, `com.microsoft.office.word`, ecc.) o `intent://`, 8 azioni sistema (Telefono, SMS, Email, Mappe, Fotocamera, Sveglia, Wi-Fi, Impostazioni), lettura batteria reale, schermo sempre acceso (`Wake Lock`), vibrazione aptica e condivisione nativa Android.
  * **iOS (`Ghost_iOS.html`):** versione autonoma per Safari su iPhone e iPad con *URL Scheme* e *Comandi Rapidi Apple*.
  * **Portale (`index.html`):** pagina principale per GitHub Pages che riconosce automaticamente il dispositivo e propone subito la versione corretta.
* **4 lingue integrate:** Italiano, Francese, Spagnolo e Inglese, con interfaccia ad alto contrasto (nero, bianco, rosso).
* **Assistente & Studio Word:** ascolto continuo mani libere, calcoli, conversioni di unità, timer, blocco note vocale, lettura appunti e pulitore Markdown per Microsoft Word.

### Avvio rapido
* **Windows:** scarica `Ghost.bat` e fai doppio clic (consigliati Chrome o Edge).
* **Android:** apri `Ghost_Android.html` su GitHub Pages in Google Chrome → **⋮ → Installa app / Aggiungi a schermata Home**.
* **iOS:** apri `Ghost_iOS.html` su GitHub Pages in Safari → **Condividi → Aggiungi alla schermata Home**.

---

## 🇬🇧 Quick Overview (English)

* **Zero setup & zero API keys:** Single-file local Windows server (`Ghost.bat`) + standalone web/PWA apps for Android (`Ghost_Android.html`) and iOS (`Ghost_iOS.html`).
* **Local-first privacy:** Settings, notes, and chat history stay locally on your device (`ghost_data.json` on Windows, `localStorage` on mobile, with JSON backup/restore).
* **Full transparency:** 100% readable source code (Batch/PowerShell/C#/HTML/CSS/JS) with no minified blobs, no trackers, and no external dependencies.

---

## Repository Structure

| File | Description |
| :--- | :--- |
| `index.html` | Multi-language GitHub Pages portal with automatic OS detection |
| `Ghost.bat` | Standalone Windows app (local token-protected PowerShell server + web UI) |
| `Ghost_Android.html` | Standalone Android app (Chrome intents, Wake Lock, battery, Web Share API) |
| `Ghost_iOS.html` | Standalone iOS app (Safari, URL Schemes & Apple Shortcuts) |
| `manifest.json` & `ghost-icon.svg` | PWA manifest & vector icon for Android/mobile Home Screen install |
| `README.md` | Multilingual project documentation |
| `CONTRIBUTING.md` | Guidelines for contributing translations, features, and fixes |
| `SECURITY.md` | Security architecture, Windows SmartScreen note & vulnerability reporting |
| `CHANGELOG.md` | Release history |
| `LICENSE` | MIT License (`Copyright (c) 2026 Emanuele Zavagnin`) |
| `.gitignore` & `.gitattributes` | Excludes local user data & enforces `CRLF` on `.bat` / `LF` on web files |

---

## License

Released under the **MIT License** — see [`LICENSE`](LICENSE) for details.
Free to use, study, modify, and share.
'@

$embeddedContributingMd = @'
# Contributing to Ghost

Thank you for your interest in contributing to **Ghost**! This project is open source under the **MIT License** and welcomes improvements from everyone.

---

## 🇮🇹 Come contribuire / 🇫🇷 Comment contribuer / 🇬🇧 How to Contribute

1. **Segnalare un bug o proporre un'idea (Issues):**
   Apri una *Issue* su GitHub descrivendo sistema operativo (Windows / Android / iOS), browser utilizzato (Chrome / Edge / Safari) e passi per riprodurre il problema.
2. **Aggiungere una lingua o nuovi comandi vocali:**
   * Le traduzioni sono centralizzate nell'oggetto `I18N` dentro `Ghost.bat`, `Ghost_iOS.html`, `Ghost_Android.html` e `index.html`.
   * Ricorda di mantenere sincronizzati i blocchi HTML/JS tra `Ghost.bat` e `Ghost_iOS.html`.
3. **Inviare una Pull Request (PR):**
   * Fai il fork del repository e crea un branch descrittivo (es. `feat/german-language` o `fix/android-intent`).
   * Verifica i fine riga: `Ghost.bat` usa `CRLF`, tutti i file `.html`, `.md`, `.json`, `.svg` usano `LF` (gestito automaticamente da `.gitattributes`).
   * **Non committare mai** il file locale `ghost_data.json` o backup personali.
   * Mantieni la filosofia del progetto: **zero dipendenze esterne, zero chiavi API, codice leggibile in chiaro, 100% locale**.

---

## Code Principles
* **Zero API Keys & Zero Telemetry:** Do not introduce external tracking scripts, analytics, or mandatory cloud APIs.
* **Single-File Simplicity:** Keep `Ghost.bat`, `Ghost_iOS.html`, and `Ghost_Android.html` self-contained and easy to audit.
* **Accessibility:** Preserve high contrast (black, white, red) and keyboard/voice usability.
'@

$embeddedSecurityMd = @'
# Security & Privacy Policy

## Security Architecture
Ghost is designed to be auditable, local-first, and transparent:

1. **Localhost Session Token (`Ghost.bat`):**
   * On every launch, Ghost generates a random 128-bit cryptographic session token.
   * All control endpoints (`/open`, `/action`, `/launch`, `/state`, `/setclipboard`, `/shutdown`) require HTTP `POST` (where applicable), validate the `Origin` header against `localhost`/`127.0.0.1`, and verify the `X-Ghost-Token` header.
   * Exported mobile files (`Ghost_iOS.html`, `Ghost_Android.html`) never include any session token.
2. **Zero Telemetry & Local Data:**
   * Ghost does not connect to any proprietary server and requires zero API keys.
   * Notes, chat history, and shortcuts are stored locally in `ghost_data.json` (Windows) or browser `localStorage` (Android/iOS).
3. **Browser Web Speech API:**
   * Voice recognition relies on the browser's native Web Speech API (Google Chrome, Microsoft Edge, or Apple Safari), which may process voice audio using the browser vendor's speech service according to your browser settings.
4. **Windows SmartScreen Notice:**
   * Because `Ghost.bat` is a free, community open-source script without a paid code-signing certificate, Windows SmartScreen may display a warning on first run.
   * The entire source code is plain text inside `Ghost.bat` and can be inspected in any text editor before running.

## Reporting a Vulnerability
If you discover a security issue (for example in the local PowerShell HTTP listener or input sanitization), please open a private security advisory on GitHub or report it via the repository's Issues page with steps to reproduce.
'@

$embeddedChangelogMd = @'
# Changelog

All notable changes to **Ghost** are documented in this file.

## [1.1.0] - 2026-12-20
### Added
* **Ghost for Android (`Ghost_Android.html`):** dedicated Android edition with 10 customizable Android app slots (package name -> `intent://` launcher), 8 quick Android system actions (Phone, SMS, Email, Maps, Camera, Alarm, Wi-Fi, Settings), real battery status, Wake Lock (keep screen awake), haptic feedback, and native Android Web Share API.
* **PWA Support (`manifest.json`, `ghost-icon.svg`):** installable to the Android Home Screen from Google Chrome via HTTPS.
* **GitHub Pages Portal (`index.html`):** multilingual launcher page (FR/IT/ES/EN) with automatic OS detection (Windows, Android, iOS).
* **Open Source Community Files:** added `CONTRIBUTING.md`, `SECURITY.md`, and `CHANGELOG.md`.

### Changed
* Unified open-source MIT branding across Windows, Android, and iOS releases.
* Updated `.gitignore` and `.gitattributes` to cover Android JSON backups and `.svg` files.

## [1.0.0] - 2026-12-17
### Added
* Initial MIT Open Source release of **Ghost** (`Ghost.bat` + `Ghost_iOS.html`).
* Local token-protected PowerShell HTTP server with smart Windows target-window tracking and automatic `ghost_data.json` persistence.
* 4 built-in languages (IT, FR, ES, EN), 12 quick voice commands, calculator, automotive/general unit converter, timer, voice notepad, and Markdown-to-Word text cleaner.
'@

$embeddedLicenseTxt = @'
MIT License

Copyright (c) 2026 Emanuele Zavagnin

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
'@

$embeddedGitignoreTxt = @'
# Dati locali utente e backup Ghost
ghost_data.json
ghost_data.json.tmp
ghost_data_*.json
ghost_android_data_*.json
Ghost_*.txt
Ghost_Note_*.txt

# File di sistema Windows / macOS
Thumbs.db
desktop.ini
.DS_Store

# Eventuali residui Python / editor
__pycache__/
*.pyc
.vscode/
ghost.ico
Ghost_GitHub_v1.1/
'@

$embeddedGitattributesTxt = @'
* text=auto
*.bat text eol=crlf
*.html text eol=lf
*.md text eol=lf
*.json text eol=lf
*.svg text eol=lf
LICENSE text eol=lf
'@

$embeddedGiftCardTxt = @'
========================================================================
   🎁  GHOST v1.1 — VERSIONE REGALO — DA EMANUELE ZAVAGNIN  🎁
   Assistente Vocale & Controllo Rapido (Windows · Android · iOS)
   100% Gratuito · Chiavi in Mano · Zero Chiavi API · Licenza MIT
========================================================================

🇮🇹 PER TE, UN REGALO DA EMANUELE ZAVAGNIN
Ti regalo Ghost v1.1: un assistente vocale completo, leggero e 100%
locale pensato per semplificare l'uso quotidiano di PC, smartphone e
tablet senza abbonamenti, senza account e senza nessuna chiave API.

🌐 PORTALE ONLINE (CONSIGLIATO PER ANDROID, IPHONE & SOCIAL):
   https://emanuelezavagnin-ops.github.io/Ghost/

COME USARLO SUBITO (CHIAVI IN MANO):
1. SU WINDOWS (PC):
   - Estrai questa cartella sul Desktop e fai doppio clic su "Ghost.bat".
   - Se hai ricevuto Ghost via Email, troverai "Ghost_PER_EMAIL.bat.txt":
     rinominalo semplicemente in "Ghost.bat" (togliendo ".txt" alla fine)
     e poi fai doppio clic!
   - Si apre subito in Google Chrome o Microsoft Edge!
   - Apri le Impostazioni (⚙ in alto a destra) per creare l'icona di
     Ghost sul Desktop con 1 clic.
   - Nota Windows SmartScreen: essendo un file gratuito Open Source non
     firmato commercialmente, al primo avvio Windows può mostrare un
     avviso. Clicca "Ulteriori informazioni" -> "Esegui comunque".
     Tutto il codice è aperto e leggibile in chiaro dentro Ghost.bat.

2. SU ANDROID (Google Chrome):
   - Per avere microfono sempre attivo e l'icona sulla Home, apri il
     portale HTTPS su GitHub Pages:
     https://emanuelezavagnin-ops.github.io/Ghost/
     poi tocca il menu (⋮) -> "Installa app" o "Aggiungi a schermata Home".
   - In alternativa puoi aprire anche il file locale "Ghost_Android.html".

3. SU IPHONE / IPAD (Safari):
   - Apri https://emanuelezavagnin-ops.github.io/Ghost/ (oppure il file
     "Ghost_iOS.html") in Safari -> Condividi -> "Aggiungi alla
     schermata Home".

------------------------------------------------------------------------

🇫🇷 POUR VOUS, UN CADEAU D'EMANUELE ZAVAGNIN (ÉDITION CADEAU)
Je vous offre Ghost v1.1 : un assistant vocal complet, léger et 100 %
local, conçu pour faciliter le quotidien sur PC, smartphone et tablette
sans compte, sans abonnement et sans aucune clé API.

🌐 PORTAIL EN LIGNE (RECOMMANDÉ POUR ANDROID, IPHONE & PARTAGE) :
   https://emanuelezavagnin-ops.github.io/Ghost/

COMMENT L'UTILISER IMMÉDIATEMENT (CLÉ EN MAIN) :
1. SUR WINDOWS (PC) :
   - Extrayez ce dossier sur votre Bureau et faites un double-clic sur
     « Ghost.bat ».
   - Si vous avez reçu Ghost par e-mail, vous trouverez le fichier
     « Ghost_PER_EMAIL.bat.txt » : renommez-le simplement en « Ghost.bat »
     (en retirant « .txt » à la fin) puis faites un double-clic !
   - Ghost s'ouvre aussitôt dans Google Chrome ou Microsoft Edge !
   - Dans les Paramètres (⚙ en haut à droite), créez l'icône Ghost sur
     votre Bureau en 1 clic.
   - Note Windows SmartScreen : s'agissant d'un script libre gratuit non
     signé commercialement, cliquez sur « Informations complémentaires »
     puis « Exécuter quand même ». Tout le code est lisible en clair.

2. SUR ANDROID (Google Chrome) :
   - Pour profiter du microphone et de l'installation sur l'écran
     d'accueil, ouvrez le portail HTTPS sur GitHub Pages :
     https://emanuelezavagnin-ops.github.io/Ghost/
     puis menu (⋮) -> « Installer l'application » ou « Ajouter à l'écran
     d'accueil ».
   - Vous pouvez aussi ouvrir le fichier local « Ghost_Android.html ».

3. SUR IPHONE / IPAD (Safari) :
   - Ouvrez https://emanuelezavagnin-ops.github.io/Ghost/ (ou le fichier
     « Ghost_iOS.html ») dans Safari -> Partager -> « Sur l'écran
     d'accueil ».

------------------------------------------------------------------------
Offert avec gratitude et solidarité — Emanuele Zavagnin (2026)
Licence MIT : libre d'utilisation, de modification et de partage.
========================================================================
'@

function New-GhostIcon([string]$icoPath) {
    try {
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop
        $bmp = New-Object System.Drawing.Bitmap(64, 64)
        $g = [System.Drawing.Graphics]::FromImage($bmp)
        $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
        $g.TextRenderingHint = [System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit

        $bgBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 9, 9, 11))
        $g.FillRectangle($bgBrush, 0, 0, 64, 64)

        $redPen = New-Object System.Drawing.Pen([System.Drawing.Color]::FromArgb(255, 204, 29, 36), 4)
        $g.DrawRectangle($redPen, 3, 3, 57, 57)

        $font = New-Object System.Drawing.Font("Arial", 32, [System.Drawing.FontStyle]::Bold, [System.Drawing.GraphicsUnit]::Pixel)
        $whiteBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::White)
        $sf = New-Object System.Drawing.StringFormat
        $sf.Alignment = [System.Drawing.StringAlignment]::Center
        $sf.LineAlignment = [System.Drawing.StringAlignment]::Center
        $rect = New-Object System.Drawing.RectangleF(0, 2, 64, 62)
        $g.DrawString("G", $font, $whiteBrush, $rect, $sf)

        $dotBrush = New-Object System.Drawing.SolidBrush([System.Drawing.Color]::FromArgb(255, 225, 37, 44))
        $g.FillEllipse($dotBrush, 45, 45, 11, 11)

        $ms = New-Object System.IO.MemoryStream
        $bmp.Save($ms, [System.Drawing.Imaging.ImageFormat]::Png)
        $pngBytes = $ms.ToArray()

        $ms.Dispose(); $dotBrush.Dispose(); $whiteBrush.Dispose(); $font.Dispose()
        $redPen.Dispose(); $bgBrush.Dispose(); $g.Dispose(); $bmp.Dispose()

        $icoMs = New-Object System.IO.MemoryStream
        $bw = New-Object System.IO.BinaryWriter($icoMs)
        $bw.Write([UInt16]0)
        $bw.Write([UInt16]1)
        $bw.Write([UInt16]1)
        $bw.Write([byte]64)
        $bw.Write([byte]64)
        $bw.Write([byte]0)
        $bw.Write([byte]0)
        $bw.Write([UInt16]1)
        $bw.Write([UInt16]32)
        $bw.Write([UInt32]$pngBytes.Length)
        $bw.Write([UInt32]22)
        $bw.Write($pngBytes)
        $bw.Flush()
        [System.IO.File]::WriteAllBytes($icoPath, $icoMs.ToArray())
        $bw.Dispose(); $icoMs.Dispose()
        return $true
    } catch {
        return $false
    }
}

function New-GhostDesktopShortcut {
    try {
        $desktopDir = [Environment]::GetFolderPath('Desktop')
        $lnkPath = Join-Path $desktopDir "Ghost.lnk"
        $icoPath = Join-Path $scriptDir "ghost.ico"
        $hasIcon = New-GhostIcon $icoPath

        $ws = New-Object -ComObject WScript.Shell
        $sc = $ws.CreateShortcut($lnkPath)
        $sc.TargetPath = $env:SELF
        $sc.WorkingDirectory = $scriptDir
        $sc.WindowStyle = 7
        $sc.Description = "Ghost v1.1 - Un regalo da Emanuele Zavagnin (MIT)"
        if ($hasIcon -and (Test-Path -LiteralPath $icoPath)) {
            $sc.IconLocation = "$icoPath,0"
        }
        $sc.Save()
        return $lnkPath
    } catch {
        return $null
    }
}

function Export-GhostGitHubKit {
    try {
        $outDir = Join-Path $scriptDir "Ghost_GitHub_v1.1"
        if (-not (Test-Path -LiteralPath $outDir)) {
            New-Item -ItemType Directory -Path $outDir -Force | Out-Null
        }
        $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
        $lf = { param($s) ($s -replace "`r`n", "`n") }

        Copy-Item -LiteralPath $env:SELF -Destination (Join-Path $outDir "Ghost.bat") -Force
        [System.IO.File]::WriteAllText((Join-Path $outDir "index.html"), (& $lf $embeddedIndexHtml), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "Ghost_Android.html"), (& $lf $embeddedAndroidHtml), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "Ghost_iOS.html"), (& $lf $cleanIosHtml), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "manifest.json"), (& $lf $embeddedManifestJson), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "ghost-icon.svg"), (& $lf $embeddedIconSvg), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "README.md"), (& $lf $embeddedReadmeMd), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "CONTRIBUTING.md"), (& $lf $embeddedContributingMd), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "SECURITY.md"), (& $lf $embeddedSecurityMd), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "CHANGELOG.md"), (& $lf $embeddedChangelogMd), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "LICENSE"), (& $lf $embeddedLicenseTxt), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir ".gitignore"), (& $lf $embeddedGitignoreTxt), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir ".gitattributes"), (& $lf $embeddedGitattributesTxt), $utf8NoBom)
        [System.IO.File]::WriteAllText((Join-Path $outDir "BIGLIETTO_REGALO.txt"), ($embeddedGiftCardTxt -replace "`r?`n", "`r`n"), $utf8NoBom)

        Start-Process "explorer.exe" $outDir
        return $outDir
    } catch {
        return $null
    }
}


Write-Host "============================================================" -ForegroundColor DarkRed
Write-Host "   GHOST v1.1 — UN REGALO DA EMANUELE ZAVAGNIN" -ForegroundColor White
Write-Host "   Edizione Chiavi in Mano (Windows + Android + iOS · MIT)" -ForegroundColor Yellow
Write-Host "   Attiva su $url  (Locale Protetto)" -ForegroundColor Red
Write-Host "   Sicurezza localhost: Token di sessione + POST attivi" -ForegroundColor Green
Write-Host "   Focus intelligente finestre Windows: Attivo" -ForegroundColor Cyan
Write-Host "   Salvataggio automatico JSON: $dataFilePath" -ForegroundColor Yellow
Write-Host "   Usa 'Spegni App' nell'interfaccia o chiudi questa finestra." -ForegroundColor DarkGray
Write-Host "============================================================" -ForegroundColor DarkRed

$opened = $false
$browsers = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LocalAppData\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe"
)
foreach ($exe in $browsers) {
    if (Test-Path $exe) {
        Start-Process -FilePath $exe -ArgumentList "--app=$url", "--window-size=1180,860"
        $opened = $true
        break
    }
}
if (-not $opened) {
    Start-Process $url
}

function Set-SecurityHeaders($response) {
    $response.Headers["Cache-Control"] = "no-store, no-cache, must-revalidate"
    $response.Headers["Pragma"] = "no-cache"
    $response.Headers["X-Content-Type-Options"] = "nosniff"
    $response.Headers["X-Frame-Options"] = "DENY"
}

function Send-Json($response, $obj, [int]$statusCode = 200) {
    $response.StatusCode = $statusCode
    Set-SecurityHeaders $response
    $json = ($obj | ConvertTo-Json -Compress -Depth 4)
    $bytes = [System.Text.Encoding]::UTF8.GetBytes($json)
    $response.ContentType = "application/json; charset=utf-8"
    $response.ContentLength64 = $bytes.Length
    $response.OutputStream.Write($bytes, 0, $bytes.Length)
}

function Save-StateFile([string]$jsonBody) {
    if ([string]::IsNullOrWhiteSpace($jsonBody)) { return $false }
    if ($jsonBody.Length -gt 5242880) { return $false }
    $trimmed = $jsonBody.Trim()
    if (-not ($trimmed.StartsWith("{") -and $trimmed.EndsWith("}"))) { return $false }
    try {
        $null = ($trimmed | ConvertFrom-Json)
    } catch {
        return $false
    }
    $utf8NoBom = New-Object System.Text.UTF8Encoding($false)
    $tmpPath = "$dataFilePath.tmp"
    try {
        [System.IO.File]::WriteAllText($tmpPath, $trimmed, $utf8NoBom)
        if (Test-Path -LiteralPath $dataFilePath) {
            try {
                [System.IO.File]::Replace($tmpPath, $dataFilePath, $null)
            } catch {
                [System.IO.File]::WriteAllText($dataFilePath, $trimmed, $utf8NoBom)
                if (Test-Path -LiteralPath $tmpPath) { Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue }
            }
        } else {
            [System.IO.File]::Move($tmpPath, $dataFilePath)
        }
        return $true
    } catch {
        try {
            if (Test-Path -LiteralPath $tmpPath) { Remove-Item -LiteralPath $tmpPath -Force -ErrorAction SilentlyContinue }
        } catch {}
        return $false
    }
}

function Test-Authorized($request) {
    $origin = $request.Headers["Origin"]
    if (-not [string]::IsNullOrEmpty($origin)) {
        if ($allowedOrigins -notcontains $origin) {
            return $false
        }
    }
    $reqToken = $request.Headers["X-Ghost-Token"]
    if ([string]::IsNullOrEmpty($reqToken)) {
        return $false
    }
    return [string]::Equals($reqToken, $sessionToken, [System.StringComparison]::Ordinal)
}

$running = $true
try {
    while ($running -and $listener.IsListening) {
        $async = $listener.GetContextAsync()
        while (-not $async.AsyncWaitHandle.WaitOne(200)) {
            try { [GhostWinController]::TrackForegroundWindow() } catch {}
            if (-not $running) { break }
        }
        if (-not $running) { break }

        $context = $async.GetAwaiter().GetResult()
        $request = $context.Request
        $response = $context.Response
        $path = $request.Url.AbsolutePath
        $method = $request.HttpMethod.ToUpperInvariant()

        try {
            if (($path -eq "/" -or $path -eq "/index.html") -and $method -eq "GET") {
                Set-SecurityHeaders $response
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($servedHtml)
                $response.ContentType = "text/html; charset=utf-8"
                $response.ContentLength64 = $bytes.Length
                $response.OutputStream.Write($bytes, 0, $bytes.Length)
            }
            elseif ($path -eq "/favicon.ico") {
                $response.StatusCode = 204
            }
            elseif (-not (Test-Authorized $request)) {
                Send-Json $response @{ ok = $false; error = "forbidden" } 403
            }
            elseif ($path -eq "/ping" -and $method -eq "GET") {
                $tgt = [GhostWinController]::GetTargetWindowTitle()
                Send-Json $response @{
                    ok = $true
                    platform = "windows"
                    app = "Ghost"
                    secure = $true
                    targetWindow = $tgt
                }
            }
            elseif ($path -eq "/target" -and $method -eq "GET") {
                $tgt = [GhostWinController]::GetTargetWindowTitle()
                Send-Json $response @{ ok = $true; targetWindow = $tgt }
            }
            elseif ($path -eq "/export-ios" -and $method -eq "GET") {
                Set-SecurityHeaders $response
                $response.Headers["Content-Disposition"] = 'attachment; filename="Ghost_iOS.html"'
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($cleanIosHtml)
                $response.ContentType = "text/html; charset=utf-8"
                $response.ContentLength64 = $bytes.Length
                $response.OutputStream.Write($bytes, 0, $bytes.Length)
                Write-Host "[GHOST] Export iOS pulito generato." -ForegroundColor Cyan
            }
            elseif ($path -eq "/export-android" -and $method -eq "GET") {
                Set-SecurityHeaders $response
                $response.Headers["Content-Disposition"] = 'attachment; filename="Ghost_Android.html"'
                $bytes = [System.Text.Encoding]::UTF8.GetBytes($embeddedAndroidHtml)
                $response.ContentType = "text/html; charset=utf-8"
                $response.ContentLength64 = $bytes.Length
                $response.OutputStream.Write($bytes, 0, $bytes.Length)
                Write-Host "[GHOST] Export Android pulito generato." -ForegroundColor Cyan
            }
            elseif ($path -eq "/create-shortcut") {
                if ($method -ne "POST") {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                } else {
                    $lnk = New-GhostDesktopShortcut
                    if ($lnk) {
                        Write-Host "[GHOST] Icona Desktop creata -> $lnk" -ForegroundColor Green
                        Send-Json $response @{ ok = $true; path = $lnk }
                    } else {
                        Send-Json $response @{ ok = $false; error = "shortcut_failed" } 500
                    }
                }
            }
            elseif ($path -eq "/export-github") {
                if ($method -ne "POST") {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                } else {
                    $kitDir = Export-GhostGitHubKit
                    if ($kitDir) {
                        Write-Host "[GHOST] Cartella GitHub (14 file) creata -> $kitDir" -ForegroundColor Green
                        Send-Json $response @{ ok = $true; path = $kitDir; files = 13 }
                    } else {
                        Send-Json $response @{ ok = $false; error = "export_failed" } 500
                    }
                }
            }
            elseif ($path -eq "/open") {
                if ($method -ne "POST") {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                } else {
                    $nStr = $request.QueryString["n"]
                    $n = 0
                    if ([int]::TryParse($nStr, [ref]$n) -and $n -ge 0 -and $n -le 9) {
                        [GhostWinController]::OpenSlot($n)
                        Write-Host ("[GHOST] Barra -> Win + " + $n) -ForegroundColor Red
                        Send-Json $response @{ ok = $true; slot = $n }
                    } else {
                        Send-Json $response @{ ok = $false } 400
                    }
                }
            }
            elseif ($path -eq "/action") {
                if ($method -ne "POST") {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                } else {
                    $act = $request.QueryString["name"]
                    $ok = $false
                    $tgtBefore = [GhostWinController]::GetTargetWindowTitle()
                    switch ($act) {
                        "minimize"   { $ok = [GhostWinController]::MinimizeActive() }
                        "maximize"   { $ok = [GhostWinController]::ToggleMaximizeActive() }
                        "desktop"    { [GhostWinController]::ShowDesktop(); $ok = $true }
                        "switch"     { [GhostWinController]::SwitchWindow(); $ok = $true }
                        "taskview"   { [GhostWinController]::TaskView(); $ok = $true }
                        "snap_left"  { $ok = [GhostWinController]::SnapLeft() }
                        "snap_right" { $ok = [GhostWinController]::SnapRight() }
                        "close"      { $ok = [GhostWinController]::CloseActive() }
                        "vol_up"     { [GhostWinController]::SendKey(0xAF, 3, $true); $ok = $true }
                        "vol_down"   { [GhostWinController]::SendKey(0xAE, 3, $true); $ok = $true }
                        "vol_mute"   { [GhostWinController]::SendKey(0xAD, 1, $true); $ok = $true }
                        "media_play" { [GhostWinController]::SendKey(0xB3, 1, $true); $ok = $true }
                        "media_next" { [GhostWinController]::SendKey(0xB0, 1, $true); $ok = $true }
                        "media_prev" { [GhostWinController]::SendKey(0xB1, 1, $true); $ok = $true }
                        "screenshot" { [GhostWinController]::Screenshot(); $ok = $true }
                        "copy"       { $ok = [GhostWinController]::CtrlCombo(0x43) }
                        "paste"      { $ok = [GhostWinController]::CtrlCombo(0x56) }
                        "undo"       { $ok = [GhostWinController]::CtrlCombo(0x5A) }
                        "save"       { $ok = [GhostWinController]::CtrlCombo(0x53) }
                        "lock"       { $ok = [GhostWinController]::LockPC() }
                    }
                    $tgtLog = if ($tgtBefore) { " [Target: $tgtBefore]" } else { "" }
                    Write-Host ("[GHOST] Azione -> " + $act + $tgtLog) -ForegroundColor White
                    Send-Json $response @{
                        ok = $ok
                        action = $act
                        targetWindow = [GhostWinController]::GetTargetWindowTitle()
                    }
                }
            }
            elseif ($path -eq "/launch") {
                if ($method -ne "POST") {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                } else {
                    $app = $request.QueryString["app"]
                    $ok = $true
                    try {
                        switch ($app) {
                            "word"     { Start-Process "winword" }
                            "explorer" { Start-Process "explorer.exe" }
                            "notepad"  { Start-Process "notepad.exe" }
                            "calc"     { Start-Process "calc.exe" }
                            "edge"     { Start-Process "msedge.exe" }
                            "settings" { Start-Process "ms-settings:" }
                            default    { $ok = $false }
                        }
                        Write-Host ("[GHOST] Avvio App -> " + $app) -ForegroundColor Red
                    } catch {
                        $ok = $false
                    }
                    Send-Json $response @{ ok = $ok; app = $app }
                }
            }
            elseif ($path -eq "/sysinfo" -and $method -eq "GET") {
                $ramTotal = $null; $ramFree = $null; $ramPct = $null
                $battPct = $null; $battChg = $false
                try {
                    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
                    if ($os) {
                        $ramTotal = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
                        $ramFree  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
                        $ramPct   = [math]::Round((($os.TotalVisibleMemorySize - $os.FreePhysicalMemory) / $os.TotalVisibleMemorySize) * 100, 0)
                    }
                    $batt = Get-CimInstance Win32_Battery -ErrorAction SilentlyContinue | Select-Object -First 1
                    if ($batt) {
                        $battPct = $batt.EstimatedChargeRemaining
                        $battChg = ($batt.BatteryStatus -eq 2 -or $batt.BatteryStatus -ge 6)
                    }
                } catch {}
                $winTitle = [GhostWinController]::GetTargetWindowTitle()
                Send-Json $response @{
                    ok = $true
                    ramTotalGB = $ramTotal
                    ramFreeGB = $ramFree
                    ramUsedPct = $ramPct
                    batteryPct = $battPct
                    batteryCharging = $battChg
                    activeWindow = $winTitle
                    targetWindow = $winTitle
                }
            }
            elseif ($path -eq "/clipboard" -and $method -eq "GET") {
                $clip = ""
                try {
                    $clip = Get-Clipboard -Raw -ErrorAction SilentlyContinue
                    if ($null -eq $clip) { $clip = "" }
                } catch {}
                Send-Json $response @{ ok = $true; text = $clip }
            }
            elseif ($path -eq "/setclipboard") {
                if ($method -ne "POST") {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                } else {
                    $ok = $false
                    try {
                        $reader = New-Object System.IO.StreamReader($request.InputStream, [System.Text.Encoding]::UTF8)
                        $body = $reader.ReadToEnd()
                        $reader.Close()
                        if ($null -ne $body) {
                            Set-Clipboard -Value $body
                            $ok = $true
                        }
                    } catch {}
                    Send-Json $response @{ ok = $ok }
                }
            }
            elseif ($path -eq "/state") {
                if ($method -eq "GET") {
                    Set-SecurityHeaders $response
                    $response.ContentType = "application/json; charset=utf-8"
                    $rawState = $null
                    if (Test-Path -LiteralPath $dataFilePath) {
                        try {
                            $candidate = [System.IO.File]::ReadAllText($dataFilePath, [System.Text.Encoding]::UTF8)
                            if (-not [string]::IsNullOrWhiteSpace($candidate) -and $candidate.Trim().StartsWith("{")) {
                                $rawState = $candidate
                            }
                        } catch {}
                    }
                    if ($null -ne $rawState) {
                        $response.Headers["X-Ghost-State-Source"] = "file"
                        $bytes = [System.Text.Encoding]::UTF8.GetBytes($rawState)
                    } else {
                        $response.Headers["X-Ghost-State-Source"] = "none"
                        $bytes = [System.Text.Encoding]::UTF8.GetBytes('{"_empty":true}')
                    }
                    $response.StatusCode = 200
                    $response.ContentLength64 = $bytes.Length
                    $response.OutputStream.Write($bytes, 0, $bytes.Length)
                }
                elseif ($method -eq "POST") {
                    $reader = New-Object System.IO.StreamReader($request.InputStream, [System.Text.Encoding]::UTF8)
                    $body = $reader.ReadToEnd()
                    $reader.Close()
                    if (Save-StateFile $body) {
                        Send-Json $response @{ ok = $true; saved = $true; file = "ghost_data.json" }
                    } else {
                        Send-Json $response @{ ok = $false; error = "invalid_state_payload" } 400
                    }
                }
                else {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                }
            }
            elseif ($path -eq "/shutdown") {
                if ($method -ne "POST") {
                    Send-Json $response @{ ok = $false; error = "method_not_allowed" } 405
                } else {
                    Send-Json $response @{ ok = $true; shutdown = $true }
                    $running = $false
                    Write-Host "[GHOST] Spegnimento richiesto dall'utente." -ForegroundColor Gray
                }
            }
            else {
                Send-Json $response @{ ok = $false; error = "not_found" } 404
            }
        } catch {
            try { Send-Json $response @{ ok = $false; error = "internal_error" } 500 } catch {}
        } finally {
            try { $response.Close() } catch {}
        }
    }
} finally {
    try { $listener.Stop() } catch {}
    try { $listener.Close() } catch {}
}
