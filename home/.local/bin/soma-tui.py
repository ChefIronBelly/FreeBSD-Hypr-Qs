#!/usr/bin/env python3.12
"""cmus/mocp-style ncurses wrapper for somafm.sh + local queue via mpv & mpv-mpris."""

from __future__ import annotations

import argparse
import curses
import json
import os
import shutil
import signal
import socket
import subprocess
import sys
import time
from dataclasses import asdict, dataclass
from pathlib import Path
from typing import Any

XDG_CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache"))
XDG_STATE = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local" / "state"))

SOMA_SH = Path(__file__).resolve().with_name("somafm.sh")
CACHE_FILE = XDG_CACHE / "somafm" / "channels.json"
STATE_FILE = XDG_STATE / "soma-tui" / "state.json"
MUSIC_DIR = Path(os.environ.get("MUSIC_DIR", Path.home() / "Music"))
IPC_SOCK = Path(os.environ.get("SOMA_MPV_SOCK", "/tmp/soma_mpv.sock"))
MPRIS_SO = Path(os.environ.get("MPV_MPRIS_SO", "/usr/local/etc/mpv/scripts/mpris.so"))

AUDIO_EXTS = frozenset({".mp3", ".flac", ".ogg", ".opus", ".m4a", ".wav", ".aac", ".wma"})

C_HEADER = 1
C_SELECTED = 2
C_STATUS = 3
C_PLAYING = 4
C_DIM = 5


@dataclass
class DaemonState:
    pid: int | None = None
    kind: str = ""  # "stream" | "local" | ""
    label: str = "Stopped"
    channel_id: str = ""
    queue: list[str] | None = None
    auto_advance: bool = True


def pid_alive(pid: int | None) -> bool:
    if not pid or pid <= 0:
        return False
    try:
        os.kill(pid, 0)
        return True
    except ProcessLookupError:
        return False
    except PermissionError:
        return True


def load_state() -> DaemonState:
    if not STATE_FILE.exists():
        return DaemonState()
    try:
        raw = json.loads(STATE_FILE.read_text(encoding="utf-8"))
        return DaemonState(
            pid=raw.get("pid"),
            kind=raw.get("kind", ""),
            label=raw.get("label", "Stopped"),
            channel_id=raw.get("channel_id", ""),
            queue=raw.get("queue"),
            auto_advance=bool(raw.get("auto_advance", True)),
        )
    except (OSError, json.JSONDecodeError, TypeError):
        return DaemonState()


def save_state(state: DaemonState) -> None:
    STATE_FILE.parent.mkdir(parents=True, exist_ok=True)
    tmp = STATE_FILE.with_suffix(".tmp")
    tmp.write_text(json.dumps(asdict(state), indent=2), encoding="utf-8")
    tmp.replace(STATE_FILE)


