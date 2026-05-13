#!/usr/bin/env python3
from __future__ import annotations

import json
import os
import re
import sys
import urllib.request
from pathlib import Path


def slugify(text: str) -> str:
    text = text.strip().lower()
    text = re.sub(r"[^a-z0-9]+", "-", text)
    text = re.sub(r"-{2,}", "-", text).strip("-")
    return text or "template"


def fetch_json(url: str) -> object:
    req = urllib.request.Request(url, headers={"Accept": "application/json"})
    with urllib.request.urlopen(req, timeout=30) as resp:
        body = resp.read().decode("utf-8")
    return json.loads(body)


def main() -> int:
    api_base = os.environ.get("DOGRAH_API_BASE", "http://127.0.0.1:8000").rstrip("/")
    out_dir = Path(os.environ.get("OUT_DIR", "exports/workflow-templates")).resolve()
    out_dir.mkdir(parents=True, exist_ok=True)

    templates_url = f"{api_base}/api/v1/workflow/templates"
    data = fetch_json(templates_url)
    if not isinstance(data, list):
        print(f"Unexpected response from {templates_url}: expected list", file=sys.stderr)
        return 2

    index: list[dict[str, object]] = []
    for item in data:
        if not isinstance(item, dict):
            continue
        template_id = item.get("id")
        name = str(item.get("template_name") or f"template-{template_id}")
        desc = str(item.get("template_description") or "")
        payload = item.get("template_json")
        if payload is None:
            continue

        # UI "Upload Agent Definition" expects the same JSON body as:
        # POST /api/v1/workflow/create/definition
        # { "name": "...", "workflow_definition": { ... } }
        create_definition_payload = {
            "name": name,
            "workflow_definition": payload,
        }

        filename = f"{template_id:03d}-{slugify(name)}.json" if isinstance(template_id, int) else f"{slugify(name)}.json"
        path = out_dir / filename
        path.write_text(
            json.dumps(create_definition_payload, indent=2, ensure_ascii=False) + "\n",
            encoding="utf-8",
        )

        index.append(
            {
                "id": template_id,
                "name": name,
                "description": desc,
                "file": str(path),
            }
        )

    (out_dir / "_index.json").write_text(json.dumps(index, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    print(f"Exported {len(index)} templates to {out_dir}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
