/* Resolve theme and language before first paint so the page never flashes the
   wrong board or the wrong language. Theme and time zone live in sessionStorage;
   a reload returns to the system theme. */
(function () {
  try {
    var root = document.documentElement;
    var stored = null;
    var nav = performance.getEntriesByType && performance.getEntriesByType("navigation")[0];
    if (nav && nav.type === "reload") {
      sessionStorage.removeItem("moonreg.theme");
    } else {
      stored = sessionStorage.getItem("moonreg.theme");
    }
    var mode = (stored === "light" || stored === "dark" || stored === "scheduled" || stored === "system") ? stored : "system";
    var tz = sessionStorage.getItem("moonreg.tz") || "";
    if (!tz) {
      try { tz = Intl.DateTimeFormat().resolvedOptions().timeZone || "UTC"; } catch (e) { tz = "UTC"; }
    }
    var effective = mode;
    if (mode === "system") {
      effective = (window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches) ? "dark" : "light";
    } else if (mode === "scheduled") {
      var hour = null;
      try {
        var parts = new Intl.DateTimeFormat("en-US", { timeZone: tz, hour: "2-digit", hourCycle: "h23" }).formatToParts(new Date());
        for (var i = 0; i < parts.length; i++) {
          if (parts[i].type === "hour") { hour = parseInt(parts[i].value, 10); }
        }
      } catch (e) { hour = new Date().getHours(); }
      if (hour === null || isNaN(hour)) { hour = new Date().getHours(); }
      effective = (hour >= 7 && hour < 19) ? "light" : "dark";
    }
    root.dataset.theme = effective;
    root.dataset.themeMode = mode;
    root.dataset.tz = tz;
    var lang = sessionStorage.getItem("moonreg.lang");
    if (lang !== "zh" && lang !== "en") {
      var first = (navigator.languages && navigator.languages[0]) || navigator.language || "en";
      lang = /^zh/i.test(first) ? "zh" : "en";
    }
    root.lang = lang;
  } catch (e) {
    /* keep the static English, dark-first markup */
  }
})();
