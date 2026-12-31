# Configure the NVIDIA output when available.
if xrandr --listproviders | grep -q 'name:NVIDIA-G0'; then
  xrandr --setprovideroutputsource NVIDIA-G0 modesetting
  outputs=$(xrandr --query)
  panel=$(awk '/^eDP.* connected/{print $1;exit}' <<<"$outputs")
  hdmi=$(awk '/^HDMI.* connected/{print $1;exit}' <<<"$outputs")
  if [[ -n $panel && -n $hdmi ]]; then
    if ! xrandr --output "$hdmi" --mode 3840x2160 --rate 119.88 --right-of "$panel"; then
      xrandr --output "$hdmi" --auto --right-of "$panel"
    fi
    xrandr --output "$hdmi" --set "PRIME Synchronization" 1
  fi
fi
exec /etc/X11/xinit/xinitrc "$@"
