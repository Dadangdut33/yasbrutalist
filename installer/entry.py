"""Both Windows entry points use the same frozen Python runtime."""
import sys
from pathlib import Path

from yasbrutalist.cli import main

if __name__ == "__main__":
    gui = Path(sys.executable).stem == "Yasbrutalist Manager"
    raise SystemExit(main((["gui"] if gui else []) + sys.argv[1:]))
