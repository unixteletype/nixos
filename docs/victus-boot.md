# Victus boot and recovery

Build the parent nixos configuration. The default Victus entry loads a locally
signed UKI. F9 → Fortnite CachyOS EAC uses the separate vendor-signed loader
and kernel. The gaming partition has room for only one initrd. Keep power
connected during updates. The installer backs up its files under
/persist/private/victus-policy/previous before writing them.

The host must retain its existing Secure Boot database, private signing keys,
initrd SSH identity and trusted firmware measurements. Under the root-only
victus-policy directory, regular.json and gaming.json contain systemd-pcrlock
CEL records from known-good boots. Each matching .4, .7, .9 and .12 file
contains the hex SHA256 PCR reading. CachyOS.pem authenticates the vendor
images. Never commit these files or the Mac's ~/.victus-unlock directory.

During installation both image chains are checked before TPM enrollment.
The installer preserves the running policy and the newest staged policy.
It uses up to three managed slots per profile when these differ. The original
passphrase and recovery TPM slots stay intact. Routine kernel changes use the same firmware
trust anchors. Firmware updates, certificate changes or new measurement
formats may require fresh trusted measurements. Never automatically trust
an unexpected boot. Check Secure Boot, signatures and logs before refreshing
baselines. Keep a passphrase and signed recovery generation available.

If boot waits for LUKS, connect Ethernet and run `victus-unlock unlock` on
the enrolled Mac. Touch ID releases the sealed secret after pinned SSH
connects to the initrd. The console passphrase works independently.
Automatic unlock and console login grant physical access to the desktop.

## Desktop sessions

Regular Victus starts dwm on Xorg from tty1. The Fortnite firmware entry
starts Plasma Wayland through Plasma Login Manager with XWayland for games.
Both log in as unix. KWin owns display modes and compositing on the gaming
profile. Use Plasma Display Configuration there, not xrandr. The lid inhibitor
and the 15-minute landscape gallery are shared across the two profiles.

Check the seat session with `loginctl list-sessions` and
`loginctl show-session ID -p Type -p Desktop`. On Plasma use
`kscreen-doctor -o` to verify the active HDMI mode. If the gaming desktop
fails, reboot into the default signed Victus entry for regular dwm.

### Fortnite TV preset

In Plasma, `fortnite-tv.service` checks for the closed lid and matching LG
at login, lid close and HDMI reconnect. It requests 3840×2160 at 119.88 Hz,
HDR, wide gamut, 200 nit SDR brightness and 250% scaling. KWin manages
the open-lid layout. Manual adjustments last until the next dock event.
If the TV loses signal, reopen the lid, run
`systemctl --user stop fortnite-tv` and select a safe mode in Display Settings.
