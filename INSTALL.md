# 📖 Complete Installation Guide

Read [`DISCLAIMER.md`](DISCLAIMER.md) before flashing anything.

---

## Samsung Galaxy A2 Core (`SM-A260G` / `samsung-a2corelte`)

### 1. Prepare on your Mac or Linux PC
1. **Back up stock firmware first** (at minimum keep your stock `boot.img` saved safely off the phone).
2. Make sure the phone has an **unlocked bootloader** and you are using a **data USB cable** (not a charge-only cable).
3. Install **Heimdall** and verify **Python 3**:
   - **macOS:**
     ```bash
     brew install heimdall
     ```
   - **Debian / Ubuntu:**
     ```bash
     sudo apt install heimdall-flash python3
     ```
4. Clone this repository and run a **safe dry-run** (downloads `pmos-boot-custom-r8.img` and `pmos-rootfs-a2corelte.img.gz` from Release `v0.1.0-a2core`, verifies SHA-256 hashes, extracts the sparse rootfs image, and checks the `32 MB` `BOOT` partition limit without writing anything):
   ```bash
   git clone https://github.com/Dakshvm628/aarch-chiepos.git
   cd aarch-chiepos
   python3 install.py --device samsung-a2corelte --dry-run
   ```

---

### 2. Enter Download Mode (Read Carefully!)
1. Power the phone **completely OFF** and wait ~10 seconds.
2. Hold **Volume Up + Volume Down** together while plugging the USB cable from your PC into the phone.
3. Press **Volume Up** once to confirm Download Mode.
4. **CRITICAL:** Do **NOT** run `heimdall detect` or any other Heimdall command first — on this device, only **one** Heimdall USB session works per Download Mode entry.

---

### 3. Flash Cheip OS (`BOOT` + `USERDATA`)
Run the installer in the same folder:
```bash
python3 install.py --device samsung-a2corelte
```
- Confirm it prints `Partitions overwritten: BOOT, USERDATA` (it **never** touches `BOOTLOADER`, `PARAM`, `RADIO`, or `EFS`).
- Type **`yes`** and press Enter.
- Wait for both partitions to hit `100%` and print `Releasing device interface...`.

*(For future kernel-only updates that keep your `USERDATA` intact, run `python3 install.py --device samsung-a2corelte --boot-only`.)*

---

### 4. Boot & Connect via USB SSH
1. Hold **Volume Down + Power** for ~7 seconds until the screen turns black, release both buttons, then press **Power** once to boot.
2. Wait ~30 seconds — Cheip OS boots straight onto your screen (`cheip-shell`).
3. Keep the USB cable connected and SSH in from your computer:
   ```bash
   ssh cheip@172.16.42.1
   ```
   - **Default password:** `cheip` *(change it right away using `passwd`!)*
   - The prebuilt rootfs has **~2+ GB free** inside a ~3.5 GB root partition (safe for both 8 GB and 16 GB models; can be resized online on 16 GB phones if needed).

---

### 5. Reverting Back to Stock
1. Enter Download Mode (`Vol Up + Vol Down` + USB cable → `Vol Up`).
2. Flash your saved stock `boot.img` to `BOOT`:
   ```bash
   heimdall flash --BOOT stock-boot.img --no-reboot
   ```
   Or restore your stock `AP`/`CP`/`CSC` partitions with Heimdall/Odin. **Never flash `BL` / `BOOTLOADER`.**

---

### Bonus: Building a Clean Rootfs Image Yourself
If you modify the kernel or packages in a `pmbootstrap` Debian VM, run [`scripts/build-clean-rootfs.sh`](scripts/build-clean-rootfs.sh) to rebuild a clean compressed sparse rootfs image with `p2` verified at offset `511705088`.
