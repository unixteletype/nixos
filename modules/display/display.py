"""Manage the Victus Xorg session on lid, cable and HDMI mode changes."""
from pathlib import Path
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
            rates = tuple(float(f.rstrip("*+")) for f in fields[1:])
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


def watch():
    last = inhibitor = None
    while True:
        report = subprocess.check_output(["xrandr", "--current"], text=True)
        panel, hdmi, rates = outputs(report)
        closed = any("closed" in path.read_text() for path in Path("/proc/acpi/button/lid").glob("*/state"))
        # logind does not always see a display on the secondary GPU as docked.
        if hdmi and (inhibitor is None or inhibitor.poll() is not None):
            inhibitor = subprocess.Popen([
                "systemd-inhibit", "--what=handle-lid-switch", "--mode=block",
                "--why=HDMI display connected", "cat"
            ], stdin=subprocess.PIPE)
        if not hdmi and inhibitor:
            inhibitor.communicate()
            inhibitor = None
        state = panel, hdmi, rates, closed
        if panel and state != last and apply(*state):
            last = state
        time.sleep(2)


if __name__ == "__main__":
    watch()
