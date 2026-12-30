# Run as root during installation. Never put private keys in derivations.
umask 077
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
mkdir -p "$esp/EFI/VictusSigned"
publish "$tmp/current.efi" "$esp/EFI/VictusSigned/current.efi"
publish "$tmp/loader.efi" "$esp/EFI/systemd/systemd-bootx64.efi"
cat > "$tmp/entry" <<'ENTRY'
title Victus NixOS (Touch ID)
sort-key victus
efi /EFI/VictusSigned/current.efi
ENTRY
publish "$tmp/entry" "$esp/loader/entries/victus-current.conf"
sed '/^default[[:space:]]/d' "$esp/loader/loader.conf" > "$tmp/loader.conf"
echo 'default victus-current.conf' >> "$tmp/loader.conf"
publish "$tmp/loader.conf" "$esp/loader/loader.conf"
sync -f "$esp"
