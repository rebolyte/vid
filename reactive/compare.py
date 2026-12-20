#!/usr/bin/env python3
"""Run three interleaved trials on the same 1,000 tasks for each executable."""
import argparse
import json
import os
import subprocess
import tempfile
from pathlib import Path

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--subscriptions", action="store_true", help="compare the two reactive LVGL variants")
args = parser.parse_args()
root = Path(__file__).resolve().parents[1] / ".build"
tasks = [dict(id=i+1, title=f"Review task {i+1}", done=False) for i in range(1000)]
expected = [dict(tasks[0], done=True), *tasks[1:]]
with tempfile.TemporaryDirectory() as tmp:
    data = Path(tmp) / "todos.json"
    for trial in range(3):
        for backend in (("lvgl",) if args.subscriptions else ("clay", "lvgl")):
            variants = ["reactive-", "subscribed-"] if args.subscriptions else ["", "reactive-"]
            if trial % 2:
                variants.reverse()
            for prefix in variants:
                exe = root / ("vid-todo-" + prefix + backend) / "todo"
                data.write_text(json.dumps(tasks))
                print(exe.parent.name, exe.stat().st_size, "bytes", flush=True)
                subprocess.run([exe], check=True, timeout=30,
                    env=dict(os.environ, VID_TODO_TEST="bench", VID_TODO_DIR=tmp))
                if json.loads(data.read_text()) != expected:
                    raise RuntimeError("Unexpected saved tasks")
