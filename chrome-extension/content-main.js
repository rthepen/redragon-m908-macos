(() => {
  if (window.__m908DebugInstalled) return;
  window.__m908DebugInstalled = true;

  const MAX_LOGS = 1000;
  const logs = [];
  window.__m908DebugLogs = logs;

  function formatArg(arg) {
    if (arg instanceof Error) {
      return `${arg.name}: ${arg.message}\n${arg.stack || ""}`;
    }
    if (typeof arg === "string") return arg;
    try {
      return JSON.stringify(arg);
    } catch {
      return String(arg);
    }
  }

  function pushLog(level, args) {
    const entry = {
      ts: new Date().toISOString(),
      level,
      message: Array.from(args).map(formatArg).join(" ")
    };
    logs.push(entry);
    if (logs.length > MAX_LOGS) {
      logs.shift();
    }
  }

  for (const level of ["log", "info", "warn", "error", "debug"]) {
    const orig = console[level].bind(console);
    console[level] = (...args) => {
      pushLog(level.toUpperCase(), args);
      return orig(...args);
    };
  }

  window.addEventListener("error", (event) => {
    const loc = event.filename ? ` (${event.filename}:${event.lineno}:${event.colno})` : "";
    const detail = event.error ? formatArg(event.error) : event.message;
    pushLog("UNCAUGHT_ERROR", [`${detail}${loc}`]);
  });

  window.addEventListener("unhandledrejection", (event) => {
    pushLog("UNHANDLED_REJECTION", [formatArg(event.reason)]);
  });

  const origFetch = window.fetch;
  if (typeof origFetch === "function") {
    window.fetch = async (...args) => {
      const reqUrl = typeof args[0] === "string" ? args[0] : args[0]?.url || "(unknown)";
      try {
        const res = await origFetch.apply(window, args);
        if (!res.ok) {
          pushLog("HTTP_ERROR", [`${res.status} ${res.statusText} — ${reqUrl}`]);
        }
        return res;
      } catch (err) {
        pushLog("FETCH_ERROR", [`${reqUrl} — ${formatArg(err)}`]);
        throw err;
      }
    };
  }
})();
