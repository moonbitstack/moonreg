/* Shared behaviours: four-state theme with IANA time zone, English/Chinese
   switch, custom scrollbars state, copy pads, syntax tint, drag and select
   guards, and chapter tracking. */
(function () {
  "use strict";

  var root = document.documentElement;
  root.classList.add("js");
  var STORE_THEME = "moonreg.theme";
  var STORE_TZ = "moonreg.tz";
  var STORE_LANG = "moonreg.lang";
  var media = window.matchMedia ? window.matchMedia("(prefers-color-scheme: dark)") : null;

  function sessionGet(key) {
    try { return sessionStorage.getItem(key); } catch (e) { return null; }
  }
  function sessionSet(key, value) {
    try { sessionStorage.setItem(key, value); } catch (e) { /* private mode */ }
  }
  /* ---- locale ---- */

  function applyLocale(lang, persist) {
    root.lang = lang;
    if (persist) sessionSet(STORE_LANG, lang);
    var pairs = document.querySelectorAll("[data-aria-en]");
    for (var i = 0; i < pairs.length; i++) {
      var el = pairs[i];
      var val = el.getAttribute("data-aria-" + lang);
      if (val !== null) el.setAttribute("aria-label", val);
    }
    var titles = document.querySelectorAll("[data-title-en]");
    for (var j = 0; j < titles.length; j++) {
      var t = titles[j];
      var tv = t.getAttribute("data-title-" + lang);
      if (tv !== null) t.setAttribute("title", tv);
    }
    var phs = document.querySelectorAll("[data-ph-en]");
    for (var k = 0; k < phs.length; k++) {
      var p = phs[k];
      var pv = p.getAttribute("data-ph-" + lang);
      if (pv !== null) p.setAttribute("placeholder", pv);
    }
    var labels = document.querySelectorAll("[data-i18n-en]");
    for (var m = 0; m < labels.length; m++) {
      var l = labels[m];
      var lv = l.getAttribute("data-i18n-" + lang);
      if (lv !== null) l.textContent = lv;
    }
    var pageTitle = document.querySelector("title[data-title-en]");
    if (pageTitle) document.title = pageTitle.getAttribute("data-title-" + lang);
    var langButtons = document.querySelectorAll("[data-lang-set]");
    for (var n = 0; n < langButtons.length; n++) {
      var b = langButtons[n];
      b.setAttribute("aria-pressed", b.getAttribute("data-lang-set") === lang ? "true" : "false");
    }
  }

  document.addEventListener("click", function (event) {
    var btn = event.target.closest ? event.target.closest("[data-lang-set]") : null;
    if (!btn) return;
    applyLocale(btn.getAttribute("data-lang-set"), true);
  });

  /* ---- theme and time zone ---- */

  function hourInZone(tz) {
    try {
      var parts = new Intl.DateTimeFormat("en-US", { timeZone: tz, hour: "2-digit", hourCycle: "h23" }).formatToParts(new Date());
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].type === "hour") return parseInt(parts[i].value, 10);
      }
    } catch (e) { /* fall through */ }
    return new Date().getHours();
  }

  function effectiveTheme(mode, tz) {
    if (mode === "light" || mode === "dark") return mode;
    if (mode === "scheduled") {
      var h = hourInZone(tz);
      return (h >= 7 && h < 19) ? "light" : "dark";
    }
    return media && media.matches ? "dark" : "light";
  }

  function paintSchedule() {
    var note = document.querySelector("[data-schedule-note]");
    if (!note) return;
    var tz = root.dataset.tz || "UTC";
    var mode = root.dataset.themeMode || "system";
    var time = "";
    try {
      time = new Intl.DateTimeFormat("en-GB", { timeZone: tz, hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(new Date());
    } catch (e) { time = "--:--"; }
    var en = "Zone " + tz + " · local " + time + " · light 07:00–19:00 · " + (mode === "scheduled" ? "scheduled active" : "manual override");
    var zh = "时区 " + tz + " · 当地时间 " + time + " · 07:00–19:00 为浅色 · " + (mode === "scheduled" ? "定时已启用" : "手动覆盖中");
    note.setAttribute("data-i18n-en", en);
    note.setAttribute("data-i18n-zh", zh);
    note.textContent = root.lang === "zh" ? zh : en;
  }

  function applyTheme(mode, persist) {
    var tz = root.dataset.tz || sessionGet(STORE_TZ) || "UTC";
    root.dataset.themeMode = mode;
    root.dataset.theme = effectiveTheme(mode, tz);
    if (persist) sessionSet(STORE_THEME, mode);
    var buttons = document.querySelectorAll("[data-theme-mode]");
    for (var i = 0; i < buttons.length; i++) {
      var b = buttons[i];
      b.setAttribute("aria-pressed", b.getAttribute("data-theme-mode") === mode ? "true" : "false");
    }
    var toggles = document.querySelectorAll(".tz-toggle");
    for (var j = 0; j < toggles.length; j++) {
      toggles[j].setAttribute("aria-expanded", "false");
      var pop = toggles[j].parentElement ? toggles[j].parentElement.querySelector(".tz-pop") : null;
      if (pop) pop.hidden = true;
    }
    paintSchedule();
  }

  document.addEventListener("click", function (event) {
    var b = event.target.closest ? event.target.closest("[data-theme-mode]") : null;
    if (!b) return;
    applyTheme(b.getAttribute("data-theme-mode"), true);
  });

  if (media) {
    var onChange = function () {
      if ((root.dataset.themeMode || "system") === "system") applyTheme("system", false);
    };
    if (media.addEventListener) media.addEventListener("change", onChange);
    else if (media.addListener) media.addListener(onChange);
  }

  function offsetLabel(tz) {
    try {
      var parts = new Intl.DateTimeFormat("en-US", { timeZone: tz, timeZoneName: "shortOffset" }).formatToParts(new Date());
      for (var i = 0; i < parts.length; i++) {
        if (parts[i].type === "timeZoneName") return parts[i].value.replace("GMT", "UTC");
      }
    } catch (e) { /* ignore */ }
    return "";
  }

  function allZones() {
    var zones = [];
    try {
      if (typeof Intl.supportedValuesOf === "function") zones = Intl.supportedValuesOf("timeZone").slice();
    } catch (e) { zones = []; }
    if (!zones.length) {
      zones = ["UTC", "Asia/Shanghai", "Asia/Tokyo", "Asia/Singapore", "Asia/Kolkata", "Europe/London", "Europe/Berlin", "Europe/Paris", "America/New_York", "America/Chicago", "America/Los_Angeles", "Australia/Sydney"];
    }
    if (zones.indexOf("UTC") === -1) zones.unshift("UTC");
    return zones;
  }

  function buildZoneList(list, filter) {
    if (!list) return;
    list.innerHTML = "";
    var needle = (filter || "").trim().toLowerCase();
    var zones = allZones();
    var current = root.dataset.tz || "UTC";
    var shown = 0;
    for (var i = 0; i < zones.length; i++) {
      var zone = zones[i];
      if (needle && zone.toLowerCase().indexOf(needle) === -1) continue;
      var li = document.createElement("li");
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "tz-option";
      btn.setAttribute("role", "option");
      btn.setAttribute("data-tz", zone);
      btn.setAttribute("aria-selected", zone === current ? "true" : "false");
      var name = document.createElement("span");
      name.textContent = zone;
      var off = document.createElement("span");
      off.className = "utc";
      off.textContent = offsetLabel(zone);
      btn.appendChild(name);
      btn.appendChild(off);
      li.appendChild(btn);
      list.appendChild(li);
      shown++;
      if (shown >= 400) break;
    }
    if (!shown) {
      var empty = document.createElement("li");
      empty.className = "trace-empty";
      empty.textContent = root.lang === "zh" ? "没有匹配的 IANA 时区" : "No matching IANA time zone";
      list.appendChild(empty);
    }
  }

  function closeTz() {
    var pops = document.querySelectorAll(".tz-pop");
    for (var i = 0; i < pops.length; i++) pops[i].hidden = true;
    var toggles = document.querySelectorAll(".tz-toggle");
    for (var j = 0; j < toggles.length; j++) toggles[j].setAttribute("aria-expanded", "false");
  }

  function paintTz() {
    var tz = root.dataset.tz || "UTC";
    var labels = document.querySelectorAll("[data-tz-label]");
    for (var i = 0; i < labels.length; i++) labels[i].textContent = tz;
    paintSchedule();
  }

  document.addEventListener("click", function (event) {
    var toggle = event.target.closest ? event.target.closest(".tz-toggle") : null;
    if (toggle) {
      var wrap = toggle.parentElement;
      var pop = wrap ? wrap.querySelector(".tz-pop") : null;
      if (!pop) return;
      var opening = pop.hidden;
      closeTz();
      if (opening) {
        pop.hidden = false;
        toggle.setAttribute("aria-expanded", "true");
        var input = pop.querySelector(".tz-filter");
        var list = pop.querySelector(".tz-list");
        buildZoneList(list, input ? input.value : "");
        if (input) { input.value = ""; input.focus(); }
      }
      return;
    }
    var opt = event.target.closest ? event.target.closest(".tz-option") : null;
    if (opt) {
      var zone = opt.getAttribute("data-tz");
      if (zone) {
        root.dataset.tz = zone;
        sessionSet(STORE_TZ, zone);
        applyTheme(root.dataset.themeMode || "system", false);
        paintTz();
      }
      closeTz();
      return;
    }
    if (!event.target.closest || !event.target.closest(".tz-wrap")) closeTz();
  });

  document.addEventListener("input", function (event) {
    var input = event.target.closest ? event.target.closest(".tz-filter") : null;
    if (!input) return;
    var pop = input.closest(".tz-pop");
    buildZoneList(pop ? pop.querySelector(".tz-list") : null, input.value);
  });

  document.addEventListener("keydown", function (event) {
    if (event.key === "Escape") closeTz();
  });

  /* ---- page scrollbar state ---- */

  function markTop() {
    root.classList.toggle("at-top", window.scrollY === 0);
  }
  window.addEventListener("scroll", markTop, { passive: true });
  markTop();

  /* ---- no dragging and no page-wide select-all ---- */

  document.addEventListener("dragstart", function (event) {
    var t = event.target;
    if (t && t.closest && t.closest("input, textarea")) return;
    event.preventDefault();
  });

  document.addEventListener("keydown", function (event) {
    if (!(event.ctrlKey || event.metaKey) || event.altKey) return;
    var key = (event.key || "").toLowerCase();
    if (key !== "a") return;
    var target = event.target;
    if (target && (target.tagName === "INPUT" || target.tagName === "TEXTAREA" || target.isContentEditable)) return;
    event.preventDefault();
    var selection = window.getSelection();
    var host = target && target.closest ? target.closest("pre") : null;
    if (!host && selection && selection.anchorNode) {
      var node = selection.anchorNode;
      var el = node.nodeType === 1 ? node : node.parentElement;
      host = el && el.closest ? el.closest("pre") : null;
    }
    if (host && selection) {
      var range = document.createRange();
      range.selectNodeContents(host);
      selection.removeAllRanges();
      selection.addRange(range);
    }
  });

  /* ---- copy pads ---- */

  document.addEventListener("click", function (event) {
    var btn = event.target.closest ? event.target.closest("[data-copy], .copy") : null;
    if (!btn) return;
    var text = btn.getAttribute("data-copy");
    if (!text) {
      var scope = btn.closest(".code-panel, .pac-box, .cmd");
      var pre = scope ? scope.querySelector("pre") : null;
      text = pre ? pre.innerText : "";
    }
    if (!text && btn.closest(".cmd")) {
      var c = btn.closest(".cmd").querySelector("code");
      text = c ? c.textContent : "";
    }
    var done = function () {
      var old = btn.textContent;
      btn.textContent = root.lang === "zh" ? "已复制" : "Copied";
      btn.classList.add("done");
      setTimeout(function () { btn.textContent = old; btn.classList.remove("done"); }, 1400);
    };
    if (navigator.clipboard && navigator.clipboard.writeText) {
      navigator.clipboard.writeText(text).then(done, function () { btn.textContent = "Ctrl+C"; });
    } else {
      btn.textContent = "Ctrl+C";
    }
  });

  /* ---- syntax tint for MoonBit blocks ---- */

  var KEYWORDS = {
    "pub": 1, "fn": 1, "let": 1, "mut": 1, "match": 1, "test": 1, "if": 1,
    "else": 1, "for": 1, "in": 1, "while": 1, "return": 1, "raise": 1,
    "catch": 1, "true": 1, "false": 1, "type": 1, "struct": 1, "enum": 1,
    "trait": 1, "impl": 1, "with": 1, "as": 1, "extern": 1, "suberror": 1
  };

  function escapeHtml(text) {
    return text.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
  }

  function tint(code) {
    var source = code.textContent;
    var out = "";
    var re = /(\/\/[^\n]*)|("(?:\\.|[^"\\])*")|(b'(?:\\.|[^'\\])*')|('(?:\\.|[^'\\])*')|(@[A-Za-z_][\w]*)|(0x[0-9A-Fa-f_]+|0b[01_]+|\d[\d_]*(?:\.\d+)?(?:UL?|U|L)?)|([A-Za-z_][\w]*)/g;
    var last = 0;
    var m;
    while ((m = re.exec(source)) !== null) {
      if (m.index > last) out += escapeHtml(source.slice(last, m.index));
      var tok = m[0];
      var cls = "";
      if (m[1]) cls = "tok-com";
      else if (m[2] || m[3] || m[4]) cls = "tok-str";
      else if (m[5]) cls = "tok-type";
      else if (m[6]) cls = "tok-num";
      else if (m[7]) {
        if (KEYWORDS[tok]) cls = "tok-kw";
        else if (/^[A-Z]/.test(tok)) cls = "tok-type";
      }
      out += cls ? '<span class="' + cls + '">' + escapeHtml(tok) + "</span>" : escapeHtml(tok);
      last = re.lastIndex;
    }
    if (last < source.length) out += escapeHtml(source.slice(last));
    code.innerHTML = out;
    code.setAttribute("data-tinted", "1");
  }

  var codeBlocks = document.querySelectorAll('pre[data-lang="mbt"] > code, pre[data-lang="moonbit"] > code');
  for (var c = 0; c < codeBlocks.length; c++) tint(codeBlocks[c]);

  /* ---- reveal ---- */

  var reveals = document.querySelectorAll(".reveal");
  if (!("IntersectionObserver" in window) || (window.matchMedia && window.matchMedia("(prefers-reduced-motion: reduce)").matches)) {
    for (var r = 0; r < reveals.length; r++) reveals[r].classList.add("in");
  } else {
    var io = new IntersectionObserver(function (entries) {
      for (var e = 0; e < entries.length; e++) {
        if (entries[e].isIntersecting) {
          entries[e].target.classList.add("in");
          io.unobserve(entries[e].target);
        }
      }
    }, { rootMargin: "0px 0px -7% 0px", threshold: 0.04 });
    for (var q = 0; q < reveals.length; q++) io.observe(reveals[q]);
  }

  /* ---- guide chapter tracking ---- */

  var tocLinks = document.querySelectorAll(".toc a[href^='#']");
  var chapters = document.querySelectorAll(".chapter[id]");
  if (tocLinks.length && chapters.length && "IntersectionObserver" in window) {
    var spy = new IntersectionObserver(function (entries) {
      for (var e = 0; e < entries.length; e++) {
        if (!entries[e].isIntersecting) continue;
        var id = entries[e].target.id;
        for (var t = 0; t < tocLinks.length; t++) {
          tocLinks[t].classList.toggle("active", tocLinks[t].getAttribute("href") === "#" + id);
        }
      }
    }, { rootMargin: "-18% 0px -68% 0px", threshold: 0.01 });
    for (var ch = 0; ch < chapters.length; ch++) spy.observe(chapters[ch]);
  }

  /* ---- occasional alternate logo ---- */

  var altLogo = root.dataset.logoAlt;
  if (altLogo) {
    var altSrc = "assets/logo-" + altLogo + ".svg";
    var logoImgs = document.querySelectorAll('img[src$="assets/logo.svg"]');
    for (var ai = 0; ai < logoImgs.length; ai++) logoImgs[ai].setAttribute("src", altSrc);
    var logoUses = document.querySelectorAll("svg.hero-art image");
    for (var au = 0; au < logoUses.length; au++) logoUses[au].setAttribute("href", altSrc);
    var iconLinks = document.querySelectorAll('link[rel="icon"]');
    for (var ak = 0; ak < iconLinks.length; ak++) iconLinks[ak].setAttribute("href", altSrc);
  }

  /* ---- boot the controls ---- */

  applyLocale(root.lang === "zh" ? "zh" : "en", false);
  var mode = root.dataset.themeMode || ((root.dataset.theme === "light" || root.dataset.theme === "dark") ? "system" : "system");
  applyTheme(mode, false);
  paintTz();
  setInterval(function () {
    if ((root.dataset.themeMode || "system") === "scheduled") applyTheme("scheduled", false);
    paintSchedule();
  }, 30000);
})();
