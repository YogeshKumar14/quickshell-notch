#!/usr/bin/env python3
"""
scan_wallpapers.py — Wallpaper Directory Scanner & Thumbnail Generator.

Features:
  - Directory-mtime + file-stat JSON index caching in ~/.cache/quickshell/thumbs/
  - Lazy Pillow (PIL) import so cache hits avoid ~108ms C-extension startup cost
  - Multi-threaded LANCZOS thumbnail generation on cache misses
"""

import hashlib
import json
import os
import sys

CORE_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "core")

THUMB_DIR = os.path.expanduser("~/.cache/quickshell/thumbs")
THUMB_SIZE = (160, 110)
VALID_EXTS = {".png", ".jpg", ".jpeg", ".webp", ".gif"}
_PIL_IMAGE = None


def _get_pil_image():
    global _PIL_IMAGE
    if _PIL_IMAGE is None:
        try:
            from PIL import Image
            _PIL_IMAGE = Image
        except ImportError:
            _PIL_IMAGE = False
    return _PIL_IMAGE or None


def ensure_thumb(full_path: str, orig_mtime: float | None = None) -> str:
    """Return cached JPEG thumbnail path, creating/updating it via Pillow if stale."""
    path_hash = hashlib.md5(full_path.encode()).hexdigest()[:12]
    thumb_path = os.path.join(THUMB_DIR, f"{path_hash}.jpg")

    if os.path.isfile(thumb_path):
        try:
            thumb_stat = os.stat(thumb_path)
            if orig_mtime is None:
                orig_mtime = os.stat(full_path).st_mtime
            if thumb_stat.st_mtime >= orig_mtime and thumb_stat.st_size > 0:
                return thumb_path
        except OSError:
            pass

    image_cls = _get_pil_image()
    if image_cls is None:
        return full_path

    tmp_path = f"{thumb_path}.{os.getpid()}_{hash(full_path) & 0xffffffff}.tmp"
    try:
        with image_cls.open(full_path) as img:
            img.thumbnail(THUMB_SIZE, image_cls.LANCZOS)
            if img.mode in ("RGBA", "P", "LA"):
                bg = image_cls.new("RGB", img.size, (0, 0, 0))
                if img.mode == "P":
                    img = img.convert("RGBA")
                bg.paste(img, mask=img.split()[-1] if "A" in img.mode else None)
                img = bg
            elif img.mode != "RGB":
                img = img.convert("RGB")
            img.save(tmp_path, "JPEG", quality=70, optimize=True)
        os.replace(tmp_path, thumb_path)
        return thumb_path
    except Exception:
        try:
            if os.path.exists(tmp_path):
                os.unlink(tmp_path)
        except OSError:
            pass
        return full_path


def process_wallpaper(item: tuple[str, str, str, str, float]) -> dict:
    name, entry, full_path, folder_name, mtime = item
    return {
        "name": name,
        "filename": entry,
        "path": full_path,
        "thumb": ensure_thumb(full_path, mtime),
        "folder": folder_name,
    }


def _cache_file_for(dirs: list[str]) -> str:
    key = hashlib.md5("|".join(dirs).encode()).hexdigest()[:12]
    return os.path.join(THUMB_DIR, f"index_{key}.json")


def scan_data(target_dir: str = "") -> list[dict]:
    os.makedirs(THUMB_DIR, exist_ok=True)
    home = os.path.expanduser("~")
    if target_dir:
        dirs = [os.path.expanduser(target_dir)]
    else:
        dirs = [
            os.path.join(home, "Pictures", "Wallpapers"),
            os.path.join(home, "Pictures", "WallpaperMinimal"),
            os.path.join(home, "Pictures"),
        ]

    dir_mtimes = {}
    for d in dirs:
        try:
            dir_mtimes[d] = os.stat(d).st_mtime_ns
        except OSError:
            dir_mtimes[d] = -1

    index_path = _cache_file_for(dirs)
    try:
        if os.path.isfile(index_path):
            with open(index_path, "r", encoding="utf-8") as f:
                cached = json.load(f)
            if isinstance(cached, dict) and cached.get("dir_mtimes") == dir_mtimes:
                items = cached.get("wallpapers", [])
                if all(os.path.isfile(w["thumb"]) for w in items):
                    return items
    except Exception:
        pass

    items_to_process: list[tuple[str, str, str, str, float]] = []
    seen: set[str] = set()

    for d in dirs:
        if not os.path.isdir(d):
            continue
        folder_name = os.path.basename(d)
        with os.scandir(d) as it:
            for entry in it:
                if not entry.is_file():
                    continue
                ext = os.path.splitext(entry.name)[1].lower()
                if ext in VALID_EXTS:
                    full_path = entry.path
                    if full_path not in seen:
                        seen.add(full_path)
                        name = os.path.splitext(entry.name)[0].replace("-", " ").replace("_", " ").title()
                        try:
                            mtime = entry.stat().st_mtime
                        except OSError:
                            mtime = 0.0
                        items_to_process.append((name, entry.name, full_path, folder_name, mtime))

    from concurrent.futures import ThreadPoolExecutor
    workers = min(4, os.cpu_count() or 1)
    with ThreadPoolExecutor(max_workers=workers) as executor:
        wallpapers = list(executor.map(process_wallpaper, items_to_process))

    wallpapers.sort(key=lambda x: x["name"].lower())
    try:
        if CORE_DIR not in sys.path:
            sys.path.insert(0, CORE_DIR)
        from atomic_write import atomic_write
        atomic_write(index_path, json.dumps({"dir_mtimes": dir_mtimes, "wallpapers": wallpapers}))
    except Exception:
        pass
    return wallpapers


def scan(target_dir: str = "") -> None:
    print(json.dumps(scan_data(target_dir)))


if __name__ == "__main__":
    scan(sys.argv[1] if len(sys.argv) > 1 else "")
