#!/bin/bash
set -euo pipefail
export PATH="$PATH:/usr/local/sbin:/usr/sbin:/sbin"

# Build a clean, shareable postmarketOS + Cheip OS rootfs image for
# Samsung Galaxy A2 Core (samsung-a2corelte, Exynos 7870, aarch64).
# Run inside the Debian build VM where pmbootstrap & custom 6.15-r8 kernel live.

APK_R8="$HOME/.local/var/pmbootstrap/packages/edge/aarch64/linux-postmarketos-exynos7870-6.15-r8.apk"
if [ ! -f "$APK_R8" ]; then
  echo "ERROR: Missing custom kernel package: $APK_R8"
  exit 1
fi

echo "==> [1/7] Installing required host tools (if missing)..."
sudo apt-get update -qq
sudo apt-get install -y -qq parted gdisk e2fsprogs android-sdk-libsparse-utils rsync gzip python3 curl >/dev/null

# Back up pmbootstrap config and restore on exit
CFG=$(ls "$HOME"/.config/pmbootstrap*.cfg | head -n1)
CFG_BAK="/tmp/pmbootstrap.cfg.bak.$$"
cp "$CFG" "$CFG_BAK"
LOOP_P1=""
LOOP_P2=""
MNT_P1="/tmp/cheip-mnt-p1"
MNT_P2="/tmp/cheip-mnt-p2"

cleanup() {
  set +e
  sudo umount "$MNT_P1" 2>/dev/null || true
  sudo umount "$MNT_P2" 2>/dev/null || true
  [ -n "$LOOP_P1" ] && sudo losetup -d "$LOOP_P1" 2>/dev/null || true
  [ -n "$LOOP_P2" ] && sudo losetup -d "$LOOP_P2" 2>/dev/null || true
  [ -f "$CFG_BAK" ] && mv "$CFG_BAK" "$CFG"
  rm -f /tmp/cheip-fstab.bak.$$
}
trap cleanup EXIT

PMB_YES=""
if pmbootstrap -y config --help >/dev/null 2>&1; then
  PMB_YES="-y"
fi

echo "==> [2/7] Configuring clean pmbootstrap profile (user=cheip, systemd)..."
pmbootstrap config device samsung-a2corelte
pmbootstrap config user cheip
pmbootstrap config hostname cheip-a2core
pmbootstrap config ui console
pmbootstrap config service_manager systemd

echo "==> [3/7] Zapping old rootfs chroot only (keeping compiled kernel packages)..."
pmbootstrap shutdown >/dev/null 2>&1 || true
if [ -n "$PMB_YES" ]; then
  pmbootstrap -y zap -r
else
  yes | pmbootstrap zap -r
fi

echo "==> [4/7] Building base systemd rootfs (user=cheip, pass=cheip)..."
if [ -n "$PMB_YES" ]; then
  pmbootstrap -y install --no-sparse --password cheip --add linux-firmware-brcm,bluez,seatd,e2fsprogs,e2fsprogs-extra,curl,nano
else
  yes | pmbootstrap install --no-sparse --password cheip --add linux-firmware-brcm,bluez,seatd,e2fsprogs,e2fsprogs-extra,curl,nano
fi

C="$HOME/.local/var/pmbootstrap/chroot_rootfs_samsung-a2corelte"
RAW="$HOME/.local/var/pmbootstrap/chroot_native/home/pmos/rootfs/samsung-a2corelte.img"

if [ ! -e "$C/usr/lib/systemd/systemd" ] && [ ! -e "$C/lib/systemd/systemd" ]; then
  echo "ERROR: systemd binary missing in $C"
  exit 1
fi
if [ ! -f "$RAW" ]; then
  echo "ERROR: Expected raw image not found at $RAW"
  exit 1
fi

