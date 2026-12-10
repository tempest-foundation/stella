#!/usr/bin/env python3
"""Generate and validate the stellalib-c LLVM-libc-style implementation status report."""

from __future__ import annotations

import argparse
import json
import sys
from pathlib import Path

VALID_STATUSES = ("implemented", "partial", "missing")
VALID_STANDARDS = ("C23", "POSIX")

STATUS_BADGES = {
    "implemented": "Implemented",
    "partial": "Partial",
    "missing": "Missing",
}


def validate_db(data: dict) -> list[str]:
    errors: list[str] = []
    if not isinstance(data, dict) or "headers" not in data:
        return ["Root must be an object with a 'headers' list."]
    headers = data["headers"]
    if not isinstance(headers, list):
        return ["'headers' must be a list."]

    seen_headers: set[str] = set()
    for idx, hdr in enumerate(headers):
        if not isinstance(hdr, dict):
            errors.append(f"headers[{idx}] must be an object.")
            continue
        hname = hdr.get("name")
        if not isinstance(hname, str) or not hname:
            errors.append(f"headers[{idx}] missing valid 'name'.")
            continue
        if hname in seen_headers:
            errors.append(f"Duplicate header '{hname}'.")
        seen_headers.add(hname)

        funcs = hdr.get("functions", [])
        if not isinstance(funcs, list):
            errors.append(f"Header '{hname}': 'functions' must be a list.")
            continue

        seen_funcs: set[str] = set()
        for fidx, fn in enumerate(funcs):
            if not isinstance(fn, dict):
                errors.append(f"Header '{hname}' functions[{fidx}] must be an object.")
                continue
            fname = fn.get("name")
            if not isinstance(fname, str) or not fname:
                errors.append(f"Header '{hname}' functions[{fidx}] missing 'name'.")
                continue
            if fname in seen_funcs:
                errors.append(f"Header '{hname}': duplicate function '{fname}'.")
            seen_funcs.add(fname)

            std = fn.get("standard")
            if std not in VALID_STANDARDS:
                errors.append(
                    f"Header '{hname}' function '{fname}': invalid standard '{std}'."
                )
            status = fn.get("status")
            if status not in VALID_STATUSES:
                errors.append(
                    f"Header '{hname}' function '{fname}': invalid status '{status}'."
                )
    return errors


def pct(num: int, den: int) -> str:
    if den == 0:
        return "N/A"
    return f"{(num * 100.0) / den:.1f}%"


def render_markdown(data: dict) -> str:
    headers = data["headers"]

    total_counts = {s: 0 for s in VALID_STATUSES}
    std_counts = {std: {s: 0 for s in VALID_STATUSES} for std in VALID_STANDARDS}

    header_rows: list[tuple[str, str, int, int, int, int]] = []
    for hdr in headers:
        counts = {s: 0 for s in VALID_STATUSES}
        for fn in hdr.get("functions", []):
            st = fn["status"]
            sd = fn["standard"]
            counts[st] += 1
            total_counts[st] += 1
            std_counts[sd][st] += 1
        htot = sum(counts.values())
        header_rows.append(
            (
                hdr["name"],
                hdr.get("standard", "C23"),
                counts["implemented"],
                counts["partial"],
                counts["missing"],
                htot,
            )
        )

    grand_total = sum(total_counts.values())

    lines: list[str] = [
        "# stellalib-c Implementation Status",
        "",
        "Auto-generated from [`status/headers.json`](status/headers.json) by [`status/gen_status.py`](status/gen_status.py).",
        "",
        "## Overall Coverage",
        "",
        "| Scope | Implemented | Partial | Missing | Total | Coverage |",
        "| --- | ---: | ---: | ---: | ---: | ---: |",
        f"| **All (C23 + POSIX)** | {total_counts['implemented']} | {total_counts['partial']} | {total_counts['missing']} | {grand_total} | **{pct(total_counts['implemented'], grand_total)}** |",
    ]
    for std in VALID_STANDARDS:
        sc = std_counts[std]
        stot = sum(sc.values())
        lines.append(
            f"| {std} | {sc['implemented']} | {sc['partial']} | {sc['missing']} | {stot} | {pct(sc['implemented'], stot)} |"
        )

    lines.extend(
        [
            "",
            "## Header Summary",
            "",
            "| Header | Standard | Implemented | Partial | Missing | Total | Coverage |",
            "| --- | --- | ---: | ---: | ---: | ---: | ---: |",
        ]
    )
    for hname, hstd, imp, part, miss, htot in header_rows:
        anchor = hname.replace(".", "").replace("/", "")
        lines.append(
            f"| [`<{hname}>`](#{anchor}) | {hstd} | {imp} | {part} | {miss} | {htot} | {pct(imp, htot)} |"
        )

    lines.extend(["", "## Per-Header Status", ""])
    for hdr in headers:
        hname = hdr["name"]
        lines.append(f"### `<{hname}>`")
        lines.append("")
        if hdr.get("notes"):
            lines.append(hdr["notes"])
            lines.append("")
        funcs = hdr.get("functions", [])
        if not funcs:
            lines.append("_No functions tracked (types/macros only)._")
            lines.append("")
            continue
        lines.append("| Function | Standard | Status | Stella Target | Notes |")
        lines.append("| --- | --- | --- | --- | --- |")
        for fn in funcs:
            target = f"`{fn['stella_target']}`" if fn.get("stella_target") else "-"
            notes = fn.get("notes", "") or "-"
            lines.append(
                f"| `{fn['name']}` | {fn['standard']} | {STATUS_BADGES[fn['status']]} | {target} | {notes} |"
            )
        lines.append("")

    return "\n".join(lines)


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--input", required=True, type=Path, help="Path to headers.json")
    parser.add_argument("--output", type=Path, help="Path to write STATUS.md")
    parser.add_argument(
        "--check",
        action="store_true",
        help="Validate database schema without writing output",
    )
    args = parser.parse_args()

    with args.input.open("r", encoding="utf-8") as f:
        data = json.load(f)

    errors = validate_db(data)
    if errors:
        for err in errors:
            print(f"ERROR: {err}", file=sys.stderr)
        return 1

    if args.output and not args.check:
        md = render_markdown(data)
        args.output.write_text(md, encoding="utf-8")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
