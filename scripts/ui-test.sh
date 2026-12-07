#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/.." && pwd)"
APP_PATH="$ROOT_DIR/dist/M908 Studio.app"

if [ ! -d "$APP_PATH" ]; then
    echo "App bundle not found. Building..."
    "$ROOT_DIR/scripts/build-app.sh"
fi

pkill -x M908Studio 2>/dev/null || true
sleep 0.5

echo "Launching M908 Studio.app in --sim mode..."
open -na "$APP_PATH" --args --sim

# Wait for window to appear
for _ in $(seq 1 20); do
    COUNT=$(osascript -l JavaScript -e 'try { Application("System Events").processes.byName("M908Studio").windows.length } catch (e) { 0 }' 2>/dev/null || echo 0)
    if [ "$COUNT" -ge 1 ]; then
        break
    fi
    sleep 0.5
done

osascript -e 'tell application "M908 Studio" to activate'
sleep 0.5

echo "Running automated Accessibility UI control test..."
osascript -l JavaScript -e '
const se = Application("System Events");
const proc = se.processes.byName("M908Studio");
const win = proc.windows[0];

function findByIdentifier(id) {
  const els = win.entireContents();
  for (let i = 0; i < els.length; i++) {
    try {
      const e = els[i];
      if (e.attributes.byName("AXIdentifier").value() === id) return e;
    } catch (_) {}
  }
  return null;
}

function hasStaticText(substr) {
  const els = win.entireContents();
  for (let i = 0; i < els.length; i++) {
    try {
      const e = els[i];
      if (e.role() === "AXStaticText") {
        const v = String(e.value() || e.name() || "");
        if (v.includes(substr)) return true;
      }
    } catch (_) {}
  }
  return false;
}

function assert(cond, msg) {
  if (!cond) throw new Error("UI TEST FAILED: " + msg);
  console.log("PASS: " + msg);
}

assert(hasStaticText("M908 Simulator (--sim)"), "Simulator mode active");

// 1. Navigate to DPI & Polling
const dpiBtn = findByIdentifier("section.DPI & Polling");
assert(dpiBtn !== null, "Found section.DPI & Polling");
dpiBtn.click();
delay(0.3);
assert(hasStaticText("DPI & Polling Rate"), "DPI & Polling view rendered");

// 2. Navigate to RGB Lighting
const rgbBtn = findByIdentifier("section.RGB Lighting");
assert(rgbBtn !== null, "Found section.RGB Lighting");
rgbBtn.click();
delay(0.3);
assert(hasStaticText("RGB Lighting"), "RGB Lighting view rendered");

// 3. Navigate to Macros
const macroBtn = findByIdentifier("section.Macros");
assert(macroBtn !== null, "Found section.Macros");
macroBtn.click();
delay(0.3);
assert(hasStaticText("max onboard events"), "Macros view rendered");

// 3b. Navigate to Input Tester
const testerBtn = findByIdentifier("section.Input Tester");
assert(testerBtn !== null, "Found section.Input Tester");
testerBtn.click();
delay(0.3);
assert(hasStaticText("Live Input Tester"), "Input Tester view rendered");

// 4. Navigate to Backups & JSON
const backupBtn = findByIdentifier("section.Backups & JSON");
assert(backupBtn !== null, "Found section.Backups & JSON");
backupBtn.click();
delay(0.3);
assert(hasStaticText("Backups & Gemini JSON"), "Backups & JSON view rendered");

// 5. Return to Buttons and select Side 2
const buttonsBtn = findByIdentifier("section.Buttons");
buttonsBtn.click();
delay(0.3);
const side2 = findByIdentifier("slot.side_2");
assert(side2 !== null, "Found slot.side_2");
side2.click();
delay(0.3);
assert(hasStaticText("Side 2"), "Inspector switched to Side 2");

// 6. Open Paste JSON sheet and close it
const pasteBtn = findByIdentifier("toolbar.pasteJSON");
assert(pasteBtn !== null, "Found toolbar.pasteJSON");
pasteBtn.click();
delay(0.4);
assert(win.sheets.length === 1, "Paste JSON sheet opened");
se.keyCode(53); // Escape
delay(0.3);
assert(win.sheets.length === 0, "Paste JSON sheet dismissed");

"ALL_UI_TESTS_PASSED";
'

pkill -x M908Studio 2>/dev/null || true
echo "UI test completed successfully."
