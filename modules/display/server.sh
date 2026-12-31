set -eu
base=/etc/X11/xinit/xserverrc
config=$(sed -n 's/.*-config \([^ ]*\) .*/\1/p' "$base")
xkb=$(sed -n 's/.*-xkbdir \([^ ]*\) .*/\1/p' "$base")
if [[ ! -f $config || ! -d $xkb || ! -d /sys/module/nvidia_drm ]] || ! grep -q 'Driver "nvidia"' "$config"; then
  exec "$base" "$@"
fi
# Keep the booted generation's module paths and input configuration.
out=$XDG_RUNTIME_DIR/victus-xorg.conf
sed '/^Section "ServerLayout"/,$d' "$config" > "$out"
cat /etc/victus/layout.conf >> "$out"
exec /run/current-system/sw/bin/X -config "$out" -xkbdir "$xkb" :0 -verbose 3 -nolisten tcp -terminate "$@"
