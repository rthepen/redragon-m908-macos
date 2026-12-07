chrome.runtime.onMessage.addListener((message, _sender, sendResponse) => {
  if (message?.target !== "offscreen" || message?.type !== "copy") return;

  const ta = document.getElementById("clipboard-buffer");
  ta.value = message.text || "";
  ta.focus();
  ta.select();
  const ok = document.execCommand("copy");
  sendResponse({ ok });
});
