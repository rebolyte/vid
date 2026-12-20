import os
import subprocess
import sys
import tempfile
import time

# Two copies with the same username talk to each other, on ports away from a
# running app's.
with tempfile.TemporaryDirectory() as tmp:
    running = []
    for role in "first", "second":
        data = os.path.join(tmp, role)
        os.mkdir(data)
        env = dict(os.environ, VID_EXAMPLE_DIR=data, VID_CHAT_ROLE=role, VID_CHAT_PORT="47800", USER="sam")
        for shot in "START", "END", "WIDE", "SETTINGS":
            path = env.pop(f"VID_SNAPSHOT_{shot}", "")
            if path:
                env[f"VID_SNAPSHOT_{shot}"] = f"{path}.{role}.bmp"
        running.append(subprocess.Popen([sys.argv[1], "--test"], env=env))
        time.sleep(0.5)
    failed = False
    for process in running:
        try:
            failed |= process.wait(timeout=40) != 0
        except subprocess.TimeoutExpired:
            process.kill()
            failed = True
sys.exit(failed)
