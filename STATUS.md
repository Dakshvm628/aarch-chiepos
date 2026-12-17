# 📊 Device Status — What's Working vs. What's Not

Honest hardware and software status from on-device testing. Nothing is marked working unless verified on real hardware.

---

## Samsung Galaxy A2 Core (`SM-A260G`, India)

- **SoC:** Samsung Exynos 7870 (`8x Cortex-A53`, `aarch64`)
- **RAM:** `1 GB`
- **Kernel:** Custom `6.15-r8` (`linux-postmarketos-exynos7870`)
- **Init / UI:** `systemd` + `seatd` + Cheip OS (`cheip-shell`)

| Feature | Status | Notes |
|---|---|---|
| **Boot & `systemd`** | ✅ Working | Boots straight into Cheip OS UI via `systemd`, `seatd`, and [`init.clean`](devices/samsung-a2corelte/init.clean) (`USERDATA` offset `511705088`) |
| **Display & Touch** | ✅ Working | `540×960` panel on `simple-framebuffer` (`linuxkms-software`, `1.5x` scale) + Synaptics TD4101 touchscreen |
| **Wi-Fi (`BCM43430/2`)** | ✅ Working | Connects via NetworkManager in Cheip Settings (`linux-firmware-brcm` + `brcmfmac43430b0-sdio.samsung,a2corelte.*` symlinks) |
| **Bluetooth (`BCM43430B0`)** | ✅ Working | Controller initializes cleanly (`bluetoothctl` + LE/RFCOMM/BNEP enabled in `6.15-r8`) |
| **Battery Percentage** | ✅ Working | `s2mu005-fg` fuel gauge driver (`s2mu005_fg.ko.zst`) enabled in `6.15-r8` |
| **USB Networking & SSH** | ✅ Working | `usb0` (`172.16.42.1`) protected by `10-unmanaged-usb0.conf` so SSH stays connected |
| **Kernel Extras (`6.15-r8`)** | ✅ Working | Android Binder IPC (`/dev/binder`, `/dev/hwbinder`, `/dev/vndbinder`), SquashFS XZ/XATTR, netfilter `mangle`/`comment`, `lz4` zram, `snd-dummy` |
| **Android Apps (`Waydroid`)** | 🟡 WIP / Untested | Binder IPC + `waydroid-container` + `rc-service` shim are in place; end-to-end app launch still needs verification under 1 GB RAM |
| **Hardware GPU Display (`DECON/DSI`)** | ❌ Not Yet | `panfrost` (`/dev/dri/renderD128`) probes, but screen uses CPU `simple-framebuffer`; browser (`cheip-web`) lags on heavy scrolling/video |
| **Brightness Control** | ❌ Not Yet | No mainline panel/backlight driver on `simple-framebuffer` |
| **CPU Frequency Scaling (`cpufreq`)** | ❌ Not Yet | Exynos 7870 OPP/cpufreq tables not wired in mainline DTS yet |
| **Real Audio** | ❌ Not Yet | Uses placeholder `snd-dummy` (`0 [Dummy]`) so apps/containers don't crash; Exynos I2S/codec audio missing |
| **Cellular Modem (Calls / SMS / Data)** | ❌ Not Yet | Not ported |
| **Camera** | ❌ Not Yet | Not ported |
| **Deep Sleep (`suspend`)** | ❌ Not Yet | Not ported |

---

## Other Devices

See the **Devices & Roadmap** section in [`README.md`](README.md) for upcoming Exynos 7870, Snapdragon 425 (`MSM8917`), and MediaTek (`MT6757` / `MT6761`) targets.
