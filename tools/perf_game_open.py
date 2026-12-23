"""Runs tools/perf_game_open.gd for each game on a hidden Windows desktop: nothing appears on the
owner's screen, and an own APPDATA folder keeps his saves untouched.
    python tools/perf_game_open.py air_hockey tictactoe [--runs 3] [--size 405x720] [-- tap_skip]
"""
import argparse
import ctypes
import ctypes.wintypes as w
import os
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import hub

OUT = Path("D:/code/worktrees/_perf_game_open")


class STARTUPINFO(ctypes.Structure):
    _fields_ = [("cb", w.DWORD), ("lpReserved", w.LPWSTR), ("lpDesktop", w.LPWSTR), ("lpTitle", w.LPWSTR),
                ("dwX", w.DWORD), ("dwY", w.DWORD), ("dwXSize", w.DWORD), ("dwYSize", w.DWORD),
                ("dwXCountChars", w.DWORD), ("dwYCountChars", w.DWORD), ("dwFillAttribute", w.DWORD),
                ("dwFlags", w.DWORD), ("wShowWindow", w.WORD), ("cbReserved2", w.WORD),
                ("lpReserved2", ctypes.c_void_p), ("hStdInput", w.HANDLE), ("hStdOutput", w.HANDLE),
                ("hStdError", w.HANDLE)]


class PROCESS_INFORMATION(ctypes.Structure):
    _fields_ = [("hProcess", w.HANDLE), ("hThread", w.HANDLE), ("dwProcessId", w.DWORD), ("dwThreadId", w.DWORD)]


def run_hidden(cmd: str, timeout: int = 60) -> int | None:
    """Its exit code; None when we ended it (its own process only) after `timeout` seconds."""
    u, k = ctypes.WinDLL("user32"), ctypes.WinDLL("kernel32", use_last_error=True)
    u.CreateDesktopW.restype = w.HANDLE
    k.WaitForSingleObject.argtypes = [w.HANDLE, w.DWORD]
    k.GetExitCodeProcess.argtypes = [w.HANDLE, ctypes.POINTER(w.DWORD)]
    k.TerminateProcess.argtypes = [w.HANDLE, w.UINT]
    desk = u.CreateDesktopW("hub_perf", None, None, 0, 0x10000000, None)
    si, pi = STARTUPINFO(), PROCESS_INFORMATION()
    si.cb, si.lpDesktop = ctypes.sizeof(si), "hub_perf"
    if not k.CreateProcessW(None, ctypes.create_unicode_buffer(cmd), None, None, False, 0x08000000, None, str(hub.ROOT),
                            ctypes.byref(si), ctypes.byref(pi)):
        raise ctypes.WinError(ctypes.get_last_error())
    ended = k.WaitForSingleObject(pi.hProcess, timeout * 1000) == 0
    code = w.DWORD()
    if ended:
        k.GetExitCodeProcess(pi.hProcess, ctypes.byref(code))
    else:
        k.TerminateProcess(pi.hProcess, 1)
    u.CloseDesktop(w.HANDLE(desk))
    return code.value if ended else None


def main() -> None:
    p = argparse.ArgumentParser()
    p.add_argument("ids", nargs="+")
    p.add_argument("--runs", type=int, default=3)
    p.add_argument("--size", default="405x720")
    p.add_argument("--script", default="res://tools/perf_game_open.gd")
    argv = sys.argv[1:]
    extra = argv[argv.index("--") + 1:] if "--" in argv else []
    a = p.parse_args(argv[:argv.index("--")] if "--" in argv else argv)
    OUT.mkdir(parents=True, exist_ok=True)
    os.environ["APPDATA"] = str(OUT / "appdata")
    (OUT / "appdata").mkdir(exist_ok=True)
    hub.ensure_cache()
    exe = hub.godot().replace("_console.exe", ".exe")   # the console one only wraps this: ending it would leave the game running
    for n in range(a.runs):
        for gid in a.ids:
            log = OUT / f"{gid}.log"
            log.unlink(missing_ok=True)
            cmd = (f'"{exe}" --path "{hub.ROOT}" --resolution {a.size} --rendering-method forward_plus '
                   f'--log-file "{log}" --script {a.script} -- {gid} {" ".join(extra)}')
            t = time.time()
            with hub.GodotLock():
                code = run_hidden(cmd, 100)
            text = log.read_text(encoding="utf-8", errors="replace") if log.exists() else ""
            lines = [l for l in text.splitlines() if l.startswith(("PERF", "TEST")) or "SCRIPT ERROR" in l or l.startswith("ERROR")]
            if not lines:
                (OUT / f"{gid}.{int(t)}.bad.log").write_text(text, encoding="utf-8")   # kept: died or hung
            print(f"run {n + 1} ({time.time() - t:.0f} s{', TIMED OUT' if code is None else f', exit {code:#x}' if code else ''}):", *(lines[:20] or ["no output"]), sep="\n  ", flush=True)


if __name__ == "__main__":
    main()
