const statusEl = document.getElementById("status");

async function trigger(action) {
  statusEl.style.color = "#a1a1aa";
  statusEl.textContent = "Running...";
  const res = await chrome.runtime.sendMessage({ action });
  if (res?.ok) {
    const parts = [];
    if (res.closedCount > 0) parts.push(`Closed ${res.closedCount} tab(s)`);
    if (res.logResult?.restricted) {
      parts.push(res.logResult.note);
    } else if (res.logResult) {
      parts.push(`Copied ${res.logResult.count} log entries`);
    }
    statusEl.style.color = res.logResult?.restricted ? "#fbbf24" : "#4ade80";
    statusEl.textContent = parts.length > 0 ? parts.join(" • ") : "Done";
  } else {
    statusEl.style.color = "#f87171";
    statusEl.textContent = res?.error || "Failed";
  }
}

document.getElementById("btn-both").addEventListener("click", () => trigger("close-and-copy-debug"));
document.getElementById("btn-close").addEventListener("click", () => trigger("close-other-tabs"));
document.getElementById("btn-copy").addEventListener("click", () => trigger("copy-debug-log"));
document.getElementById("open-shortcuts").addEventListener("click", async (e) => {
  e.preventDefault();
  await chrome.tabs.create({ url: "chrome://extensions/shortcuts" });
});
