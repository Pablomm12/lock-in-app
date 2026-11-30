#!/usr/bin/env python3
"""Keep XcodeGen's local-package display label independent of checkout name."""

import json
from pathlib import Path
import re
import subprocess

project = Path(__file__).resolve().parent.parent / "Apple/LockIn.xcodeproj/project.pbxproj"
objects = json.loads(subprocess.check_output([
    "plutil", "-convert", "json", "-o", "-", str(project)
]))["objects"]
references = [
    (identifier, value) for identifier, value in objects.items()
    if value.get("isa") == "PBXFileReference" and value.get("path") == ".."
]
if len(references) != 1:
    raise SystemExit("Expected exactly one root-package file reference")
identifier, reference = references[0]
label = reference["name"]
text = project.read_text()
text = text.replace(f"/* {label} */", "/* LockInPackage */")
# Replace only the package reference's name, retaining its path and dependency.
pattern = rf"({identifier} /\* LockInPackage \*/ = \{{[^\n]*?name = )[^;]+;"
text, count = re.subn(pattern, r'\1LockInPackage;', text)
if count != 1:
    raise SystemExit("Could not normalize root-package display label")
project.write_text(text)