echo "==> [5/7] Installing Cheip OS OTA repo, UI, firmware symlinks, and systemd units..."
echo "cheip-a2core" | sudo tee "$C/etc/hostname" >/dev/null
sudo mkdir -p "$C/tmp" "$C/etc/apk/keys"
sudo tee "$C/tmp/cheip-os.rsa.pub" >/dev/null <<'KEY'
-----BEGIN PUBLIC KEY-----
MIICIjANBgkqhkiG9w0BAQEFAAOCAg8AMIICCgKCAgEAnvstoSSrb0le4FRDcG6V
C1AZigq97R4l5hE2vO9wbZiQ2EB3w65axTAHm2aHIRBqiykSRzQOHUN3mnxfmSws
OGOaAO1iy5m3U4gQ7tzRwUbaouQP5TkaaDoLYHxH2SH8m7vlQki3X0bm23/FEAF/
lCob5iX95tJt7hXKugI6qfHyc+41nR5E1ctVGvcBQqv2a/+9jK+N/Xkadx66nErl
M2h+7P2xD7d+ZpXD/pRTJzAKTlk3dJRWLKGmuf1++6h0tnuXyjAm4GlXAz3WAYDz
LLVtjE7da94lyMB5yQN9y4mZiX1aGWihPgi/KsZvg+QPYOdMQmzS2Y/H1nKlScG7
PDA/Yvb8LQtkxtqKGjjUf2qcb2oJHP8ZYbtaDtcybZTsxivgFeZypwaXtTdczJw+
Z6zG2SCMNcXJkFwcj1wjElH+4nDZ01gyrru0SPyIRHEoNfXyKxPbLmoZzFn93u+H
m3SM+eXPwYNiPPnmzY/Q0/3ygE/ZE1qozk2JFekZSLwCfsvOkT2bEKwuYWDRfn0O
gXBpEe1/ZkNQp89+41/A8PegDejybUbkPhx6hbSyiyg8wrrQ934h0iZlFK5RS5sv
Vju5k2z8P/DlavSe/qqWHwSv5XNRGmkPzCfHuVxbelCgaKrlmRW4EVTXVnIkhRLj
0nPBhTHtm4/WvnXfb0BfS6cCAwEAAQ==
-----END PUBLIC KEY-----
KEY

if ! sudo grep -q "cheipstudio-cmyk.github.io/cheip-os/ota/stable" "$C/etc/apk/repositories"; then
  echo "https://cheipstudio-cmyk.github.io/cheip-os/ota/stable" | sudo tee -a "$C/etc/apk/repositories" >/dev/null
fi

sudo mkdir -p "$C/usr/local/sbin" "$C/etc/NetworkManager/conf.d" "$C/etc/modules-load.d" "$C/var/lib/cheip" "$C/etc/systemd/system" "$C/var/lib/systemd/linger"

sudo tee "$C/usr/local/sbin/rc-service" >/dev/null <<'RCSVC'
#!/bin/sh
svc=$1; act=$2
case "$svc" in
  waydroid-container) svc=waydroid-container ;;
  modemmanager) svc=ModemManager ;;
  networkmanager) svc=NetworkManager ;;
  bluetooth) svc=bluetooth ;;
  *) exit 0 ;;
esac
exec systemctl "$act" "$svc"
RCSVC
sudo chmod +x "$C/usr/local/sbin/rc-service"

sudo tee "$C/usr/local/sbin/rc-update" >/dev/null <<'RCUPD'
#!/bin/sh
exit 0
RCUPD
sudo chmod +x "$C/usr/local/sbin/rc-update"

pmbootstrap chroot -r -- sh -c '
  mkdir -p /tmp/cheip-keys
  cp -a /etc/apk/keys/* /tmp/cheip-keys/
  cp /tmp/cheip-os.rsa.pub /tmp/cheip-keys/cheip-os.rsa.pub
  grep -q "cheipstudio-cmyk.github.io/cheip-os/ota/stable" /etc/apk/repositories || echo "https://cheipstudio-cmyk.github.io/cheip-os/ota/stable" >> /etc/apk/repositories
  apk update --keys-dir /tmp/cheip-keys && apk add --no-cache --keys-dir /tmp/cheip-keys cheip-shell postmarketos-ui-cheip
'
sudo rm -f "$C/usr/local/sbin/rc-update"

# Prevent boot-deploy from failing on 32 MB BOOT partition during apk upgrades
DEVINFO="$C/usr/share/deviceinfo/device-samsung-a2corelte"
if [ -f "$DEVINFO" ]; then
  sudo sed -i 's/^deviceinfo_generate_bootimg=.*/deviceinfo_generate_bootimg="false"/' "$DEVINFO"
  sudo sed -i 's/^deviceinfo_flash_kernel_on_update=.*/deviceinfo_flash_kernel_on_update="false"/' "$DEVINFO"
fi

