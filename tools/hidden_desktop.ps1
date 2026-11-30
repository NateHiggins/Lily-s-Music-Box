# Starts a windowed Godot run on its own Windows desktop, one nobody is looking at.
# A window there cannot move the owner's cursor (SetCursorPos needs the input desktop),
# cannot take focus and cannot cover anything. It CAN clip her cursor: ClipCursor needs
# only the shared window station, and Godot clips to its window whenever a test captures
# or confines the mouse (Lily 2026-11-30: windowed tests stopped her mouse crossing the
# screen). So while the hidden Godot runs, a watcher releases any clip that lies inside
# a window on the hidden desktop and leaves every other clip alone. Set
# ORISON_VISIBLE_GODOT=1 to watch a run on the real desktop instead.

if (-not ("Orison.HiddenDesktop" -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using Microsoft.Win32.SafeHandles;

namespace Orison {
    public static class HiddenDesktop {
        const uint GENERIC_ALL = 0x10000000, GENERIC_WRITE = 0x40000000;
        const uint FILE_SHARE_READ = 1, FILE_SHARE_WRITE = 2, CREATE_ALWAYS = 2, OPEN_EXISTING = 3;
        const uint STARTF_USESTDHANDLES = 0x100, CREATE_NO_WINDOW = 0x08000000;

        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        struct STARTUPINFO {
            public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
            public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
            public short wShowWindow, cbReserved2; public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
        }
        [StructLayout(LayoutKind.Sequential)]
        struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }
        [StructLayout(LayoutKind.Sequential)]
        struct SECURITY_ATTRIBUTES { public int nLength; public IntPtr lpSecurityDescriptor; public bool bInheritHandle; }

        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern IntPtr CreateDesktopW(string name, IntPtr device, IntPtr mode, uint flags, uint access, IntPtr attributes);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern bool CreateProcessW(string app, StringBuilder command, IntPtr pa, IntPtr ta, bool inherit, uint flags,
            IntPtr env, string cwd, ref STARTUPINFO si, out PROCESS_INFORMATION pi);
        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
        static extern IntPtr CreateFileW(string path, uint access, uint share, ref SECURITY_ATTRIBUTES sa, uint disposition, uint flags, IntPtr template);
        [DllImport("kernel32.dll", SetLastError = true)]
        static extern bool CloseHandle(IntPtr handle);

        [StructLayout(LayoutKind.Sequential)]
        public struct RECT { public int Left, Top, Right, Bottom; }
        delegate bool EnumWindowsProc(IntPtr hwnd, IntPtr param);
        [DllImport("user32.dll")] static extern bool GetClipCursor(out RECT rect);
        [DllImport("user32.dll")] static extern bool ClipCursor(IntPtr rect);
        [DllImport("user32.dll")] static extern int GetSystemMetrics(int index);
        [DllImport("user32.dll")] static extern bool EnumDesktopWindows(IntPtr desktop, EnumWindowsProc callback, IntPtr param);
        [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr hwnd, out RECT rect);

        // Clips released by the watcher in this runner process, for the run receipt.
        public static int ReleasedClips;

        static bool Inside(RECT inner, RECT outer) {
            return inner.Left >= outer.Left - 1 && inner.Top >= outer.Top - 1
                && inner.Right <= outer.Right + 1 && inner.Bottom <= outer.Bottom + 1;
        }

        // True when the cursor clip lies inside a window on the hidden desktop. Only these
        // runs use that desktop, and the console wrapper's real Godot is a child process
        // with its own pid, so the desktop, not the pid, says whose window it is. A clip
        // any other program set (a fullscreen game of hers, say) is never touched.
        // Every window rectangle seen on the hidden desktop during this runner's life. A
        // clip outlives the Godot that set it, so the rectangles are kept for Settle().
        static readonly System.Collections.Generic.List<RECT> Seen = new System.Collections.Generic.List<RECT>();

        static bool ClippedByGodot(IntPtr desktop, RECT clip) {
            bool ours = false;
            EnumDesktopWindows(desktop, (hwnd, p) => {
                RECT window;
                if (GetWindowRect(hwnd, out window) && window.Right > window.Left) {
                    lock (Seen) { if (!Seen.Contains(window)) Seen.Add(window); }
                    if (Inside(clip, window)) ours = true;
                }
                return true;
            }, IntPtr.Zero);
            return ours || Remembered(clip);
        }

        static bool Remembered(RECT clip) {
            lock (Seen) { foreach (var window in Seen) if (Inside(clip, window)) return true; }
            return false;
        }

        static bool Clipped(out RECT clip) {
            int vx = GetSystemMetrics(76), vy = GetSystemMetrics(77);
            int vr = vx + GetSystemMetrics(78), vb = vy + GetSystemMetrics(79);
            return GetClipCursor(out clip) && (clip.Left > vx || clip.Top > vy || clip.Right < vr || clip.Bottom < vb);
        }

        static void Release() {
            ClipCursor(IntPtr.Zero);
            Interlocked.Increment(ref ReleasedClips);
        }

        static void WatchCursor(IntPtr desktop, Process process) {
            var thread = new Thread(() => {
                try {
                    while (!process.HasExited) {
                        RECT clip;
                        if (Clipped(out clip) && ClippedByGodot(desktop, clip)) Release();
                        Thread.Sleep(10);
                    }
                } catch (InvalidOperationException) { }
            });
            thread.IsBackground = true;
            thread.Start();
        }

        // Called by the runner once Godot has exited: a Godot that quits while it holds the
        // mouse leaves its clip on her screen, with no window left to match it against.
        public static void Settle() {
            for (int i = 0; i < 20; i++) {
                RECT clip;
                if (Clipped(out clip) && Remembered(clip)) Release();
                Thread.Sleep(10);
            }
        }

        static IntPtr Output(string path) {
            var sa = new SECURITY_ATTRIBUTES { nLength = Marshal.SizeOf(typeof(SECURITY_ATTRIBUTES)), bInheritHandle = true };
            var handle = CreateFileW(path, GENERIC_WRITE, FILE_SHARE_READ | FILE_SHARE_WRITE, ref sa, CREATE_ALWAYS, 0, IntPtr.Zero);
            if (handle == new IntPtr(-1)) throw new IOException("cannot open " + path);
            return handle;
        }

        // The desktop handle stays open for the life of the calling runner on purpose.
        public static Process Start(string desktop, string app, string commandLine, string cwd, string stdoutPath, string stderrPath) {
            var name = desktop;
            var desktopHandle = CreateDesktopW(name, IntPtr.Zero, IntPtr.Zero, 0, GENERIC_ALL, IntPtr.Zero);
            if (desktopHandle == IntPtr.Zero)
                throw new InvalidOperationException("CreateDesktop failed: " + Marshal.GetLastWin32Error());
            var stdout = Output(stdoutPath);
            var stderr = Output(stderrPath);
            var si = new STARTUPINFO { cb = Marshal.SizeOf(typeof(STARTUPINFO)), lpDesktop = name,
                dwFlags = (int)STARTF_USESTDHANDLES, hStdOutput = stdout, hStdError = stderr };
            PROCESS_INFORMATION pi;
            var line = new StringBuilder("\"" + app + "\" " + commandLine);
            if (!CreateProcessW(app, line, IntPtr.Zero, IntPtr.Zero, true, CREATE_NO_WINDOW, IntPtr.Zero, cwd, ref si, out pi))
                throw new InvalidOperationException("CreateProcess failed: " + Marshal.GetLastWin32Error());
            var process = Process.GetProcessById(pi.dwProcessId);
            var keep = process.Handle;
            CloseHandle(pi.hThread);
            CloseHandle(pi.hProcess);
            CloseHandle(stdout);
            CloseHandle(stderr);
            WatchCursor(desktopHandle, process);
            return process;
        }
    }
}
'@
}

function Start-OrisonHiddenGodot {
    param([string]$Godot, [string[]]$Arguments, [string]$LogPath, [string]$ErrorPath)
    $quoted = ($Arguments | ForEach-Object { if ($_ -match '\s') { '"' + $_ + '"' } else { $_ } }) -join ' '
    $stdout = [System.IO.Path]::GetFullPath($LogPath)
    $stderr = [System.IO.Path]::GetFullPath($ErrorPath)
    return [Orison.HiddenDesktop]::Start("OrisonGodot", $Godot, $quoted, (Get-Location).Path, $stdout, $stderr)
}

function Test-OrisonHiddenGodot { return $env:ORISON_VISIBLE_GODOT -ne "1" }
