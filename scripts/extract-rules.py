#!/usr/bin/env python3
"""Write the spec of each PrometheusRule as a plain rule file for promtool.

promtool reads the Prometheus rule file format (groups at the top level),
while the files in rules/ are PrometheusRule custom resources.
"""
import pathlib
import sys

import yaml

src = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "rules")
dst = pathlib.Path(sys.argv[2] if len(sys.argv) > 2 else ".rendered/rules")
dst.mkdir(parents=True, exist_ok=True)

for path in sorted(src.glob("*.yaml")):
    for doc in yaml.safe_load_all(path.read_text()):
        if not doc or doc.get("kind") != "PrometheusRule":
            continue
        out = dst / path.name
        out.write_text(yaml.safe_dump(doc["spec"], sort_keys=False))
        print(f"{path} -> {out}")
