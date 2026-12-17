# 🛠️ Problems You May Encounter & How to Fix Them

Real issues discovered while porting Cheip OS (`aarch64`) to the Samsung Galaxy A2 Core (`SM-A260G`) and how to work around or fix them.

---

### 1. Heimdall hangs or fails on the 2nd command (`Initialising protocol` / libusb error)
- **Cause:** The A2 Core's Download Mode drops USB after **one** Heimdall session.
- **Fix:** Hold `Vol Down + Power` for ~7 seconds until the screen goes black, wait 10 seconds, re-enter Download Mode, and run `install.py` directly — **never** run `heimdall detect` beforehand. Also plug directly into your computer instead of an unpowered USB hub.

---

### 2. `BOOT` image rejected or larger than `33,554,432` bytes (`32 MB`)
- **Cause:** The Exynos `BOOT` partition limit on `SM-A260G` is strictly **32 MB (`33,554,432` bytes)**. Stock postmarketOS kernels with debug symbols (`DEBUG_INFO` / `BTF`) or full initramfs images exceed 32 MB and corrupt adjacent data if forced.
- **Fix:** Never pass `--skip-size-check` to Heimdall. Use custom kernels built with `DEBUG_INFO_NONE`, `BTF=n`, extra filesystems as modules, and tiny initramfs ([`devices/samsung-a2corelte/init.clean`](devices/samsung-a2corelte/init.clean)). [`install.py`](install.py) aborts automatically if `BOOT` exceeds `max_boot_bytes`.

---

### 3. `apk fix` / `boot-deploy` fails during package updates
- **Cause:** Default postmarketOS `deviceinfo` tells `boot-deploy` to rebuild `mkbootimg` and flash `BOOT` during `apk` upgrades, which fails or risks overflowing the 32 MB `BOOT` partition.
- **Fix:** The prebuilt release rootfs disables automatic `boot-deploy` bootimg generation inside `/usr/share/deviceinfo/device-samsung-a2corelte`. Update kernels safely via `BOOT` images using `python3 install.py --device samsung-a2corelte --boot-only`.

---

### 4. Wallpaper stays pure black after picking one in Settings
- **Cause:** Cheip OS **AMOLED theme** (`"scheme": 5` in `~/.local/share/cheip/data.json`) intentionally overrides any wallpaper with pure black (`#000000`).
- **Fix:** Open Cheip Settings and switch from AMOLED mode to another theme scheme.

---

### 5. Browser (`cheip-web`) has oversized text or lags when scrolling/playing video
- **Cause:** `cheip-web` draws at internal `SCALE=2` while the screen (`540×960`) runs `simple-framebuffer` CPU rendering at `1.5x` on `1 GB` RAM.
- **Fix:** `GDK_DPI_SCALE=0.75` is pre-configured in `/var/lib/cheip/shell.env` so UI text stays readable. Avoid heavy video tabs until native `DECON`/`panfrost` display drivers are working.

---

### 6. SSH freezes or drops during large extractions (e.g., `waydroid init`)
- **Cause:** On a `1 GB` RAM device, `systemd-oomd` can kill memory-heavy extraction jobs or shell sessions.
- **Fix:** Plug in power, close other apps in Cheip OS, and temporarily pause `systemd-oomd` before heavy extraction:
  ```bash
  sudo systemctl stop systemd-oomd
  # run heavy extraction here
  sudo systemctl start systemd-oomd
  ```

---

### 7. Building your own kernel/rootfs — missing Wi-Fi or missing battery `%`
- **No Wi-Fi (`BCM43430/2`):** Needs `linux-firmware-brcm` plus symlinks from `brcmfmac43436-sdio.{bin,clm_blob,txt}.zst` to `brcmfmac43430b0-sdio.samsung,a2corelte.*.zst` inside `/lib/firmware/brcm/` (automated in [`scripts/build-clean-rootfs.sh`](scripts/build-clean-rootfs.sh)).
- **No battery percentage (`-` / missing `power_supply`):** Make sure `make olddefconfig` runs **after** applying patches in the kernel `APKBUILD`, otherwise `CONFIG_BATTERY_S2MU005_FG=m` gets stripped before building.

---

### 8. Root partition (`USERDATA`) offset requirement (`511705088`)
- **Cause:** [`init.clean`](devices/samsung-a2corelte/init.clean) attaches `pmOS_root` inside `USERDATA` via `losetup -o 511705088`.
- **Fix:** Always generate rootfs images with `pmbootstrap`'s GPT layout (`p1 = pmOS_boot`, `p2 = pmOS_root` starting at byte `511705088`). [`scripts/build-clean-rootfs.sh`](scripts/build-clean-rootfs.sh) asserts `p2 == 511705088` automatically.
