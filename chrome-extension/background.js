async function flashBadge(text, color = "#16a34a") {
  await chrome.action.setBadgeBackgroundColor({ color });
  await chrome.action.setBadgeText({ text });
  setTimeout(() => {
    chrome.action.setBadgeText({ text: "" });
  }, 2000);
}

async function closeOtherTabsInWindow(windowId, keepTabId) {
  const tabs = await chrome.tabs.query({ windowId });
  const toClose = tabs.filter((t) => t.id !== keepTabId).map((t) => t.id);
  if (toClose.length > 0) {
    await chrome.tabs.remove(toClose);
  }
  return toClose.length;
}

async function collectDebugLogFromTab(tab) {
  const url = tab.url || "";
  if (!/^https?:|^file:/i.test(url)) {
    return {
      count: 0,
      text: "",
      restricted: true,
      note: "Chrome restricts script access on internal pages (e.g. chrome://). Open a normal website tab to copy its debug log."
    };
  }

  const results = await chrome.scripting.executeScript({
    target: { tabId: tab.id },
    world: "MAIN",
    func: () => {
      const logs = Array.isArray(window.__m908DebugLogs) ? window.__m908DebugLogs : [];
      const header = [
        `=== Chrome Debug Log ===`,
        `URL: ${location.href}`,
        `Title: ${document.title}`,
        `Timestamp: ${new Date().toISOString()}`,
        `User-Agent: ${navigator.userAgent}`,
        `Entries: ${logs.length}`,
        `========================`,
        ""
      ].join("\n");

      const body = logs.length > 0
        ? logs.map((l) => `[${l.ts}] [${l.level}] ${l.message}`).join("\n")
        : "(No console/error logs captured on this page yet. Reload page if extension was just installed.)";

      return { count: logs.length, text: header + body };
    }
  });

  return results?.[0]?.result ?? { count: 0, text: "" };
}

async function copyViaOffscreen(text) {
  const existing = await chrome.offscreen.hasDocument();
  if (!existing) {
    await chrome.offscreen.createDocument({
      url: "offscreen.html",
      reasons: ["CLIPBOARD"],
      justification: "Write active tab debug log to system clipboard on keyboard shortcut."
    });
  }
  const res = await chrome.runtime.sendMessage({
    target: "offscreen",
    type: "copy",
    text
  });
  return Boolean(res?.ok);
}

async function handleAction(actionName, copyInBackground) {
  const [activeTab] = await chrome.tabs.query({ active: true, currentWindow: true });
  if (!activeTab?.id) return { ok: false, error: "No active tab found." };

  let closedCount = 0;
  let logResult = null;

  if (actionName === "close-other-tabs" || actionName === "close-and-copy-debug") {
    closedCount = await closeOtherTabsInWindow(activeTab.windowId, activeTab.id);
  }

  if (actionName === "copy-debug-log" || actionName === "close-and-copy-debug") {
    logResult = await collectDebugLogFromTab(activeTab);
    if (copyInBackground && logResult.text) {
      await copyViaOffscreen(logResult.text);
    }
  }

  await flashBadge(logResult ? `${logResult.count}` : `-${closedCount}`);
  return { ok: true, closedCount, logResult };
}

chrome.commands.onCommand.addListener(async (command) => {
  try {
    await handleAction(command, true);
  } catch (err) {
    console.error("Command failed:", err);
    await flashBadge("ERR", "#dc2626");
  }
});

chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.target === "offscreen") return;
  (async () => {
    try {
      const res = await handleAction(message.action, false);
      sendResponse(res);
    } catch (err) {
      sendResponse({ ok: false, error: String(err) });
    }
  })();
  return true;
});
