#!/usr/bin/env python3
"""Multi-device installer for aarch-chiepos (Cheip OS on 64-bit phones).

Uses only the Python standard library so anyone on macOS or Linux can run it
without installing extra packages.
"""

from __future__ import annotations

import argparse
import gzip
import hashlib
import lzma
import pathlib
import shutil
import subprocess
import sys
import urllib.request

REPO = "Dakshvm628/aarch-chiepos"
CACHE_DIR = pathlib.Path.home() / ".cache" / "aarch-chiepos"

# Per-device flash specifications. Add new aarch64 devices here.
DEVICES = {
    "samsung-a2corelte": {
        "name": "Samsung Galaxy A2 Core (SM-A260G)",
        "method": "heimdall",
        "max_boot_bytes": 33_554_432,  # 32 MB BOOT partition limit
        "single_heimdall_session": True,
        "boot_partition": "BOOT",
        "rootfs_partition": "USERDATA",
        "release_tag": "v0.1.0-a2core",
        "boot_asset": "pmos-boot-custom-r8.img",
        "boot_sha256": "942293bdf221ebb57bf796400ec43355631cd8b97cabfd5cdf9ff7e87fa9d660",
        "rootfs_asset": "pmos-rootfs-a2corelte.img.gz",
        "rootfs_sha256": "8e2f5dc36fecea0fd94d7ea3b38238aee42ca2a575de14a46dc3569132fd6e0f",
        "ssh_target": "cheip@172.16.42.1",
        "enter_mode_steps": [
            "Power the phone completely OFF and wait ~10 seconds.",
            "Hold Volume Up + Volume Down while plugging the USB cable into your computer.",
            "Press Volume Up to confirm Download Mode.",
            "IMPORTANT: Do NOT run `heimdall detect` first (only 1 Heimdall session works per Download Mode entry).",
        ],
        "exit_mode_steps": [
            "Hold Volume Down + Power for ~7 seconds until the screen goes dark.",
            "Release both buttons, then press Power once to boot Cheip OS.",
            "Once booted (~30s), connect via: ssh cheip@172.16.42.1 (default password: cheip)",
        ],
    },
}


def sha256_file(path: pathlib.Path) -> str:
    """Return lowercase hex SHA-256 digest of a file."""
    h = hashlib.sha256()
    with path.open("rb") as fh:
        for chunk in iter(lambda: fh.read(1024 * 1024), b""):
            h.update(chunk)
    return h.hexdigest()


def download(url: str, dest: pathlib.Path) -> None:
    """Download URL to dest with simple progress output."""
    dest.parent.mkdir(parents=True, exist_ok=True)
    tmp = dest.with_suffix(dest.suffix + ".part")
    print(f"Downloading {url} ...")
    with urllib.request.urlopen(url, timeout=30) as resp, tmp.open("wb") as out:
        total = int(resp.headers.get("Content-Length") or 0)
        done = 0
        while True:
            buf = resp.read(256 * 1024)
            if not buf:
                break
            out.write(buf)
            done += len(buf)
            if total:
                pct = done * 100 // total
                print(f"\r  {done // 1_048_576} / {total // 1_048_576} MB ({pct}%)", end="", flush=True)
        print()
    tmp.replace(dest)


def maybe_decompress(src: pathlib.Path, out_dir: pathlib.Path) -> pathlib.Path:
    """Decompress .gz or .xz image files if needed, returning the raw image path."""
    if src.suffix not in {".gz", ".xz"}:
        return src
    raw = out_dir / src.stem
    if raw.exists() and raw.stat().st_mtime >= src.stat().st_mtime:
        return raw
    opener = gzip.open if src.suffix == ".gz" else lzma.open
    print(f"Extracting {src.name} -> {raw.name} ...")
    with opener(src, "rb") as fin, raw.open("wb") as fout:
        shutil.copyfileobj(fin, fout, length=1024 * 1024)
    return raw


def prepare_asset(
    url: str,
    expected_sha: str,
    local_override: pathlib.Path | None,
    work_dir: pathlib.Path,
    allow_unverified: bool,
) -> pathlib.Path:
    """Resolve, verify SHA-256, and decompress an image asset."""
    if local_override:
        if not local_override.is_file():
            sys.exit(f"Error: local file not found: {local_override}")
        path = local_override
    else:
        path = work_dir / url.rsplit("/", 1)[-1]
        if not path.exists():
            download(url, path)

    actual_sha = sha256_file(path)
    print(f"  sha256({path.name}) = {actual_sha}")
    if expected_sha:
        if actual_sha.lower() != expected_sha.lower():
            sys.exit(f"Error: SHA-256 mismatch for {path.name} (expected {expected_sha})")
    elif not local_override and not allow_unverified:
        sys.exit(f"Error: no expected SHA-256 configured for {path.name}. Pass --allow-unverified or --rootfs.")

    return maybe_decompress(path, work_dir)


