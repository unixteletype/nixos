# Run as root during installation. Never put private keys in derivations.
umask 077
exec 9>/run/victus-boot.lock
flock -n 9
system=$(realpath "$1")
esp=$2
keys=/persist/private/secureboot-victus
efi=$system/systemd/lib/systemd/boot/efi
tmp=$(mktemp -d /persist/private/boot.XXXXXXXX)
trap 'rm -rf "$tmp"' EXIT

sign() {
  sbsign --key "$keys/db.key" --cert "$keys/db.crt" --output "$2" "$1"
  sbverify --cert "$keys/db.crt" "$2"
}

# Append only to a private copy, before signing the complete image.
cp "$system/initrd" "$tmp/initrd"
chmod 600 "$tmp/initrd"
"$system/append-initrd-secrets" "$tmp/initrd"
sign "$system/kernel" "$tmp/kernel.efi"
versions=("$system"/kernel-modules/lib/modules/*)
test "${#versions[@]}" = 1
ukify build --stub "$efi/linuxx64.efi.stub" --no-sign-kernel \
  --linux "$tmp/kernel.efi" --initrd "$tmp/initrd" \
  --uname "${versions[0]##*/}" --os-release "@$system/etc/os-release" \
  --cmdline "init=$system/init $(cat "$system/kernel-params")" \
  --output "$tmp/assembled.efi"
sign "$tmp/assembled.efi" "$tmp/current.efi"
sign "$efi/systemd-bootx64.efi" "$tmp/loader.efi"

# Stage on the ESP before renaming. Leave the tested rescue entry untouched.
publish() {
  cp "$1" "$2.new"
  cmp "$1" "$2.new"
  sync "$2.new"
  mv -f "$2.new" "$2"
}
state=/persist/private/victus-policy
game=$(realpath "$system/specialisation/fortnite")
cp "$game/initrd" "$tmp/gaming-initrd"
chmod 600 "$tmp/gaming-initrd"
"$game/append-initrd-secrets" "$tmp/gaming-initrd"
cp "$game/kernel" "$tmp/linux.efi"
cp "$game/systemd/lib/systemd/boot/efi/systemd-bootx64.efi" "$tmp/bootx64.efi"
for image in linux.efi bootx64.efi; do
  sbverify --cert "$state/CachyOS.pem" "$tmp/$image"
done
echo "init=$game/init $(cat "$game/kernel-params")" > "$tmp/options"
cat > "$tmp/fortnite.conf" <<ENTRY
title Fortnite CachyOS EAC
linux /EFI/Fortnite/linux.efi
initrd /EFI/Fortnite/initrd
options $(cat "$tmp/options")
ENTRY
printf '%s\n' 'default fortnite.conf' 'timeout 0' 'editor no' 'auto-entries no' 'auto-firmware no' > "$tmp/menu"

# The small second ESP cannot fit a second initrd. Save and verify a private
# backup before overwriting, and restore it if installation fails.
mountpoint=$(mktemp -d /run/victus-esp.XXXXXXXX)
mount -o umask=077,nodev,noexec,nosuid /dev/disk/by-partuuid/1cf84ff6-2c08-4a23-8e8b-1424c502218c "$mountpoint"
rollback=no
cleanup() {
  if [[ $rollback == yes ]]; then
    cp -r "$backup/Fortnite" "$mountpoint/EFI/"
    cp -r "$backup/loader" "$mountpoint/"
    if [[ ! -e $backup/loader/entries/fortnite.conf ]]; then
      rm -f "$mountpoint/loader/entries/fortnite.conf"
    fi
  fi
  umount "$mountpoint" && rmdir "$mountpoint"
  rm -rf "$tmp"
}
trap cleanup EXIT
dest=$mountpoint/EFI/Fortnite
available=$(df -B1 --output=avail "$mountpoint" | tail -1)
for file in initrd linux.efi bootx64.efi; do
  src=$file
  if [[ $file == initrd ]]; then src=gaming-initrd; fi
  available=$((available + $(stat -c%s "$dest/$file") - $(stat -c%s "$tmp/$src")))
done
((available > 1048576))
if [[ ${3:-} == check ]]; then
  python3 -I "$POLICY" "$PCRLOCK" "$tmp" check
  exit 0
fi
backup=$state/previous
mkdir -p "$backup"
rm -rf "$backup/Fortnite" "$backup/loader"
cp -r "$dest" "$mountpoint/loader" "$backup/"
diff -qr "$dest" "$backup/Fortnite"
diff -qr "$mountpoint/loader" "$backup/loader"
sync -f "$backup"
python3 -I "$POLICY" "$PCRLOCK" "$tmp" enroll
rollback=yes
for image in bootx64.efi linux.efi; do
  if ! cmp -s "$tmp/$image" "$dest/$image"; then
    cp "$tmp/$image" "$dest/$image"
    cmp "$tmp/$image" "$dest/$image"
  fi
done
cp "$tmp/gaming-initrd" "$dest/initrd"
cmp "$tmp/gaming-initrd" "$dest/initrd"
publish "$tmp/fortnite.conf" "$mountpoint/loader/entries/fortnite.conf"
publish "$tmp/menu" "$mountpoint/loader/loader.conf"
sync -f "$mountpoint"

mkdir -p "$esp/EFI/VictusSigned"
publish "$tmp/current.efi" "$esp/EFI/VictusSigned/managed.efi"
publish "$tmp/loader.efi" "$esp/EFI/systemd/systemd-bootx64.efi"
cat > "$tmp/entry" <<'ENTRY'
title Victus NixOS (TPM + Touch ID)
sort-key victus
efi /EFI/VictusSigned/managed.efi
ENTRY
publish "$tmp/entry" "$esp/loader/entries/victus-current.conf"
sed '/^default[[:space:]]/d' "$esp/loader/loader.conf" > "$tmp/loader.conf"
echo 'default victus-current.conf' >> "$tmp/loader.conf"
publish "$tmp/loader.conf" "$esp/loader/loader.conf"
sync -f "$esp"
rollback=no