class MPVDaemonClient:
    def __init__(self, sock_path: Path = IPC_SOCK) -> None:
        self.sock_path = sock_path
        self.state = load_state()

    def ipc(self, command: list[Any]) -> Any:
        if not self.sock_path.exists():
            return None
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as sock:
                sock.settimeout(0.5)
                sock.connect(str(self.sock_path))
                sock.sendall((json.dumps({"command": command}) + "\n").encode("utf-8"))
                buf = b""
                deadline = time.monotonic() + 0.5
                while time.monotonic() < deadline:
                    chunk = sock.recv(4096)
                    if not chunk:
                        break
                    buf += chunk
                    while b"\n" in buf:
                        line, buf = buf.split(b"\n", 1)
                        if not line.strip():
                            continue
                        msg = json.loads(line.decode("utf-8", errors="replace"))
                        if "error" in msg:
                            return msg.get("data") if msg.get("error") == "success" else None
        except (OSError, json.JSONDecodeError):
            return None
        return None

    def is_running(self) -> bool:
        if self.sock_path.exists():
            if self.ipc(["get_property", "idle-active"]) is not None:
                return True
        return False

    def _spawn_daemon(self, targets: list[str], kind: str, label: str, channel_id: str = "") -> None:
        self.stop_daemon()
        self.sock_path.unlink(missing_ok=True)

        cmd = [
            "mpv",
            "--no-video",
            "--no-terminal",
            "--quiet",
            "--idle=no",
            f"--input-ipc-server={self.sock_path}",
            f"--loop-playlist={'inf' if (kind == 'local' and self.state.auto_advance) else 'no'}",
        ]
        if kind == "stream":
            cmd.append(f"--force-media-title={label}")
        if MPRIS_SO.exists():
            cmd.append(f"--script={MPRIS_SO}")
        cmd.extend(targets)

        proc = subprocess.Popen(
            cmd,
            stdin=subprocess.DEVNULL,
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            start_new_session=True,
            close_fds=True,
        )

        deadline = time.monotonic() + 2.0
        while time.monotonic() < deadline and not self.sock_path.exists():
            if proc.poll() is not None:
                break
            time.sleep(0.05)

        self.state = DaemonState(
            pid=proc.pid,
            kind=kind,
            label=label,
            channel_id=channel_id,
            queue=targets if kind == "local" else None,
            auto_advance=self.state.auto_advance,
        )
        save_state(self.state)

    def play_stream(self, url: str, title: str, channel_id: str) -> None:
        self._spawn_daemon([url], kind="stream", label=f"SomaFM: {title}", channel_id=channel_id)

    def play_local_queue(self, paths: list[str], start_label: str) -> None:
        if not paths:
            return
        self._spawn_daemon(paths, kind="local", label=start_label)

    def stop_daemon(self) -> None:
        if self.is_running():
            self.ipc(["quit"])
            deadline = time.monotonic() + 1.0
            while time.monotonic() < deadline and self.sock_path.exists():
                time.sleep(0.05)
        if pid_alive(self.state.pid):
            try:
                os.kill(self.state.pid, signal.SIGTERM)
            except ProcessLookupError:
                pass
        self.sock_path.unlink(missing_ok=True)
        self.state = DaemonState(auto_advance=self.state.auto_advance)
        save_state(self.state)

    def toggle_pause(self) -> None:
        if self.is_running():
            self.ipc(["cycle", "pause"])

    def adjust_volume(self, delta: int) -> None:
        if self.is_running():
            self.ipc(["add", "volume", delta])

    def seek(self, seconds: int) -> None:
        if self.is_running():
            self.ipc(["seek", seconds, "relative"])

    def next_track(self) -> None:
        if self.is_running():
            self.ipc(["playlist-next", "weak"])

    def prev_track(self) -> None:
        if self.is_running():
            self.ipc(["playlist-prev", "weak"])

    def toggle_auto_advance(self) -> None:
        self.state.auto_advance = not self.state.auto_advance
        save_state(self.state)
        if self.is_running() and self.state.kind == "local":
            self.ipc(["set_property", "loop-playlist", "inf" if self.state.auto_advance else "no"])

    def status(self) -> dict[str, Any]:
        if not self.is_running():
            return {
                "running": False,
                "paused": False,
                "title": "Stopped",
                "kind": "",
                "vol": None,
                "pos": None,
                "dur": None,
                "pl_pos": None,
                "pl_len": None,
            }
        paused = bool(self.ipc(["get_property", "pause"]))
        meta = self.ipc(["get_property", "metadata"]) or {}
        icy = meta.get("icy-title") if isinstance(meta, dict) else None
        if icy:
            title = str(icy)
        else:
            title = self.ipc(["get_property", "media-title"]) or self.state.label
        vol = self.ipc(["get_property", "volume"])
        pos = self.ipc(["get_property", "time-pos"])
        dur = self.ipc(["get_property", "duration"])
        pl_pos = self.ipc(["get_property", "playlist-pos"])
        pl_len = self.ipc(["get_property", "playlist-count"])
        return {
            "running": True,
            "paused": paused,
            "title": str(title),
            "kind": self.state.kind,
            "vol": round(vol) if isinstance(vol, (int, float)) else None,
            "pos": pos if isinstance(pos, (int, float)) else None,
            "dur": dur if isinstance(dur, (int, float)) else None,
            "pl_pos": (pl_pos + 1) if isinstance(pl_pos, int) and pl_pos >= 0 else None,
            "pl_len": pl_len if isinstance(pl_len, int) and pl_len > 0 else None,
        }


