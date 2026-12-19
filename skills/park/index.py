#!/usr/bin/env python3
"""Rebuild INDEX.md in the parked folder from the front matter of each item and print it."""
import os
import pathlib


def front_matter(path):
    lines = path.read_text().splitlines()
    meta = {}
    if lines[:1] != ["---"]:
        return meta
    for line in lines[1:]:
        if line == "---":
            break
        key, sep, value = line.partition(":")
        if sep:
            meta[key.strip()] = value.strip()
    return meta


def main():
    folder = pathlib.Path(os.environ.get("VALET_DIR") or pathlib.Path.home() / "valet")
    items = [front_matter(path) | {"file": path.name} for path in folder.glob("*.md") if path.name != "INDEX.md"]
    if not items:
        print(f"Nothing is parked in {folder}.")
        return
    items.sort(key=lambda meta: meta.get("updated", ""), reverse=True)
    rows = ["| Status | Updated | Title | Project | Summary |", "|---|---|---|---|---|"]
    for meta in items:
        cell = {key: meta.get(key, "").replace("|", "\\|") for key in ("status", "updated", "title", "project", "summary")}
        title = cell["title"] or meta["file"]
        rows.append(f"| {cell['status']} | {cell['updated']} | [{title}]({meta['file']}) | {cell['project']} | {cell['summary']} |")
    text = "# Valet: parked work\n\nGenerated from the front matter of each file. Do not edit by hand.\n\n" + "\n".join(rows) + "\n"
    try:
        (folder / "INDEX.md").write_text(text)
    except OSError:
        pass  # A read-only session can still list.
    print(text, end="")


if __name__ == "__main__":
    main()
