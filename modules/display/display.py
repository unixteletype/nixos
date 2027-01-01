"""Manage the Victus Xorg session on lid, cable and HDMI mode changes."""
import os
from pathlib import Path
import signal
import subprocess
import time


def outputs(report):
    panel = hdmi = rates = None
    current = None
    for line in report.splitlines():
        fields = line.split()
        if not fields:
            continue
        if not line[0].isspace():
            current = fields[0] if fields[1:2] == ["connected"] else None
            if current and current.startswith("eDP"):
                panel = current
            if current and current.startswith("HDMI"):
                hdmi = current
                rates = ()
        elif hdmi and current == hdmi and fields[0] == "3840x2160":
            # RandR may separate the preferred marker from the refresh rate.
            values = (field.rstrip("*+") for field in fields[1:])
            rates = tuple(float(value) for value in values if value)
    return panel, hdmi, rates


def layout(panel, hdmi, rates, closed):
    internal = ["--output", panel, "--auto", "--primary", "--pos", "0x0"]
    if not hdmi:
        return internal
    external = ["--output", hdmi]
    for target in (120, 60):
        matches = [r for r in rates if abs(r - target) < 0.2]
        if matches:
            external += ["--mode", "3840x2160", "--rate", str(max(matches))]
            break
    else:
        external += ["--auto"]
    if closed:
        return external + ["--primary", "--pos", "0x0", "--output", panel, "--off"]
    return internal + external + ["--right-of", panel]


def apply(panel, hdmi, rates, closed):
    args = layout(panel, hdmi, rates, closed)
    print("xrandr", *args, flush=True)
    if subprocess.call(["xrandr", *args]):
        subprocess.run(["xrandr", *layout(panel, None, (), False)], check=True)
        return False
    if hdmi:
        subprocess.call(["xrandr", "--output", hdmi, "--set", "PRIME Synchronization", "1"])
    return True


def appearance(tv, settings=None):
    # The Breeze Light 72 preset has a 96x96 image on Victus.
    dpi, theme, size = (240, "Breeze_Light", 72) if tv else (96, "default", 24)
    config = Path(os.environ["XDG_RUNTIME_DIR"]) / "victus-xsettings"
    config.write_text(
        f'Gtk/CursorThemeName "{theme}"\nGtk/CursorThemeSize {size}\n'
        f'Xft/DPI {dpi * 1024}\nGtk/FontName "Noto Sans 10"\n'
        'Net/ThemeName "Adwaita-dark"\nNet/IconThemeName "Papirus-Dark"\n'
    )
    if settings is None or settings.poll() is not None:
        settings = subprocess.Popen(["xsettingsd", "-c", config])
    else:
        settings.send_signal(signal.SIGHUP)
    resources = f"Xft.dpi: {dpi}\nXcursor.theme: {theme}\nXcursor.size: {size}\n"
    subprocess.run(["xrdb", "-nocpp", "-merge"], input=resources, text=True, check=True)
    subprocess.run(["xprop", "-root", "-f", "_VICTUS_TV", "8s",
                    "-set", "_VICTUS_TV", "1" if tv else "0"], check=True)
    subprocess.run(["xsetroot", "-cursor_name", "left_ptr"], check=True)
    return settings


def wallpaper(images, slot):
    subprocess.run(["feh", "--no-fehbg", "--bg-fill", images[slot % len(images)]], check=True)


def watch():
    # dwm installs its own root pointer at startup. Apply our theme afterwards.
    for _ in range(50):
        wm = subprocess.check_output(["xprop", "-root", "_NET_SUPPORTING_WM_CHECK"], text=True)
        if "0x" in wm:
            break
        time.sleep(.2)
    images = sorted(Path(os.environ["VICTUS_GALLERY"]).glob("*.jpg"))
    settings = last = previous_slot = None
    while True:
        report = subprocess.check_output(["xrandr", "--current"], text=True)
        panel, hdmi, rates = outputs(report)
        closed = any("closed" in path.read_text() for path in Path("/proc/acpi/button/lid").glob("*/state"))
        state = panel, hdmi, rates, closed
        if panel and state != last and apply(*state):
            settings = appearance(bool(hdmi and rates and closed), settings)
            last = state
            previous_slot = None
        slot = int(time.time() // 900)
        if slot != previous_slot:
            wallpaper(images, slot)
            previous_slot = slot
        time.sleep(2)


if __name__ == "__main__":
    watch()
