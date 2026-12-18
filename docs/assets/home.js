/* Home page readout and bus timing diagram. Every register value, refusal
   message and trace entry comes from the compiled engine in docs/engine/;
   this file only lays out the returned snapshots as HTML and SVG. */
(function () {
  "use strict";
  var list = document.getElementById("live-steps");
  if (!list) return;
  var regs = document.getElementById("live-regs");
  var lamp = document.getElementById("engine-lamp");
  var canvas = document.getElementById("timing-canvas");
  var notes = document.getElementById("timing-notes");
  var summary = document.getElementById("timing-summary");
  var SVG_NS = "http://www.w3.org/2000/svg";

  function node(tag, cls, text) {
    var el = document.createElement(tag);
    if (cls) el.className = cls;
    if (text !== undefined) el.textContent = text;
    return el;
  }

  function svgNode(tag, attrs, text) {
    var el = document.createElementNS(SVG_NS, tag);
    if (attrs) {
      for (var key in attrs) {
        if (Object.prototype.hasOwnProperty.call(attrs, key)) el.setAttribute(key, attrs[key]);
      }
    }
    if (text !== undefined) el.textContent = text;
    return el;
  }

  function addRow(index, label, text, status) {
    var li = document.createElement("li");
    if (status === "ok") li.className = "is-ok";
    else if (status === "refused") li.className = "is-refused";
    li.appendChild(node("span", "l-idx", index));
    li.appendChild(node("b", "", label));
    li.appendChild(node("span", "l-txt", text));
    list.appendChild(li);
  }

  function renderRegs(snapshot) {
    if (!regs) return;
    regs.innerHTML = "";
    var wanted = ["CTRL", "STATUS", "IRQ"];
    var byName = {};
    for (var i = 0; i < snapshot.registers.length; i++) byName[snapshot.registers[i].name] = snapshot.registers[i];
    for (var j = 0; j < wanted.length; j++) {
      var reg = byName[wanted[j]];
      if (!reg) continue;
      var item = node("span", "reg-chip");
      item.appendChild(node("b", "", reg.name));
      item.appendChild(node("code", "", reg.value === null ? "write-only" : reg.value));
      regs.appendChild(item);
    }
  }

  function missing() {
    list.innerHTML = "";
    addRow("!", "engine", "docs/engine/moonreg.js is not built in this checkout. See the Docs workflow.", "refused");
    if (lamp) {
      lamp.textContent = "engine offline";
      lamp.classList.add("offline");
    }
    if (canvas) {
      canvas.innerHTML = "";
      canvas.appendChild(node("div", "timing-placeholder", "docs/engine/moonreg.js could not be loaded."));
    }
    if (notes) {
      notes.innerHTML = "";
      var li = node("li", "tnote refused");
      li.appendChild(node("b", "", "T0"));
      li.appendChild(node("span", "", "engine offline · build src/examples/browser and copy browser.js to docs/engine/moonreg.js"));
      notes.appendChild(li);
    }
    if (summary) summary.textContent = "no engine in this checkout";
  }

  function hexCellPath(x1, x2, yTop, yBot, chamfer) {
    var mid = (yTop + yBot) / 2;
    return (
      "M" + (x1 + chamfer) + " " + yTop +
      " H" + (x2 - chamfer) +
      " L" + x2 + " " + mid +
      " L" + (x2 - chamfer) + " " + yBot +
      " H" + (x1 + chamfer) +
      " L" + x1 + " " + mid + " Z"
    );
  }

  function renderTiming(slots) {
    if (!canvas) return;
    var before = 96;
    var slotW = 344;
    var right = 14;
    var width = before + slots.length * slotW + right;
    var height = 290;
    var x0 = before;
    var xEnd = before + slots.length * slotW;
    var y = { clkHi: 46, clkLo: 64, csHi: 86, csLo: 104, wrHi: 116, wrLo: 134, rdHi: 146, addrTop: 178, addrBot: 206, dataTop: 218, dataBot: 246, cap: 274 };

    var svg = svgNode("svg", {
      "class": "timing-svg",
      viewBox: "0 0 " + width + " " + height,
      role: "img",
      "aria-label": "SimBus timing diagram: clock, chip select, write strobe, read strobe, address and data lanes across " + slots.length + " slots"
    });
    svg.appendChild(svgNode("title", null, "SimBus capture"));

    /* cycle grid lines and ruler ticks */
    var cycles = slots.length * 4;
    var cycleW = slotW / 4;
    for (var c = 0; c <= cycles; c++) {
      var gx = x0 + c * cycleW;
      svg.appendChild(svgNode("line", { "class": c % 4 === 0 ? "tg-grid major" : "tg-grid", x1: gx, y1: 32, x2: gx, y2: 258 }));
    }
    for (var r = 0; r <= cycles; r++) {
      var rx = x0 + r * cycleW;
      var h = r % 4 === 0 ? 8 : 4;
      svg.appendChild(svgNode("line", { "class": "tg-tick", x1: rx, y1: 26 - h, x2: rx, y2: 26 }));
    }

    /* slot bands: setup and hold windows, refused zone */
    for (var i = 0; i < slots.length; i++) {
      var sl = slots[i];
      var s = x0 + i * slotW;
      if (sl.kind === "transfer") {
        svg.appendChild(svgNode("rect", { "class": "tg-band", x: s + 43, y: 32, width: 43, height: 226 }));
        svg.appendChild(svgNode("rect", { "class": "tg-band", x: s + 215, y: 32, width: 43, height: 226 }));
        svg.appendChild(svgNode("text", { "class": "tg-band-txt", x: s + 64.5, y: 40, "text-anchor": "middle" }, "setup"));
        svg.appendChild(svgNode("text", { "class": "tg-band-txt", x: s + 236.5, y: 40, "text-anchor": "middle" }, "hold"));
      } else {
        svg.appendChild(svgNode("rect", { "class": "tg-refused-zone", x: s + 43, y: 32, width: 258, height: 226 }));
        svg.appendChild(svgNode("text", { "class": "tg-band-txt bad", x: s + 172, y: 40, "text-anchor": "middle" }, "no bus cycle"));
      }
    }

    /* clock */
    var clockD = "M" + x0 + " " + y.clkLo;
    for (var cyc = 0; cyc < cycles; cyc++) {
      var cx = x0 + cyc * cycleW;
      clockD += " V" + y.clkHi + " H" + (cx + cycleW / 2) + " V" + y.clkLo + " H" + (cx + cycleW);
    }
    svg.appendChild(svgNode("path", { "class": "tg-wave clk", d: clockD }));

    /* chip select and write strobe: low windows inside each transfer slot */
    var csD = "M" + x0 + " " + y.csHi;
    var wrD = "M" + x0 + " " + y.wrHi;
    for (var k = 0; k < slots.length; k++) {
      if (slots[k].kind !== "transfer") continue;
      var sx = x0 + k * slotW;
      csD += " H" + (sx + 43) + " V" + y.csLo + " H" + (sx + 258) + " V" + y.csHi;
      wrD += " H" + (sx + 86) + " V" + y.wrLo + " H" + (sx + 215) + " V" + y.wrHi;
    }
    csD += " H" + xEnd;
    wrD += " H" + xEnd;
    svg.appendChild(svgNode("path", { "class": "tg-wave cs", d: csD }));
    svg.appendChild(svgNode("path", { "class": "tg-wave wr", d: wrD }));
    svg.appendChild(svgNode("path", { "class": "tg-wave rd", d: "M" + x0 + " " + y.rdHi + " H" + xEnd }));

    /* address and data bus cells, slot captions */
    for (var m = 0; m < slots.length; m++) {
      var slot = slots[m];
      var bx = x0 + m * slotW;
      var refused = slot.kind !== "transfer";
      var addrCls = refused ? "tg-bus bad" : "tg-bus";
      var dataCls = refused ? "tg-bus bad" : "tg-bus data";
      svg.appendChild(svgNode("path", { "class": addrCls, d: hexCellPath(bx + 26, bx + 318, y.addrTop, y.addrBot, 9) }));
      svg.appendChild(svgNode("path", { "class": dataCls, d: hexCellPath(bx + 26, bx + 318, y.dataTop, y.dataBot, 9) }));
      var mid = function (top, bot) { return (top + bot) / 2 + 4; };
      if (refused) {
        var off = /offset=(\d+)/.exec(slot.snap.message || "");
        var addrText = off ? "offset +" + off[1] + " · not driven" : "address not driven";
        svg.appendChild(svgNode("text", { "class": "tg-cell bad", x: bx + 172, y: mid(y.addrTop, y.addrBot), "text-anchor": "middle" }, addrText));
        svg.appendChild(svgNode("text", { "class": "tg-cell bad", x: bx + 172, y: mid(y.dataTop, y.dataBot), "text-anchor": "middle" }, "no data"));
      } else {
        var ev = slot.event;
        svg.appendChild(svgNode("text", { "class": "tg-cell", x: bx + 172, y: mid(y.addrTop, y.addrBot), "text-anchor": "middle" }, ev.addr));
        svg.appendChild(svgNode("text", { "class": "tg-cell val", x: bx + 172, y: mid(y.dataTop, y.dataBot), "text-anchor": "middle" }, "0x" + ev.value));
      }
      var label = refused ? "T" + (m + 1) + " · refused before the bus" : "T" + (m + 1) + " · " + (m === 0 ? "write" : "raw write") + " " + slot.event.addr;
      svg.appendChild(svgNode("text", { "class": refused ? "tg-cap bad" : "tg-cap", x: bx + 172, y: y.cap, "text-anchor": "middle" }, label));
    }

    /* lane names */
    var names = [
      ["CLK", 59, ""],
      ["/CS", 99, ""],
      ["/WR", 129, ""],
      ["/RD", 159, ""],
      ["ADDR", 190, "[31:0]"],
      ["DATA", 230, "[31:0]"]
    ];
    for (var n = 0; n < names.length; n++) {
      svg.appendChild(svgNode("text", { "class": "tg-name", x: 10, y: names[n][1] }, names[n][0]));
      if (names[n][2]) svg.appendChild(svgNode("text", { "class": "tg-sub", x: 10, y: names[n][1] + 11 }, names[n][2]));
    }

    /* scan cursor: a thin gold sweep over the capture */
    var scan = svgNode("g", { "class": "tg-scan" });
    var line = svgNode("line", { x1: x0, y1: 30, x2: x0, y2: 260 });
    var a1 = svgNode("animate", { attributeName: "x1", values: x0 + ";" + xEnd + ";" + x0, dur: "9s", repeatCount: "indefinite" });
    var a2 = svgNode("animate", { attributeName: "x2", values: x0 + ";" + xEnd + ";" + x0, dur: "9s", repeatCount: "indefinite" });
    line.appendChild(a1);
    line.appendChild(a2);
    scan.appendChild(line);
    svg.appendChild(scan);

    canvas.innerHTML = "";
    canvas.appendChild(svg);
  }

  function renderNotes(slots) {
    if (!notes) return;
    notes.innerHTML = "";
    for (var i = 0; i < slots.length; i++) {
      var sl = slots[i];
      var refused = sl.kind !== "transfer";
      var li = node("li", "tnote " + (refused ? "refused" : "ok"));
      li.appendChild(node("b", "", "T" + (i + 1)));
      var body = node("div", "t-body");
      var kind = refused ? "refused before the bus" : i === 0 ? "typed write · Reg[ReadWrite]" : "raw write · MmioBus::write_u32";
      body.appendChild(node("span", "t-kind", kind));
      body.appendChild(node("p", "t-msg", sl.snap.message || ""));
      li.appendChild(body);
      notes.appendChild(li);
    }
  }

  import(new URL("engine/moonreg.js", document.baseURI).href).then(function (engine) {
    var describe = JSON.parse(engine.demo_describe());
    var s0 = JSON.parse(engine.demo_reset());
    var s1 = JSON.parse(engine.demo_write("CTRL", "0x00000151"));
    var s2 = JSON.parse(engine.demo_raw("write", "0x04", "0x00000000"));
    var s3 = JSON.parse(engine.demo_probe_read("0x40"));

    /* hero readout */
    list.innerHTML = "";
    addRow("01", "power-on", "SVD " + describe.device + " / " + describe.peripheral.name + " parsed at " + describe.base, "ok");
    addRow("02", describe.peripheral.registers[0].name + " write", s1.message, s1.status);
    addRow("03", "STATUS raw", s2.message, s2.status);
    addRow("04", "offset 0x40", s3.message, s3.status);
    renderRegs(s3);
    if (lamp) {
      lamp.textContent = "engine online";
      lamp.classList.add("online");
    }

    /* timing slots from the real trace deltas */
    var slots = [];
    var snaps = [s1, s2, s3];
    var seen = s0.trace ? s0.trace.length : 0;
    for (var i = 0; i < snaps.length; i++) {
      var snap = snaps[i];
      var trace = snap.trace || [];
      var fresh = trace.slice(seen);
      seen = trace.length;
      for (var j = 0; j < fresh.length; j++) {
        slots.push({ kind: "transfer", event: fresh[j], snap: snap });
      }
      if (!fresh.length && snap.status !== "ok") {
        slots.push({ kind: "refused", snap: snap });
      }
    }
    var transfers = 0;
    var refusals = 0;
    for (var t = 0; t < slots.length; t++) {
      if (slots[t].kind === "transfer") transfers++; else refusals++;
    }
    if (summary) {
      summary.textContent = transfers + " bus transfer" + (transfers === 1 ? "" : "s") + " · " + refusals + " refused before the bus";
    }
    renderTiming(slots);
    renderNotes(slots);
  }).catch(missing);
})();
