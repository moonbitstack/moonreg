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
    /* Easter-egg logos: each load independently rolls B-group 3% and C-group 1%.
       ?logo=b1|b2|c1|c3|d1|d2 forces a variant for one page view. */
    var alt = null;
    try {
      var wanted = (new URLSearchParams(location.search).get("logo") || "").toLowerCase();
      if (/^(b1|b2|c1|c3|d1|d2)$/.test(wanted)) {
        alt = wanted;
      }
    } catch (e) { /* older engines: fall back to the dice */ }
    if (!alt) {
      var roll = Math.random();
      if (roll < 0.03) {
        var sides = ["b1", "b2", "d1", "d2"];
        alt = sides[Math.floor(Math.random() * sides.length)];
      } else if (roll < 0.04) {
        var rares = ["c1", "c3"];
        alt = rares[Math.floor(Math.random() * rares.length)];
      }
    }
    if (alt) {
      root.dataset.logoAlt = alt;
    }
  } catch (e) {
    /* keep the static English, dark-first markup */
  }
})();
