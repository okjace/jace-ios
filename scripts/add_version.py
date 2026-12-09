"""Adds a release to the SideStore/AltStore source (newest first).

python3 scripts/add_version.py altstore/source.json <version> <ipa url> <size bytes> [notes]
"""
import json
import sys
from datetime import datetime, timezone

path, version, url, size = sys.argv[1:5]
notes = sys.argv[5] if len(sys.argv) > 5 and sys.argv[5].strip() else f"Jace for iPhone {version}."
with open(path) as f:
    source = json.load(f)
app = source["apps"][0]
app["versions"] = [v for v in app.get("versions", []) if v.get("version") != version]
app["versions"].insert(0, {
    "version": version,
    "buildVersion": version,
    "date": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
    "localizedDescription": notes,
    "downloadURL": url,
    "size": int(size),
    "minOSVersion": "16.0",
})
with open(path, "w") as f:
    json.dump(source, f, indent=2)
    f.write("\n")
