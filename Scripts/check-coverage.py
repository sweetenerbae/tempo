"""Aggregate executable lines across files, never average file percentages."""
import json
import pathlib
import sys

path = pathlib.Path(sys.argv[1])
reports = [path] if path.is_file() else list(path.glob("*.json"))
counts = {}
for report in reports:
    for unit in json.loads(report.read_text()).get("data", []):
        for item in unit["files"]:
            name = item["filename"]
            if "/Sources/ChessCore/" in name:
                lines = item["summary"]["lines"]
                counts[name] = max(counts.get(name,(0,0)),(lines["covered"],lines["count"]))
if not counts:
    sys.exit("No ChessCore coverage in SwiftPM reports")
covered, total = map(sum,zip(*counts.values()))
print(f"ChessCore: {covered}/{total} executable lines ({covered/total:.2%})")
if covered / total < 0.9:
    sys.exit("ChessCore coverage below 90%")