def build_flash_cmd(dev: dict, boot_img: pathlib.Path, rootfs_img: pathlib.Path | None) -> list[str]:
    """Build the flasher command for the device's method."""
    if dev["method"] != "heimdall":
        sys.exit(f"Unsupported flash method: {dev['method']}")
    cmd = ["heimdall", "flash", f"--{dev['boot_partition']}", str(boot_img)]
    if rootfs_img is not None:
        cmd += [f"--{dev['rootfs_partition']}", str(rootfs_img)]
    cmd.append("--no-reboot")
    return cmd


def prompt_confirm(prompt: str) -> bool:
    """Ask user for explicit 'yes' confirmation."""
    try:
        ans = input(f"{prompt} [type 'yes' to continue]: ").strip().lower()
    except EOFError:
        return False
    return ans == "yes"


def list_devices() -> None:
    """Print supported devices."""
    print("Supported devices:")
    for cid, dev in DEVICES.items():
        print(f"  - {cid}: {dev['name']} (method: {dev['method']})")


def parse_args() -> argparse.Namespace:
    p = argparse.ArgumentParser(description="Flash Cheip OS (aarch-chiepos) safely.")
    p.add_argument("--list", action="store_true", help="List supported devices and exit")
    p.add_argument("--device", default="samsung-a2corelte", choices=sorted(DEVICES), help="Target device codename")
    p.add_argument("--boot", type=pathlib.Path, help="Use a local boot image instead of downloading")
    p.add_argument("--rootfs", type=pathlib.Path, help="Use a local rootfs image instead of downloading")
    p.add_argument("--boot-only", action="store_true", help="Flash only the BOOT partition (kernel update)")
    p.add_argument("--allow-unverified", action="store_true", help="Allow assets without a pinned sha256")
    p.add_argument("--dry-run", action="store_true", help="Verify files and print the flash command without flashing")
    return p.parse_args()


def main() -> None:
    args = parse_args()
    if args.list:
        list_devices()
        return

    dev = DEVICES[args.device]
    if shutil.which(dev["method"]) is None and not args.dry_run:
        sys.exit(f"Error: '{dev['method']}' not found in PATH. Install it first (e.g. `brew install heimdall` or `sudo apt install heimdall-flash`).")

    work_dir = CACHE_DIR / args.device
    work_dir.mkdir(parents=True, exist_ok=True)
    base_url = f"https://github.com/{REPO}/releases/download/{dev['release_tag']}"

    boot_img = prepare_asset(
        f"{base_url}/{dev['boot_asset']}",
        dev["boot_sha256"] if not args.boot else "",
        args.boot,
        work_dir,
        args.allow_unverified,
    )
    boot_size = boot_img.stat().st_size
    max_boot = dev["max_boot_bytes"]
    if boot_size > max_boot:
        sys.exit(f"ABORT: {boot_img.name} is {boot_size} bytes, exceeding {dev['boot_partition']} limit ({max_boot} bytes)!")
    print(f"  {dev['boot_partition']} size OK: {boot_size:,} / {max_boot:,} bytes")

    rootfs_img = None
    if not args.boot_only:
        rootfs_img = prepare_asset(
            f"{base_url}/{dev['rootfs_asset']}",
            dev["rootfs_sha256"] if not args.rootfs else "",
            args.rootfs,
            work_dir,
            args.allow_unverified,
        )

    cmd = build_flash_cmd(dev, boot_img, rootfs_img)
    print("\n--- Step 1: Enter flashing mode ---")
    for i, step in enumerate(dev["enter_mode_steps"], 1):
        print(f"  {i}. {step}")

    print("\n--- Step 2: Command to run ---")
    print("  " + " ".join(cmd))
    print(f"  Partitions overwritten: {dev['boot_partition']}" + (f", {dev['rootfs_partition']}" if rootfs_img else ""))

    if args.dry_run:
        print("\nDry run complete (nothing written to device).")
        return

    if not prompt_confirm("\nReady to flash?"):
        sys.exit("Cancelled.")

    res = subprocess.run(cmd)
    if res.returncode != 0:
        sys.exit(f"\nFlash failed with exit code {res.returncode}. Power off ~10s, re-enter Download Mode, and retry.")

    print("\n--- Step 3: Reboot ---")
    for i, step in enumerate(dev["exit_mode_steps"], 1):
        print(f"  {i}. {step}")


if __name__ == "__main__":
    main()
