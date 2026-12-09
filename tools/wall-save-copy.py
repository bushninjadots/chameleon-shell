#!/usr/bin/env python3
"""Save one Studio image without replacing an existing file."""
from pathlib import Path
import shutil
import sys


def save_copy(source, folder):
    if source.parent.resolve() == folder.resolve():
        return f"Already in output: {source.name}"

    folder.mkdir(parents=True, exist_ok=True)
    destination = folder / source.name
    number = 2
    with source.open("rb") as original:
        while True:
            try:
                output = destination.open("xb")
            except FileExistsError:
                destination = folder / f"{source.stem}-{number}{source.suffix}"
                number += 1
                continue
            try:
                with output:
                    shutil.copyfileobj(original, output)
                shutil.copystat(source, destination)
            except OSError:
                destination.unlink(missing_ok=True)
                raise
            return f"Saved {destination.name}"


if __name__ == "__main__":
    try:
        print(save_copy(Path(sys.argv[1]), Path(sys.argv[2])))
    except OSError as error:
        print(f"Could not save copy: {error.strerror}")
        sys.exit(1)
