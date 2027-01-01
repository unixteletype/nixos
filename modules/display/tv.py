"""Apply the TV preset once per dock event. Leave manual changes to KWin."""

import json
from pathlib import Path
import subprocess
import time


def docked():
    try:
        closed = any(p.read_text().strip().endswith("closed")
                     for p in Path("/proc/acpi/button/lid").glob("*/state"))
        # EDID manufacturer and product only. Card indices can change at boot.
        return closed and any(
            (p / "status").read_text().strip() == "connected"
            and (p / "edid").read_bytes()[8:12] == bytes.fromhex("1e6dc0c0")
            for p in Path("/sys/class/drm").glob("card*-HDMI-A-1")
        )
    except OSError:
        return False


def layout(outputs):
    tv = next((o for o in outputs if o["name"] == "HDMI-A-1" and o["connected"]), None)
    if not tv:
        return None
    mode = next((m for m in tv["modes"]
                 if m["size"] == {"width": 3840, "height": 2160}
                 and abs(m["refreshRate"] - 119.88) < 0.01), None)
    if not mode:
        return None

    settings = {
        "enabled": (True, "enable"),
        "currentModeId": (mode["id"], "mode." + str(mode["id"])),
        "scale": (2.5, "scale.2.5"),
        "pos": ({"x": 0, "y": 0}, "position.0,0"),
        "priority": (1, "priority.1"),
        "hdr": (True, "hdr.enable"),
        "wcg": (True, "wcg.enable"),
        "sdr-brightness": (200, "sdr-brightness.200"),
    }
    args = ["output.HDMI-A-1." + command for key, (expected, command)
            in settings.items() if tv.get(key) != expected]
    if any(o["name"] == "eDP-1" and o["enabled"] for o in outputs):
        args.append("output.eDP-1.disable")
    return args


def main():
    handled = False
    while True:
        if not docked():
            handled = False
        elif not handled:
            time.sleep(2)  # Let KWin load its saved layout first.
            result = subprocess.check_output(["kscreen-doctor", "-j"], timeout=10)
            args = layout(json.loads(result)["outputs"])
            if args is not None and docked():
                if args:
                    subprocess.run(["kscreen-doctor", *args], check=True, timeout=15)
                handled = True
        time.sleep(3)


if __name__ == "__main__":
    main()
