from pathlib import Path
import json

for path in Path("Apps").rglob("*.xcstrings"):
    strings = json.loads(path.read_text())["strings"]
    for key, entry in strings.items():
        for language in ["en", "ru"]:
            unit = entry["localizations"][language]["stringUnit"]
            if not unit["value"].strip() or unit["state"] != "translated":
                raise SystemExit(f"{path}: missing {language} translation for {key}")
    print(path, len(strings))