def load_somafm_channels(force_refresh: bool = False) -> list[dict[str, str]]:
    if SOMA_SH.exists():
        cmd = [str(SOMA_SH), "refresh" if force_refresh else "list"]
        subprocess.run(cmd, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, check=False)
    if not CACHE_FILE.exists():
        return []
    try:
        data = json.loads(CACHE_FILE.read_text(encoding="utf-8"))
    except (OSError, json.JSONDecodeError):
        return []

    channels: list[dict[str, str]] = []
    for ch in data.get("channels", []):
        playlists = ch.get("playlists", [])
        pls_url = None
        for fmt in ("mp3", "aac"):
            for quality in ("highest", "high", "low"):
                match = next(
                    (p.get("url") for p in playlists if p.get("format") == fmt and p.get("quality") == quality),
                    None,
                )
                if match:
                    pls_url = match
                    break
            if pls_url:
                break
        if not pls_url and playlists:
            pls_url = playlists[0].get("url")
        if pls_url:
            channels.append({
                "id": str(ch.get("id", "")),
                "title": str(ch.get("title", "")),
                "desc": str(ch.get("description", "")),
                "url": str(pls_url),
            })
    channels.sort(key=lambda c: c["title"].lower())
    return channels


def scan_local_music(root: Path) -> list[dict[str, str]]:
    if not root.exists():
        return []
    tracks: list[dict[str, str]] = []
    for p in sorted(root.rglob("*")):
        if p.is_file() and p.suffix.lower() in AUDIO_EXTS:
            tracks.append({"name": str(p.relative_to(root)), "path": str(p)})
    return tracks


def resolve_pls_url(pls_url: str) -> str:
    if not shutil.which("curl"):
        return pls_url
    try:
        out = subprocess.check_output(["curl", "-fsSL", pls_url], timeout=5).decode("utf-8", errors="replace")
        for line in out.splitlines():
            if line.startswith("File1="):
                return line.split("=", 1)[1].strip().rstrip("\r")
    except Exception:
        pass
    return pls_url


def fmt_time(sec: float | None) -> str:
    if sec is None:
        return "--:--"
    mins, secs = divmod(int(sec), 60)
    return f"{mins:02d}:{secs:02d}"


def put_line(stdscr: Any, y: int, text: str, width: int, attr: int = 0) -> None:
    if width <= 1 or y < 0:
        return
    limit = width - 1
    try:
        stdscr.hline(y, 0, ord(" "), width, attr)
        stdscr.addnstr(y, 0, text[:limit], limit, attr)
    except curses.error:
        pass


