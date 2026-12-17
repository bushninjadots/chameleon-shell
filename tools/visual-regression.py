#!/usr/bin/env python3
"""Compare matching screenshot fixtures; publish pixel-difference evidence."""
import argparse
import json
from pathlib import Path
import sys
from PIL import Image, ImageChops

def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("baseline", type=Path)
    parser.add_argument("candidate", type=Path)
    parser.add_argument("output", type=Path)
    parser.add_argument("--threshold", type=float, default=0.08)
    args = parser.parse_args()
    if not 0 <= args.threshold <= 1:
        parser.error("threshold must be between 0 and 1")
    args.output.mkdir(parents=True, exist_ok=True)
    names = {p.name for p in args.baseline.glob("*.png")} | {p.name for p in args.candidate.glob("*.png")}
    if not names:
        print("No screenshots captured; visual verification unavailable", file=sys.stderr)
        return 2
    failures = 0
    report = []
    for name in sorted(names):
        base, head = args.baseline / name, args.candidate / name
        row = {"file": name}
        if not base.is_file() or not head.is_file():
            row["status"] = "missing"
        else:
            with Image.open(base) as b, Image.open(head) as h:
                if b.size != h.size:
                    row.update(status="size-changed", baseline=list(b.size), candidate=list(h.size))
                else:
                    diff = ImageChops.difference(b.convert("RGB"), h.convert("RGB"))
                    r, g, bl = diff.split()
                    maximum = ImageChops.lighter(ImageChops.lighter(r, g), bl)
                    changed = sum(maximum.histogram()[33:]) / (b.width * b.height)
                    row.update(status="changed" if changed > args.threshold else "within-threshold", changed_fraction=round(changed, 6))
                    diff.save(args.output / name)
        failures += row["status"] != "within-threshold"
        report.append(row)
        print(json.dumps(row))
    (args.output / "report.json").write_text(json.dumps(report, indent=2) + "\n")
    return 1 if failures else 0

if __name__ == "__main__":
    sys.exit(main())
