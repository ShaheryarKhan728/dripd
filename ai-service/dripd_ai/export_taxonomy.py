"""Write the tag set to app/assets/taxonomy.json: python -m dripd_ai.export_taxonomy"""

import json
from pathlib import Path

from .taxonomy import export

TARGET = Path(__file__).resolve().parents[2] / "app" / "assets" / "taxonomy.json"


def render() -> str:
    return json.dumps(export(), indent=2, ensure_ascii=False) + "\n"


if __name__ == "__main__":
    TARGET.parent.mkdir(parents=True, exist_ok=True)
    TARGET.write_text(render())
    print(f"wrote {TARGET}")
