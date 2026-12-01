#!/usr/bin/env python3
"""Print microphone level samples without saving or forwarding audio."""

import array
import math
import signal
import subprocess
import sys


def stop(_signum, _frame):
    raise SystemExit(0)


def main(source):
    signal.signal(signal.SIGTERM, stop)
    command = [
        "pw-record", "--target", source, "--raw", "--format", "s16",
        "--rate", "16000", "--channels", "1", "-",
    ]
    with subprocess.Popen(command, stdout=subprocess.PIPE) as recorder:
        try:
            while chunk := recorder.stdout.read(3200):
                samples = array.array("h", chunk[: len(chunk) // 2 * 2])
                if samples:
                    rms = math.sqrt(sum((sample / 32768) ** 2 for sample in samples) / len(samples))
                    print(f"{min(1.0, rms * 3):.3f}", flush=True)
            return recorder.wait()
        finally:
            if recorder.poll() is None:
                recorder.terminate()
                try:
                    recorder.wait(timeout=1)
                except subprocess.TimeoutExpired:
                    recorder.kill()


if __name__ == "__main__":
    sys.exit(main(sys.argv[1]))
