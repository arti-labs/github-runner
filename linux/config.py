#!/usr/bin/env python3
"""Validate and export inventory values with shell quoting."""
import json, re, shlex, sys
from pathlib import Path
c = json.loads(Path(sys.argv[1]).read_text(encoding="utf-8"))
o = c["linux"]
if not (c["schemaVersion"] == 1 and o["names"] == ["arti-linux-01", "arti-linux-02"]
        and c["windows"]["names"] == ["arti-windows-01", "arti-windows-02"]
        and "desktop" in c["windows"]["labels"]
        and c["githubUrl"] == "https://github.com/arti-labs" and c["runnerGroup"] == "Default"
        and o["root"] == "/opt/arti-labs/runners" and o["account"] == "arti-runner"
        and re.fullmatch(r"\d+\.\d+\.\d+", c["runnerVersion"])
        and re.fullmatch(r"[a-fA-F0-9]{64}", o["sha256"])
        and set(["arti-labs","native","ci","integration","build","docker","deploy","ci-server"]) <= set(o["labels"])
        and all(re.fullmatch(r"[a-zA-Z0-9_-]+", x) for x in o["labels"])):
    sys.exit("Invalid native runner inventory")
values = dict(version=c["runnerVersion"], sha=o["sha256"], root=o["root"],
              account=o["account"], url=c["githubUrl"], group=c["runnerGroup"],
              labels=",".join(o["labels"]))
for key, value in values.items():
    print(f"{key}={shlex.quote(value)}")
