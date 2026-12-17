# aarch-chiepos — 64-bit Cheip OS Ports & Multi-Device Installer

We take "obsolete" **64-bit (`aarch64`) budget Android phones** out of the desk drawer, kick bloated firmware to the curb, and bring them back to life with **Cheip OS** and mainline-based Linux kernels.

Started on the **Samsung Galaxy A2 Core (`SM-A260G`, 1 GB RAM)** and built to grow into a multi-device collection with a **zero-dependency Python installer** ([`install.py`](install.py)).

---

## 📚 Documentation

| Page | What's inside |
|---|---|
| **[📊 Device Status](STATUS.md)** | Exact breakdown of what works (`Wi-Fi`, `BT`, `touch`, `battery %`, `USB SSH`, `6.15-r8`) vs. what doesn't yet (`DECON/GPU`, `brightness`, `cpufreq`, `audio`, `modem`, `Waydroid`) |
| **[📖 Installation Guide](INSTALL.md)** | Step-by-step flashing guide (`Heimdall`, Download Mode 1-session rule, `BOOT` + `USERDATA`, USB SSH, reverting to stock) |
| **[🛠️ Troubleshooting](TROUBLESHOOTING.md)** | Common problems we hit (32 MB `BOOT` limit, `boot-deploy`, AMOLED black wallpaper, `cheip-web` lag, 1 GB RAM OOM, kernel build quirks) |
| **[⚠️ Disclaimer](DISCLAIMER.md)** | Warranty & bricking warning — read before flashing |

---

## ⚠️ Disclaimer ([`DISCLAIMER.md`](DISCLAIMER.md))

> Your warranty is now void.
>
> I am not responsible for bricked devices, dead SD cards,
> thermonuclear war, or you getting fired because the alarm
> app failed.
>
> Please do some research if you have any concerns about
> features included in this ROM before flashing it!
>
> YOU are choosing to make these modifications. If you point
> the finger at me for messing up your device, I will laugh at you.

---

## ⚠️ Why flashing can break devices & what you need

- **Wrong partitions = instant paperweight:** Flashing over `BOOTLOADER`, `PARAM`, `RADIO`, or `EFS` instead of `BOOT` / `USERDATA` can hard-brick a device or wipe modem/IMEI data.
- **Tight partition limits:** Exynos `BOOT` partitions (32 MB on A2 Core) can corrupt adjacent data if oversized images are forced (`--skip-size-check` is a trap).
- **Bootloader quirks & experimental kernels:** Download Mode disconnects after one Heimdall session, and untested DTS/clocks can bootloop until tuned.

**What you need:** an **`aarch64` phone with unlocked bootloader**, a **stock firmware backup**, a **USB data cable**, **macOS or Linux** with Python 3 + **Heimdall** (or `fastboot`), and patience!

---

## 🚀 Quick Start (`install.py`)

```bash
git clone https://github.com/Dakshvm628/aarch-chiepos.git
cd aarch-chiepos

python3 install.py --list                                 # List supported devices
python3 install.py --device samsung-a2corelte --dry-run   # Safe dry-run (verifies hashes & sizes)
python3 install.py --device samsung-a2corelte             # Full flash (BOOT + USERDATA)
python3 install.py --device samsung-a2corelte --boot-only # Kernel-only BOOT update
```

Default USB SSH on first boot: `ssh cheip@172.16.42.1` (default password: `cheip`). Full instructions: **[`INSTALL.md`](INSTALL.md)**.

---

## 📱 Devices & Roadmap

> Every device here is **`aarch64` (64-bit ARM)** and grouped by SoC family because phones on the same chip share kernels, drivers, and firmware fixes. *(Note: the original **Nokia 2** uses 32-bit Snapdragon 212; **Nokia 2.1** is the 64-bit model included here.)*

### 1. Exynos 7870 Family (`Mali-T830` / Panfrost)
| Device | Model / Notes | Status |
|---|---|---|
| **Samsung Galaxy A2 Core** | `SM-A260G` (`1 GB` RAM) — see [`STATUS.md`](STATUS.md) | **Active WIP** |
| **Samsung Galaxy J6** | `SM-J600G` / `J600F` — shares Exynos 7870 kernel work with A2 Core | **Planned** |
| **Samsung Galaxy A6** | `SM-A600G` / `A600F` (Exynos 7870 global variants) | **Planned** |
| **Samsung Galaxy J7 Prime / On Nxt** | `SM-G610F` (Exynos 7870 variants) | **Planned** |
| **Exynos 7870 siblings** | Galaxy **M10**, **J7 Nxt/Neo**, **J7 (2016)**, **J7 Pro (2017)**, **J5 (2017)/Pro**, **On7 Prime**, **A3 (2017)**, **Tab A 10.1 (2016)** | **Candidates** |

### 2. Qualcomm Snapdragon 425 / `MSM8917` Family (`Adreno 308` / Freedreno)
| Device | Notes | Status |
|---|---|---|
| **Xiaomi Redmi Go** | `1 GB` RAM — same low-RAM target tier as A2 Core | **Planned** |
| **Xiaomi Redmi 4A** | Shares `MSM8917` base bringup | **Planned** |
| **Xiaomi Redmi 5A** | Shares `MSM8917` base bringup | **Planned** |
| **Nokia 2.1** | `1 GB` RAM, `MSM8917` *(not 32-bit Nokia 2)* | **Planned** |
| **`MSM8917` siblings** | Samsung Galaxy **J4+**, **J6+**, **J2 (2018)**, **Redmi Note 5A / Y1 Lite**, **Moto E5 / E5 Plus** | **Candidates** |

### 3. MediaTek `aarch64` Family (`MT6757` / `MT6761`)
| Device | SoC / Notes | Status |
|---|---|---|
| **Samsung Galaxy J7 Max** | MediaTek **Helio P20 (`MT6757`)**, Mali-T880 *(different chip from Exynos J7 Prime)* | **Planned** |
| **Xiaomi Redmi 6A** | MediaTek **Helio A22 (`MT6761`)**, PowerVR *(CPU software renderer initially)* | **Planned** |
| **`MT6761` siblings** | **Nokia 2.2** | **Candidates** |

### Repo layout
- [`install.py`](install.py) — Multi-device installer CLI
- [`STATUS.md`](STATUS.md) — Hardware & software status per device
- [`INSTALL.md`](INSTALL.md) — Complete flashing & recovery guide
- [`TROUBLESHOOTING.md`](TROUBLESHOOTING.md) — Known issues & fixes
- [`DISCLAIMER.md`](DISCLAIMER.md) — Flashing disclaimer
- [`devices/`](devices/) — Per-device specs (`device.json`, `install.json`, `deviceinfo`, custom `init.clean`)
- [`scripts/build-clean-rootfs.sh`](scripts/build-clean-rootfs.sh) — Reproducible script to build a clean rootfs image in a `pmbootstrap` VM
- **GitHub Releases** — Prebuilt `BOOT`, kernel `.apk`, and compressed `USERDATA` images

---

## 🌍 Why supporting projects like this matters

Millions of capable 64-bit phones with 1–2 GB of RAM get thrown into drawers or landfills every year just because vendors stop shipping updates after 18 months.

Open ports like **Cheip OS**, **postmarketOS**, and community mainline kernels prove that:
1. **Old hardware isn't dead** — lightweight Linux runs smoothly even on 1 GB of RAM.
2. **Right-to-repair includes software** — owning your hardware means being able to run an open OS on it.
3. **Every port, kernel patch, and bug report helps** make the next device easier to rescue.

Contributions, logs, device dumps, and PRs are always welcome!