# BCM43430B0 Wi-Fi firmware symlinks
BRCM="$C/lib/firmware/brcm"
if [ -f "$BRCM/brcmfmac43436-sdio.bin.zst" ]; then
  sudo ln -sf brcmfmac43436-sdio.bin.zst "$BRCM/brcmfmac43430b0-sdio.samsung,a2corelte.bin.zst"
  [ -f "$BRCM/brcmfmac43436-sdio.clm_blob.zst" ] && sudo ln -sf brcmfmac43436-sdio.clm_blob.zst "$BRCM/brcmfmac43430b0-sdio.samsung,a2corelte.clm_blob.zst"
  [ -f "$BRCM/brcmfmac43436-sdio.txt.zst" ] && sudo ln -sf brcmfmac43436-sdio.txt.zst "$BRCM/brcmfmac43430b0-sdio.samsung,a2corelte.txt.zst"
else
  echo "WARNING: brcmfmac43436-sdio.bin.zst not found in $BRCM"
fi

# Keep USB SSH unmanaged by NetworkManager + dummy audio + Cheip display scaling
printf '[keyfile]\nunmanaged-devices=interface-name:usb0\n' | sudo tee "$C/etc/NetworkManager/conf.d/10-unmanaged-usb0.conf" >/dev/null
printf 'snd-dummy\n' | sudo tee "$C/etc/modules-load.d/cheip-dummy-sound.conf" >/dev/null
cat <<'SENV' | sudo tee "$C/var/lib/cheip/shell.env" >/dev/null
SLINT_BACKEND=linuxkms-software
SLINT_SCALE_FACTOR=1.5
LIBSEAT_BACKEND=seatd
GDK_DPI_SCALE=0.75
SENV

CHEIP_UID=$(awk -F: '$1=="cheip"{print $3}' "$C/etc/passwd")
[ -n "$CHEIP_UID" ] || CHEIP_UID=10000
echo "==> cheip UID = $CHEIP_UID"

cat <<'SEATD' | sudo tee "$C/etc/systemd/system/seatd.service" >/dev/null
[Unit]
Description=Seat management daemon
After=systemd-udevd.service

[Service]
ExecStart=/usr/sbin/seatd -g wheel
Restart=always

[Install]
WantedBy=multi-user.target
SEATD

cat <<SHELLSVC | sudo tee "$C/etc/systemd/system/cheip-shell.service" >/dev/null
[Unit]
Description=Cheip OS Shell
After=seatd.service systemd-logind.service user@${CHEIP_UID}.service
Wants=seatd.service user@${CHEIP_UID}.service
Conflicts=getty@tty1.service

[Service]
User=cheip
EnvironmentFile=/var/lib/cheip/shell.env
LimitMEMLOCK=infinity
Nice=-6
ExecStart=/usr/bin/cheip-session
Restart=always
RestartSec=1

[Install]
WantedBy=multi-user.target
SHELLSVC