def draw(
    stdscr: Any,
    client: MPVDaemonClient,
    tab: int,
    channels: list[dict[str, str]],
    tracks: list[dict[str, str]],
    idx: int,
    scroll: int,
    search: str,
    search_mode: bool,
) -> tuple[list[dict[str, str]], int, int]:
    stdscr.erase()
    h, w = stdscr.getmaxyx()
    if h < 4 or w < 10:
        put_line(stdscr, 0, "Terminal too small", w, curses.color_pair(C_HEADER))
        stdscr.refresh()
        return [], 0, 0

    tab_stream = "[1: SomaFM]" if tab == 0 else " 1: SomaFM "
    tab_local = "[2: Local]" if tab == 1 else " 2: Local "
    mpris_flag = "on" if MPRIS_SO.exists() else "off"
    auto_flag = "on" if client.state.auto_advance else "off"
    header = f" {tab_stream} {tab_local} | mpris:{mpris_flag} auto:{auto_flag} | q:detach X:stop r:refresh /:filter"
    put_line(stdscr, 0, header, w, curses.color_pair(C_HEADER) | curses.A_BOLD)

    raw_items = channels if tab == 0 else tracks
    if search:
        q = search.lower()
        if tab == 0:
            items = [c for c in raw_items if q in c["title"].lower() or q in c["id"].lower() or q in c["desc"].lower()]
        else:
            items = [t for t in raw_items if q in t["name"].lower()]
    else:
        items = raw_items

    list_h = max(1, h - 4)
    if items:
        idx = max(0, min(idx, len(items) - 1))
        scroll = min(max(scroll, idx - list_h + 1), idx)
    else:
        idx = scroll = 0

    for row in range(list_h):
        i = scroll + row
        if i >= len(items):
            break
        item = items[i]
        line = f" {item['title']:<24} — {item['desc']}" if tab == 0 else f" {item['name']}"
        attr = curses.color_pair(C_SELECTED) | curses.A_BOLD if i == idx else curses.A_NORMAL
        put_line(stdscr, 1 + row, line, w, attr)

    if not items:
        put_line(stdscr, 1, " No items found. Press 'r' to refresh or check MUSIC_DIR.", w, curses.color_pair(C_DIM))

    div_y = h - 3
    if search_mode:
        put_line(stdscr, div_y, f" /{search}_", w, curses.color_pair(C_HEADER))
    else:
        hint = " Enter:play Space:pause n/p:queue a:auto s:stop +/-:vol [/]:seek"
        put_line(stdscr, div_y, hint, w, curses.color_pair(C_DIM))

    st = client.status()
    state_tag = "PAUSED " if st["paused"] else ("PLAYING" if st["running"] else "STOPPED")
    vol_str = f"vol:{st['vol']}%" if st["vol"] is not None else "vol:--"
    q_str = f"q:{st['pl_pos']}/{st['pl_len']}" if st["pl_pos"] and st["pl_len"] else ""
    t_str = f"{fmt_time(st['pos'])}/{fmt_time(st['dur'])}" if st["dur"] else fmt_time(st["pos"])

    put_line(
        stdscr,
        h - 2,
        f" [{state_tag}] {st['title']}",
        w,
        curses.color_pair(C_PLAYING if st["running"] else C_STATUS) | curses.A_BOLD,
    )
    put_line(
        stdscr,
        h - 1,
        f" {t_str}  {q_str}  |  {vol_str}",
        w,
        curses.color_pair(C_STATUS),
    )
    stdscr.refresh()
    return items, idx, scroll


