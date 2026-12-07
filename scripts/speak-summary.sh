#!/usr/bin/env bash
set -euo pipefail

# Stop any currently playing speech if triggered again while speaking
if pgrep -x say >/dev/null 2>&1; then
    pkill -x say || true
    exit 0
fi

INPUT_TEXT="${1:-$(pbpaste)}"

if [ -z "${INPUT_TEXT// /}" ]; then
    say -v "Xander" -r 235 "Het klembord is leeg."
    exit 0
fi

SUMMARY="$(python3 - "$INPUT_TEXT" << 'PY'
import re, sys

text = sys.argv[1]

# Remove fenced code blocks and inline code
text = re.sub(r"\x60{3}.*?\x60{3}", " ", text, flags=re.S)
text = re.sub(r"\x60([^\x60]*)\x60", r"\1", text)
# Replace markdown links [label](url) with label
text = re.sub(r"\[([^\]]+)\]\([^)]+\)", r"\1", text)
# Remove bare URLs and file paths
text = re.sub(r"https?://\S+", "", text)
# Remove markdown headings, bullets, bold/italic markers
text = re.sub(r"^\s*[-*#>]+\s*", "", text, flags=re.M)
text = re.sub(r"[*_~]+", "", text)
# Collapse whitespace
text = re.sub(r"\s+", " ", text).strip()

if not text:
    print("Geen leesbare tekst gevonden.")
    sys.exit(0)

# Keep at most the first 2 sentences or ~260 characters
sentences = re.split(r"(?<=[.!?])\s+", text)
short = ""
for s in sentences[:2]:
    candidate = f"{short} {s}".strip()
    if len(candidate) > 260 and short:
        break
    short = candidate

if len(short) > 280:
    short = short[:277].rsplit(" ", 1)[0] + "..."

print(short)
PY
)"

say -v "Xander" -r 235 "$SUMMARY"
