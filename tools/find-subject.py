#!/usr/bin/env python3
# find-subject.py <model.onnx> — where the main subject of a picture is. 320 x 320 RGB bytes on stdin, 320 x 320 grey bytes on stdout.
# Runs U-2-Net (small) with onnxruntime; tools/subject-helper.sh fetches both. Called by sleeper-figure.py. Nothing leaves the computer.
import sys
import numpy as np
import onnxruntime

SIDE = 320
raw = sys.stdin.buffer.read()
if len(raw) != SIDE * SIDE * 3: sys.exit("needs 320 x 320 RGB")
a = np.frombuffer(raw, np.uint8).reshape(SIDE, SIDE, 3).astype(np.float32)
a = (a / max(1.0, float(a.max())) - (0.485, 0.456, 0.406)) / (0.229, 0.224, 0.225)
options = onnxruntime.SessionOptions()
options.log_severity_level = 3
net = onnxruntime.InferenceSession(sys.argv[1], options, providers=["CPUExecutionProvider"])
p = net.run(None, {net.get_inputs()[0].name: a.transpose(2, 0, 1)[None].astype(np.float32)})[0][0, 0]
sys.stdout.buffer.write((np.clip(p, 0, 1) * 255).astype(np.uint8).tobytes())
