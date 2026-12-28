"""Copy only Tempo's explicitly named XCUITest screenshots without transforming the images."""
from pathlib import Path
import sys
import json
import shutil

source = Path(sys.argv[1])
output = Path("docs/screenshots")
output.mkdir(exist_ok=True, parents=True)
for test in json.loads((source / "manifest.json").read_text()):
    for item in test["attachments"]:
        name = item["suggestedHumanReadableName"].split("_")[0]
        if name not in {"WatchBlack","WatchBoard","WatchHome","WatchSelected","PhoneToday","PhoneWhy","PhoneProgressDemo","PhoneSelected"}:
            continue
        model = item["deviceName"]
        suffix = "-40" if "40mm" in model else "-49" if "49mm" in model or "Tempo QA Ultra" in model else ""
        file = source / item["exportedFileName"]
        if file.suffix == ".png":
            shutil.copyfile(file, output / (name + suffix + ".png"))