sudo touch "$C/var/lib/systemd/linger/cheip"
pmbootstrap chroot -r -- sh -c '
  mkdir -p /tmp/cheip-keys
  cp -a /etc/apk/keys/* /tmp/cheip-keys/
  cp /tmp/cheip-os.rsa.pub /tmp/cheip-keys/cheip-os.rsa.pub
  grep -q "cheipstudio-cmyk.github.io/cheip-os/ota/stable" /etc/apk/repositories || echo "https://cheipstudio-cmyk.github.io/cheip-os/ota/stable" >> /etc/apk/repositories
  systemctl enable seatd.service cheip-shell.service
  for svc in NetworkManager.service bluetooth.service sshd.service ssh.service waydroid-container.service; do
    systemctl enable "$svc" 2>/dev/null || true
  done
  apk fix --keys-dir /tmp/cheip-keys
'
pmbootstrap shutdown >/dev/null 2>&1 || true
sudo cp "$C/tmp/cheip-os.rsa.pub" "$C/etc/apk/keys/cheip-os.rsa.pub"
sudo rm -rf "$C/tmp/cheip-keys" "$C/tmp/cheip-os.rsa.pub"
if ! sudo grep -q "cheipstudio-cmyk.github.io/cheip-os/ota/stable" "$C/etc/apk/repositories"; then
  echo "https://cheipstudio-cmyk.github.io/cheip-os/ota/stable" | sudo tee -a "$C/etc/apk/repositories" >/dev/null
fi

# Scrub any personal/cache artifacts
sudo rm -f "$C"/etc/NetworkManager/system-connections/* "$C"/var/cache/apk/* "$C"/root/.*_history "$C"/home/cheip/.*_history 2>/dev/null || true

echo "==> [6/7] Expanding raw GPT image to 3840M and syncing rootfs..."
sudo chmod 666 "$RAW"
read -r P1_OFF P1_LEN P2_OFF < <(python3 - "$RAW" <<'CHK1'
import struct, sys
with open(sys.argv[1], "rb") as f:
    f.seek(512)
    sig, rev, hsz = struct.unpack("<8sII", f.read(16))
    assert sig == b"EFI PART", f"Bad GPT sig: {sig}"
    f.seek(512 + 72)
    part_lba, nparts, esz = struct.unpack("<QII", f.read(16))
    f.seek(part_lba * 512)
    p1 = f.read(esz)
    p2 = f.read(esz)
    f1, l1 = struct.unpack("<QQ", p1[32:48])
    f2, l2 = struct.unpack("<QQ", p2[32:48])
    assert f2 * 512 == 511705088, f"Unexpected p2 start byte: {f2 * 512}"
    print(f1 * 512, (l1 - f1 + 1) * 512, f2 * 512)
CHK1
)
echo "==> Verified p1=(offset=$P1_OFF, size=$P1_LEN) p2=(offset=$P2_OFF)"

truncate -s 3840M "$RAW"
sgdisk -e "$RAW" >/dev/null
parted -s "$RAW" resizepart 2 100%

LOOP_P2=$(sudo losetup -f --show -o "$P2_OFF" "$RAW")
sudo e2fsck -fp "$LOOP_P2" || true
sudo resize2fs "$LOOP_P2"
sudo mkdir -p "$MNT_P2"
sudo mount "$LOOP_P2" "$MNT_P2"
sudo cp -a "$MNT_P2/etc/fstab" /tmp/cheip-fstab.bak.$$
sudo rsync -aHAX --numeric-ids --delete \
  --exclude='/proc/*' --exclude='/sys/*' --exclude='/dev/*' \
  --exclude='/tmp/*' --exclude='/run/*' --exclude='/boot/*' \
  --exclude='/lost+found' --exclude='/var/cache/apk/*' \
  "$C/" "$MNT_P2/"
[ -s /tmp/cheip-fstab.bak.$$ ] && sudo cp -a /tmp/cheip-fstab.bak.$$ "$MNT_P2/etc/fstab"
sudo mkdir -p "$MNT_P2"/{proc,sys,dev,tmp,run,boot}
sudo chmod 1777 "$MNT_P2/tmp"
sudo umount "$MNT_P2"
sudo e2fsck -fy "$LOOP_P2"
sudo losetup -d "$LOOP_P2"; LOOP_P2=""

# Sync updated /boot (6.15-r8 + initramfs) to p1 (pmOS_boot)
LOOP_P1=$(sudo losetup -f --show -o "$P1_OFF" --sizelimit "$P1_LEN" "$RAW")
sudo mkdir -p "$MNT_P1"
sudo mount "$LOOP_P1" "$MNT_P1"
sudo rsync -aHAX --numeric-ids --delete --exclude='/lost+found' "$C/boot/" "$MNT_P1/"
sudo umount "$MNT_P1"
sudo e2fsck -fp "$LOOP_P1" || true
sudo losetup -d "$LOOP_P1"; LOOP_P1=""

echo "==> [7/7] Converting to Android sparse image and compressing..."
mkdir -p "$HOME/share"
OUT_IMG="$HOME/share/pmos-rootfs-a2corelte.img"
OUT_GZ="$HOME/share/pmos-rootfs-a2corelte.img.gz"
img2simg "$RAW" "$OUT_IMG"
gzip -9 -c "$OUT_IMG" > "$OUT_GZ"
rm -f "$OUT_IMG"

python3 - "$OUT_GZ" <<'CHK2'
import gzip, struct, sys
with gzip.open(sys.argv[1], "rb") as f:
    hdr = f.read(28)
    magic, *_ = struct.unpack("<IHHHHIIII", hdr)
    assert magic == 0xED26FF3A, f"Bad sparse magic: {hex(magic)}"
    f.read(12)  # chunk0 header
    b0 = f.read(4096)
    part_lba, nparts, esz = struct.unpack("<QII", b0[512+72:512+88])
    first, last = struct.unpack("<QQ", b0[part_lba*512 + esz + 32 : part_lba*512 + esz + 48])
    assert first * 512 == 511705088, f"Sparse p2 start byte mismatch: {first * 512}"
    print(f"Verified sparse p2 start byte = {first * 512} (size={(last-first+1)*512:,} B)")
CHK2

ls -lh "$OUT_GZ"
sha256sum "$OUT_GZ"
echo "DONE! Clean rootfs ready at $OUT_GZ"
