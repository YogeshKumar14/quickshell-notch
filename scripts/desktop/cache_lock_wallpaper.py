#!/usr/bin/env python3
"""
cache_lock_wallpaper.py — Pre-generate tiny sharp & pre-blurred lock screen JPEGs.

Eliminates 8K/4K PNG decode freezes and per-frame GPU FastBlur stalls when locking:
  - lock_sharp.jpg: screen-sized JPEG (decodes in ~2ms instead of ~400ms for 8K PNG)
  - lock_blur.jpg:  half-res Gaussian-blurred JPEG (~20KB, 0ms GPU blur cost at lock time)

Prints JSON {"sharp": "<path>", "blur": "<path>", "cached": bool}.
"""

import hashlib
import json
import os
import subprocess
import sys
from pathlib import Path

CACHE_DIR = Path.home() / ".cache" / "quickshell" / "lockscreen"
SHARP_SIZE = (1366, 768)
BLUR_SIZE = (683, 384)
BLUR_RADIUS = 13


def detect_wallpaper() -> str:
    if len(sys.argv) > 1 and sys.argv[1].strip():
        cand = sys.argv[1].strip()
        if os.path.isfile(cand):
            return cand
    try:
        out = subprocess.check_output(
            ["awww", "query"], stderr=subprocess.DEVNULL, text=True, timeout=1.5
        )
        for line in out.splitlines():
            if "image:" in line:
                cand = line.split("image:", 1)[1].strip()
                if os.path.isfile(cand):
                    return cand
    except Exception:
        pass
    cur = Path.home() / ".config" / "quickshell" / "current_wallpaper"
    if cur.is_file():
        cand = cur.read_text(encoding="utf-8", errors="ignore").strip()
        if os.path.isfile(cand):
            return cand
    return ""


def cache_paths(src: str) -> tuple[Path, Path, str]:
    st = os.stat(src)
    sig = f"{src}|{st.st_size}|{st.st_mtime_ns}|{SHARP_SIZE[0]}x{SHARP_SIZE[1]}|r{BLUR_RADIUS}"
    digest = hashlib.sha1(sig.encode("utf-8")).hexdigest()[:16]
    return (
        CACHE_DIR / f"sharp_{digest}.jpg",
        CACHE_DIR / f"blur_{digest}.jpg",
        digest,
    )


def cleanup_old(keep_digest: str) -> None:
    try:
        for f in CACHE_DIR.iterdir():
            if f.is_file() and f.suffix == ".jpg" and keep_digest not in f.name:
                f.unlink(missing_ok=True)
    except Exception:
        pass


def build_cache(src: str) -> dict:
    CACHE_DIR.mkdir(parents=True, exist_ok=True)
    sharp_p, blur_p, digest = cache_paths(src)
    if sharp_p.is_file() and blur_p.is_file():
        return {"sharp": str(sharp_p), "blur": str(blur_p), "cached": True}

    from PIL import Image, ImageFilter, ImageOps

    with Image.open(src) as im:
        im = ImageOps.exif_transpose(im).convert("RGB")
        sharp = ImageOps.fit(im, SHARP_SIZE, method=Image.Resampling.BILINEAR)
        tmp_sharp = sharp_p.with_suffix(".tmp")
        sharp.save(tmp_sharp, format="JPEG", quality=86, optimize=False)
        os.replace(tmp_sharp, sharp_p)

        blur = sharp.resize(BLUR_SIZE, resample=Image.Resampling.BILINEAR)
        blur = blur.filter(ImageFilter.GaussianBlur(radius=BLUR_RADIUS))
        tmp_blur = blur_p.with_suffix(".tmp")
        blur.save(tmp_blur, format="JPEG", quality=84, optimize=False)
        os.replace(tmp_blur, blur_p)

    cleanup_old(digest)
    return {"sharp": str(sharp_p), "blur": str(blur_p), "cached": False}


def main() -> int:
    src = detect_wallpaper()
    if not src:
        print(json.dumps({"sharp": "", "blur": "", "cached": False}))
        return 0
    try:
        result = build_cache(src)
        print(json.dumps(result))
        return 0
    except Exception as exc:
        print(json.dumps({"sharp": src, "blur": src, "cached": False, "error": str(exc)}))
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
