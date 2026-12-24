#!/usr/bin/env python3
import shutil
import subprocess
import sys

CATEGORIES = {
    "powerline": [
        (0xE0B0, "pl-left-hard"),
        (0xE0B1, "pl-left-soft"),
        (0xE0B2, "pl-right-hard"),
        (0xE0B3, "pl-right-soft"),
        (0xE0B4, "pl-round-right"),
        (0xE0B5, "pl-round-right-soft"),
        (0xE0B6, "pl-round-left"),
        (0xE0B7, "pl-round-left-soft"),
        (0xE0C6, "pl-flame-right"),
        (0xE0C7, "pl-flame-left"),
        (0xE0CA, "pl-pixel-left"),
        (0xE0CC, "pl-ice"),
        (0xE0CE, "pl-lego"),
        (0xE0D2, "pl-right-fade"),
        (0xE0D4, "pl-left-fade"),
    ],
    "git": [
        (0xE702, "dev-git"),
        (0xE725, "dev-git-branch"),
        (0xE726, "dev-git-pull-request"),
        (0xE727, "dev-git-merge"),
        (0xE728, "dev-git-compare"),
        (0xE729, "dev-git-commit"),
        (0xF1D3, "fa-git"),
        (0xF408, "oct-repo"),
        (0xF417, "oct-git-branch"),
        (0xF418, "oct-git-commit"),
        (0xF462, "oct-git-pull-request"),
        (0xF02A2, "md-git"),
    ],
    "files": [
        (0xE5FF, "seti-folder"),
        (0xE614, "seti-config"),
        (0xF07B, "fa-folder"),
        (0xF07C, "fa-folder-open"),
        (0xF115, "fa-folder-open-o"),
        (0xF15B, "fa-file"),
        (0xF15C, "fa-file-text"),
        (0xF1C0, "fa-database"),
        (0xF024B, "md-folder"),
        (0xF024C, "md-folder-account"),
        (0xF024D, "md-folder-download"),
        (0xF0770, "md-folder-open"),
    ],
    "system": [
        (0xF00C, "fa-check"),
        (0xF00D, "fa-times"),
        (0xF013, "fa-cog"),
        (0xF021, "fa-refresh"),
        (0xF071, "fa-warning"),
        (0xF0A0, "fa-hdd"),
        (0xF0E7, "fa-bolt"),
        (0xF120, "fa-terminal"),
        (0xF057E, "md-volume-high"),
        (0xF0580, "md-volume-off"),
        (0xF0A8B, "md-chip"),
        (0xF0E42, "md-memory"),
    ],
}


def copy_to_clipboard(text: str) -> bool:
    if shutil.which("wl-copy"):
        subprocess.run(["wl-copy"], input=text.encode("utf-8"), check=True)
        return True
    return False


def list_glyphs(selected_cats: list[str]) -> list[tuple[int, str]]:
    items: list[tuple[int, str]] = []
    idx = 1
    for cat in selected_cats:
        print(f"\n=== {cat} ===")
        for cp, name in CATEGORIES[cat]:
            print(f"{idx:2d}) {chr(cp)}  {cp:05X}  {name}")
            items.append((cp, name))
            idx += 1
    return items


def main() -> None:
    args = sys.argv[1:]
    if args and args[0] in ("-h", "--help"):
        print(f"Usage: {sys.argv[0]} [category...]")
        print("Categories:", ", ".join(CATEGORIES))
        return

    chosen = [a.lower() for a in args if a.lower() in CATEGORIES] or list(CATEGORIES)
    items = list_glyphs(chosen)
    if not items:
        sys.exit(1)

    print()
    try:
        raw = input("Pick number to copy (Enter to quit): ").strip()
    except (EOFError, KeyboardInterrupt):
        return

    if not raw.isdigit():
        return

    pos = int(raw)
    if not (1 <= pos <= len(items)):
        print("Out of range.", file=sys.stderr)
        sys.exit(1)

    cp, name = items[pos - 1]
    glyph = chr(cp)
    if copy_to_clipboard(glyph):
        print(f"Copied {glyph}  (U+{cp:05X}, {name}) via wl-copy")
    else:
        print(f"{glyph}  (U+{cp:05X}, {name}) — wl-copy not found in PATH")


if __name__ == "__main__":
    main()
