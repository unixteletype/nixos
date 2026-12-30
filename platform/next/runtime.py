"""Exercise the standalone package in an empty, writable run directory."""
import http.client
import json
import math
import os
from pathlib import Path
import re
import shutil
import socket
import subprocess
import sys
import tempfile
import time
from urllib.parse import urlparse


def request(path, expected=200):
    conn = http.client.HTTPConnection("127.0.0.1", port, timeout=5)
    try:
        conn.request("GET", path)
        response = conn.getresponse()
        data = response.read()
        assert response.status == expected, (path, response.status)
        return response.headers, data.decode()
    finally:
        conn.close()


def smoke():
    headers, data = request(health)
    assert headers.get_content_type() == "application/json"
    assert "no-store" in headers["Cache-Control"]
    assert json.loads(data) == {"site": domain, "status": "ok"}
    canonical = "https://www." + domain
    _, html = request("/")
    assert re.search(r'rel="canonical" href="' + re.escape(canonical) + '/?"', html)
    assert "Sitemap: " + canonical + "/sitemap.xml" in request("/robots.txt")[1].splitlines()
    assert f"<loc>{canonical}/</loc>" in request("/sitemap.xml")[1]
    asset = re.search(r'/_next/static/[^" ]+\.js', html)
    assert asset and "immutable" in request(asset[0])[0]["Cache-Control"]
    request("/not-found-smoke", 404)


def browser_test():
    from playwright.sync_api import sync_playwright

    with sync_playwright() as api:
        browser = api.chromium.launch()
        page = browser.new_page()
        errors = []
        page.on("pageerror", lambda error: errors.append(str(error)))
        page.route("**/*", lambda route: route.continue_()
                   if urlparse(route.request.url).hostname == "127.0.0.1" else route.abort())
        for width in (360, 1440):
            page.set_viewport_size({"width": width, "height": 800})
            page.goto(f"http://127.0.0.1:{port}/", wait_until="networkidle")
            page.get_by_role("main").get_by_role("heading", level=1).wait_for()
            assert page.evaluate("document.documentElement.scrollWidth <= innerWidth")
            page.add_script_tag(path=sys.argv[5])
            violations = page.evaluate("async () => (await axe.run()).violations.map(v => v.id)")
            assert not violations, violations
        assert not errors, errors
        browser.close()


def benchmark():
    samples = []
    for _ in range(100):
        start = time.monotonic_ns()
        request("/")
        samples.append((time.monotonic_ns() - start) / 1e6)
    samples.sort()
    print(json.dumps({"site": domain, "requests": len(samples), "path": "/",
                      "milliseconds": {f"p{n}": round(samples[math.ceil(len(samples)*n/100)-1], 3)
                                       for n in (50, 95, 99)}}))


if __name__ == "__main__":
    package, domain, health, mode = sys.argv[1:5]
    with tempfile.TemporaryDirectory() as tmp:
        site = Path(tmp) / "site"
        shutil.copytree(Path(package) / "lib/site", site, symlinks=True)
        for path in [site, *site.rglob("*")]:
            if not path.is_symlink():
                path.chmod(path.stat().st_mode | 0o200)
        with socket.socket() as sock:
            sock.bind(("127.0.0.1", 0))
            port = sock.getsockname()[1]
        env = dict(os.environ, PORT=str(port), SITE_RUNTIME_DIR=str(site))
        server = subprocess.Popen([package + "/bin/site"], cwd=tmp, env=env, stdout=sys.stderr)
        try:
            for _ in range(150):
                if server.poll() is not None:
                    raise RuntimeError("website exited early")
                try:
                    request(health)
                    break
                except ConnectionRefusedError:
                    time.sleep(0.1)
            smoke()
            if mode == "benchmark":
                benchmark()
            elif mode == "browser":
                browser_test()
            assert server.poll() is None
        finally:
            server.terminate()
            try:
                server.wait(timeout=5)
            except subprocess.TimeoutExpired:
                server.kill()
                server.wait()
