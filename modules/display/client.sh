# Link the NVIDIA outputs before the graphical session starts.
if xrandr --listproviders | grep -q 'name:NVIDIA-G0'; then
  xrandr --setprovideroutputsource NVIDIA-G0 modesetting
fi
systemctl --user import-environment XCURSOR_PATH
exec /etc/X11/xinit/xinitrc "$@"
