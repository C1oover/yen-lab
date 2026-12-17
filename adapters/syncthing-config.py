"""Build the dedicated instance's config before opening a listener."""
import json
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile
import xml.etree.ElementTree as ET

with open(sys.argv[1]) as source:
    spec = json.load(source)
home = Path(spec["home"])
own = subprocess.check_output(["syncthing", "device-id", "--home", home], text=True).strip()
# Require prior enrollment. Reuse the installed Syncthing config format.
version = ET.parse(home / "config.xml").getroot().attrib["version"]
config = ET.Element("configuration", version=version)
ids = {}
for name, peer in spec["devices"].items():
    identity = (Path(os.environ["CREDENTIALS_DIRECTORY"]) / ("pin-" + name)).read_text().strip()
    if not re.fullmatch(r"[A-Z2-7]{7}(-[A-Z2-7]{7}){7}", identity) or identity in ids.values() or identity == own:
        raise ValueError(f"invalid or reused device pin for {name}")
    ids[name] = identity
    device = ET.SubElement(config, "device", id=identity, name=name)
    ET.SubElement(device, "address").text = peer["address"]
for binding in spec["folders"]:
    folder = ET.SubElement(config, "folder", id=binding["id"], path=binding["path"],
                           type=binding["type"], fsWatcherEnabled="true")
    for peer in binding["devices"]:
        ET.SubElement(folder, "device", id=ids[peer])
ET.SubElement(config, "gui", enabled="false")
options = ET.SubElement(config, "options")
ET.SubElement(options, "listenAddress").text = spec["listen"]
for option in ("globalAnnounceEnabled", "localAnnounceEnabled", "relaysEnabled", "natEnabled"):
    ET.SubElement(options, option).text = "false"
ET.SubElement(options, "urAccepted").text = "-1"
# Dedicated home. Never merge GUI edits or retain an obsolete peer.
with tempfile.NamedTemporaryFile(dir=home, delete=False) as out:
    ET.ElementTree(config).write(out)
os.replace(out.name, home / "config.xml")
