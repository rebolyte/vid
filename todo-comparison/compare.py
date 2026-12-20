#!/usr/bin/env python3
"""Compare both standalone builds with disposable, identical data."""
import json
import os
from pathlib import Path
import subprocess
import tempfile
import time

root = Path(__file__).resolve().parents[1]
apps = {b: root / ".build" / ("vid-todo-" + b) / "todo" for b in ("clay", "lvgl")}
tasks = [{"id": i + 1, "title": f"Review task {i+1}", "done": False} for i in range(1000)]
with tempfile.TemporaryDirectory() as tmp:
    env = dict(os.environ, VID_TODO_DIR=tmp)
    env.pop("VID_TODO_TEST", None)
    data = Path(tmp) / "todos.json"
    for name, exe in apps.items():
        print(name, exe.stat().st_size, "bytes", flush=True)
        data.write_text(json.dumps(tasks))
        proc = subprocess.Popen([exe], env=env)
        try:
            for wait in (3, 5, 5):
                time.sleep(wait)
                if proc.poll() is not None:
                    raise RuntimeError(f"{name} closed early")
                subprocess.run(["ps", "-o", "pid,time,rss,pcpu", "-p", str(proc.pid)], check=True)
        finally:
            proc.terminate()
            try:
                proc.wait(timeout=2)
            except subprocess.TimeoutExpired:
                proc.kill()
                proc.wait()
        for _ in range(3):
            data.write_text(json.dumps(tasks))
            subprocess.run([exe], env=dict(env, VID_TODO_TEST="bench"), check=True)
            assert json.loads(data.read_text()) == [dict(tasks[0], done=True), *tasks[1:]]
