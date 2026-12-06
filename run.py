#!/usr/bin/env python
"""便捷入口：python run.py all

等价于把 src 加入 sys.path 后调用 hr_analytics.cli。
"""

import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent
sys.path.insert(0, str(ROOT / "src"))

from hr_analytics.cli import main  # noqa: E402

if __name__ == "__main__":
    raise SystemExit(main())
