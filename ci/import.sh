#!/bin/bash
# Assemble the android-17 base of device/xiaomi/begonia from clean sources.
set -euo pipefail
W=$PWD/work; mkdir -p $W; cd $W
git config --global user.name txorav
git config --global user.email 90553197+txorav@users.noreply.github.com
cl() { for i in 1 2 3; do git clone -q "$@" && return 0; sleep 10; done; return 1; }
cl -b lineage-17.1 https://github.com/LineageOS/android_device_xiaomi_mt6785-common common
cl -b lineage-24.0 https://github.com/LineageOS/android_device_xiaomi_rosemary rosemary
cl -b thirteen https://github.com/PixelExperience-Devices/device_xiaomi_begonia pe
cl -b lineage-17.1 "https://x-access-token:${GH_TOKEN}@github.com/POX-project/android_device_xiaomi_begonia" dev
C=$(git -C common rev-parse HEAD); R=$(git -C rosemary rev-parse HEAD); P=$(git -C pe rev-parse HEAD)
# Guard: never take anything SaiKrishna touched
bad=$(git -C rosemary log -i -E --author='sai[ ._-]*krishna' --format=%H --name-only | grep -v '^[0-9a-f]\{40\}$' | sort -u || true)
echo "excluded paths (SaiKrishna-touched in rosemary): $bad"
cd dev; git checkout -q -b android-17
# 1) fold the lineage-17.1 mt6785-common history in as files (begonia was its only user)
git rm -rq . ; git commit -qm "begonia: Clear tree for Android 17 restructure

The lineage-17.1 layout (device/xiaomi/begonia + mt6785-common) is
replaced by a single standalone tree; history is kept." 
mkdir -p nfc configs/{audio,idc,keylayout} dtbo
git -C ../dev show lineage-17.1:nfc/libnfc-nci.conf >/dev/null
git checkout lineage-17.1 -- nfc
cp ../common/dtbo/cert1.der ../common/dtbo/cert2.der dtbo/
cp ../common/idc/*.idc configs/idc/
cp ../common/audio/misound_res.bin configs/audio/
git add -A; git commit -qm "begonia: Import NFC configs and Xiaomi bits from lineage-17.1

nfc/ from LineageOS/android_device_xiaomi_begonia lineage-17.1.
dtbo certs, idc files and misound_res.bin from
LineageOS/android_device_xiaomi_mt6785-common@$C."
# 2) platform layer from the official MT6785 tree (rosemary)
copy_r() { for p in "$@"; do case " $bad " in *" $p "*) echo "skip $p"; continue;; esac; mkdir -p "$(dirname "$p")"; cp -r "../rosemary/$p" "$p"; done; }
copy_r libinit configs/seccomp configs/permissions configs/powerhint.json configs/thermal_info_config.json \
  configs/wifi configs/public.libraries.txt configs/hals.conf configs/keylayout configs/media \
  rootdir/etc/init.ago.rc rootdir/etc/init.mt6785.power.rc rootdir/etc/ueventd.mtk.rc \
  rro_overlays/Launcher3DeviceOverlay rro_overlays/SettingsProviderOverlayRosemary \
  overlay-lineage sepolicy blob-patches compatibility_matrix.xml manifest.xml \
  extract-files.py setup-makefiles.py recovery product.prop system.prop
rm -f libinit/init_rosemary.cpp
git mv -k rro_overlays/SettingsProviderOverlayRosemary rro_overlays/SettingsProviderOverlayBegonia 2>/dev/null || mv rro_overlays/SettingsProviderOverlayRosemary rro_overlays/SettingsProviderOverlayBegonia
git add -A; git commit -qm "begonia: Import MT6785 platform layer from rosemary

Taken from LineageOS/android_device_xiaomi_rosemary@$R (lineage-24.0),
the official LineageOS tree for the same SoC: libinit helpers, seccomp,
media, power/thermal configs, sepolicy, extract tooling, manifests.
Nothing from dtbo/ is taken."
# 3) begonia-specific data from PixelExperience begonia (thirteen)
mkdir -p configs/audio configs/power
cp -r ../pe/audio/* configs/audio/
cp -r ../pe/power/* configs/power/
for f in fstab.mt6785 init.mt6785.rc init.mt6785.usb.rc init.project.rc init.sensor_1_0.rc init.connectivity.rc init.modem.rc; do cp ../pe/rootdir/etc/$f rootdir/etc/; done
cp -r ../pe/rro_overlays .
rm -rf rro_overlays/ApertureOverlay
cp -r ../pe/vibrator .
cp ../pe/proprietary-files.txt ../pe/vendor.prop ../pe/board-info.txt .
mkdir -p libinit; cp ../pe/libinit/init_begonia.cpp libinit/init_begonia.pe.txt
git add -A; git commit -qm "begonia: Import begonia configs from PixelExperience thirteen

From PixelExperience-Devices/device_xiaomi_begonia@$P: audio and
aurisys params, MTK power tables, init scripts and fstab, overlays,
vibrator HAL, R-vendor blob list and vendor props."
git push -q origin android-17
git log --oneline -6
