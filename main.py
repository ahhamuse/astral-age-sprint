"""Astral Age — entry program.

Copies keyframes.jpg (the 8-still sheet of video.mp4, made with the exact
commands in the competition rules) to /output/entry.png and prints its path.
Standard library only.
"""

import os
import shutil


def main():
    here = os.path.dirname(os.path.abspath(__file__))
    out_dir = os.environ.get("MAKEFUN_OUTPUT_DIR", "/output")
    out = os.path.join(out_dir, "entry.png")
    shutil.copyfile(os.path.join(here, "keyframes.jpg"), out)
    print(out)


if __name__ == "__main__":
    main()
