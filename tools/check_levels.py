"""Validate the foundation level catalog. T03 supplies levels and the solver."""

import json
from pathlib import Path

CATALOG = Path(__file__).resolve().parents[1] / "data" / "levels" / "catalog.json"


def main():
    catalog = json.loads(CATALOG.read_text(encoding="utf-8"))
    if not isinstance(catalog, dict) or type(catalog.get("version")) is not int:
        raise SystemExit("The catalog requires an integer schema version.")
    if catalog["version"] != 1 or catalog.get("levels") != []:
        raise SystemExit("The T01 catalog must use schema 1 and remain empty until solver validation is available.")
    print("Level catalog schema 1 verified (0 levels shipped in T01).")


if __name__ == "__main__":
    main()
