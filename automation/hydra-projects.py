"""Reconcile just the managed jobsets. Never delete other projects or history."""
from http.cookiejar import CookieJar
import json
import os
from pathlib import Path
import sys
from urllib.request import build_opener, HTTPCookieProcessor, ProxyHandler, Request

base, spec = sys.argv[1:]
session = build_opener(ProxyHandler({}), HTTPCookieProcessor(CookieJar()))


def send(path, body, method="PUT"):
    request = Request(base + path, data=json.dumps(body).encode(), method=method,
                      headers={"Accept": "application/json", "Content-Type": "application/json",
                               "Referer": base + "/"})
    with session.open(request, timeout=15) as response:
        response.read()


password = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / "password").read_text().strip()
send("/login", {"username": "engineering", "password": password}, "POST")
for name, job in json.loads(Path(spec).read_text()).items():
    send("/project/" + name, {"displayname": name, "enabled": 1, "visible": 1})
    send(f"/jobset/{name}/main", job)
    print("Configured", name, "main")