def tui_main(stdscr: Any) -> None:
    curses.curs_set(0)
    curses.use_default_colors()
    stdscr.nodelay(True)
    stdscr.timeout(250)

    curses.init_pair(C_HEADER, curses.COLOR_CYAN, -1)
    curses.init_pair(C_SELECTED, curses.COLOR_BLACK, curses.COLOR_CYAN)
    curses.init_pair(C_STATUS, curses.COLOR_WHITE, curses.COLOR_BLUE)
    curses.init_pair(C_PLAYING, curses.COLOR_BLACK, curses.COLOR_GREEN)
    curses.init_pair(C_DIM, curses.COLOR_WHITE, -1)

    client = MPVDaemonClient()
    channels = load_somafm_channels(force_refresh=False)
    tracks = scan_local_music(MUSIC_DIR)

    tab = 1 if (client.state.kind == "local" and tracks) else 0
    idx = scroll = 0
    search = ""
    search_mode = False

    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))

    while True:
        items, idx, scroll = draw(stdscr, client, tab, channels, tracks, idx, scroll, search, search_mode)
        ch = stdscr.getch()
        if ch == -1:
            continue

        if search_mode:
            if ch in (10, 13, 27):
                search_mode = False
            elif ch in (curses.KEY_BACKSPACE, 127, 8):
                search = search[:-1]
            elif 32 <= ch <= 126:
                search += chr(ch)
            continue

        match ch:
            case c if c in (ord("q"), ord("Q")):
                break  # detach; mpv daemon keeps playing
            case c if c == ord("X"):
                client.stop_daemon()
                break
            case c if c == ord("1"):
                tab = idx = scroll = 0
                search = ""
            case c if c == ord("2"):
                tab, idx, scroll, search = 1, 0, 0, ""
            case c if c in (curses.KEY_UP, ord("k")):
                idx = max(0, idx - 1)
            case c if c in (curses.KEY_DOWN, ord("j")):
                idx = min(max(0, len(items) - 1), idx + 1)
            case curses.KEY_PPAGE:
                idx = max(0, idx - 10)
            case curses.KEY_NPAGE:
                idx = min(max(0, len(items) - 1), idx + 10)
            case c if c in (10, 13) and items:
                item = items[idx]
                if tab == 0:
                    url = resolve_pls_url(item["url"])
                    client.play_stream(url, item["title"], item["id"])
                else:
                    queue = [t["path"] for t in items[idx:]]
                    client.play_local_queue(queue, item["name"])
            case c if c == ord(" "):
                client.toggle_pause()
            case c if c == ord("n"):
                client.next_track()
            case c if c == ord("p"):
                client.prev_track()
            case c if c == ord("a"):
                client.toggle_auto_advance()
            case c if c == ord("s"):
                client.stop_daemon()
            case c if c in (ord("+"), ord("=")):
                client.adjust_volume(5)
            case c if c == ord("-"):
                client.adjust_volume(-5)
            case c if c == ord("]"):
                client.seek(10)
            case c if c == ord("["):
                client.seek(-10)
            case c if c == ord("/"):
                search_mode = True
            case c if c == ord("r"):
                if tab == 0:
                    channels = load_somafm_channels(force_refresh=True)
                else:
                    tracks = scan_local_music(MUSIC_DIR)


def main() -> None:
    parser = argparse.ArgumentParser(description="SomaFM & local mpv TUI daemon wrapper")
    parser.add_argument("command", nargs="?", choices=["status", "stop", "play", "pick"])
    parser.add_argument("target", nargs="?", help="SomaFM channel id or title")
    args = parser.parse_args()

    client = MPVDaemonClient()
    if args.command == "stop":
        client.stop_daemon()
        return
    if args.command == "status":
        st = client.status()
        state = "PAUSED" if st["paused"] else ("PLAYING" if st["running"] else "STOPPED")
        print(f"[{state}] {st['title']}")
        return
    if args.command in ("play", "pick"):
        channels = load_somafm_channels(force_refresh=False)
        chosen = None
        if args.command == "play" and args.target:
            q = args.target.lower()
            chosen = next(
                (c for c in channels if c["id"].lower() == q or c["title"].lower() == q),
                None,
            )
        if chosen is None and channels:
            for i, ch in enumerate(channels, 1):
                print(f"{i:2d}) {ch['id']:<16} {ch['title']}")
            try:
                raw = input("Channel # or id (Enter to cancel): ").strip()
            except (EOFError, KeyboardInterrupt):
                return
            if not raw:
                return
            if raw.isdigit():
                pos = int(raw) - 1
                if 0 <= pos < len(channels):
                    chosen = channels[pos]
            else:
                chosen = next((c for c in channels if c["id"].lower() == raw.lower()), None)
        if chosen:
            client.play_stream(resolve_pls_url(chosen["url"]), chosen["title"], chosen["id"])
            print(f"Playing SomaFM: {chosen['title']}")
        return

    curses.wrapper(tui_main)


if __name__ == "__main__":
    main()
