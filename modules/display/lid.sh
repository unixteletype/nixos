# logind sometimes misses monitors wired to the second GPU.
connected() {
  grep -qsx connected /sys/class/drm/card*-HDMI-*/status
}

if [[ ${1:-} == hold ]]; then
  while connected; do sleep 2; done
  exit 0
fi

while true; do
  if connected; then
    systemd-inhibit --what=handle-lid-switch --mode=block \
      --why="HDMI display connected" "$0" hold
  fi
  sleep 2
done
