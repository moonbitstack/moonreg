/* Register bench: every value, permission outcome, trace entry, bit mask and
   PAC line comes from the MoonBit engine in docs/engine/moonreg.js. This file
   only lays out the returned snapshot and forwards user actions. */
(function () {
  "use strict";
  var banner = document.getElementById("engine-banner");
  var lamp = document.getElementById("engine-lamp");

  function $(id) { return document.getElementById(id); }

  var engine = null;
  var describe = null;
  var snapshot = null;
  var currentName = "CTRL";

  var regList = $("reg-list");
  var regTitle = $("reg-title");
  var regAddr = $("reg-addr");
  var regSem = $("reg-sem");
  var regWidth = $("reg-width");
  var wordBanks = $("word-banks");
  var bitLegend = $("bit-legend");
  var fieldEditor = $("field-editor");
  var readoutValue = $("readout-value");
  var writeInput = $("write-input");
  var btnWrite = $("btn-write");
  var btnRead = $("btn-read");
  var btnReset = $("btn-reset");
  var msgBar = $("msg-bar");
  var traceList = $("trace-list");
  var traceCount = $("trace-count");
  var probeOffset = $("probe-offset");
  var probeValue = $("probe-value");
  var bfA = $("bf-a");
  var bfB = $("bf-b");
  var bfRows = $("bf-rows");
  var bfResults = $("bf-results");
  var bfError = $("bf-error");
  var svdMeta = $("svd-meta");
  var svdBody = $("svd-table-body");
  var pacCode = $("pac-code");

  function metaOf(name) {
    if (!describe || !describe.peripheral) return null;
    var regs = describe.peripheral.registers;
    for (var i = 0; i < regs.length; i++) if (regs[i].name === name) return regs[i];
    return null;
  }

  function stateOf(name) {
    if (!snapshot) return null;
    for (var i = 0; i < snapshot.registers.length; i++) {
      if (snapshot.registers[i].name === name) return snapshot.registers[i];
    }
    return null;
  }

  function semLabel(sem) {
    if (sem === "ro") return "RO";
    if (sem === "wo") return "WO";
    if (sem === "w1c") return "W1C";
    return "RW";
  }

  function fieldClass(index) {
    return "f-" + (index % 5);
  }

  /* ---- register selector ---- */

  function renderRegList() {
    regList.innerHTML = "";
    var regs = describe.peripheral.registers;
    for (var i = 0; i < regs.length; i++) {
      var reg = regs[i];
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "reg-tab";
      btn.setAttribute("role", "tab");
      btn.setAttribute("aria-selected", reg.name === currentName ? "true" : "false");
      btn.setAttribute("data-reg", reg.name);
      var via = document.createElement("span");
      via.className = "via";
      var label = document.createElement("span");
      label.className = "rname";
      label.textContent = reg.name;
      var right = document.createElement("span");
      right.className = "roff";
      right.textContent = reg.offset + " · ";
      var badge = document.createElement("span");
      badge.className = "acc-badge acc-" + reg.semantics;
      badge.textContent = semLabel(reg.semantics);
      right.appendChild(badge);
      btn.appendChild(via);
      btn.appendChild(label);
      btn.appendChild(right);
      regList.appendChild(btn);
    }
  }

  /* ---- bit matrix and field editor ---- */

  function renderWorkbench() {
    var reg = metaOf(currentName);
    var state = stateOf(currentName);
    if (!reg || !state) return;
    regTitle.textContent = "UART0_" + reg.name;
    regAddr.textContent = reg.address + " · offset " + reg.offset;
    regSem.className = "acc-badge acc-" + reg.semantics;
    regSem.textContent = semLabel(reg.semantics);
    regWidth.textContent = reg.width + "-bit";
    readoutValue.textContent = state.value === null ? "write-only (no typed read)" : state.value;
    if (state.value !== null) writeInput.value = state.value;

    var width = reg.width;
    var banks = width === 64 ? 2 : 1;
    var bits = state.bits === null ? null : state.bits;
    wordBanks.innerHTML = "";
    for (var bank = 0; bank < banks; bank++) {
      var block = document.createElement("div");
      block.className = "word-block";
      var label = document.createElement("div");
      label.className = "word-label";
      var high = bank === 0 ? Math.min(31, width - 1) : 63;
      var low = bank === 0 ? 0 : 32;
      var nameEl = document.createElement("span");
      nameEl.textContent = width === 64 ? (bank === 0 ? "LOW WORD · bits 31..0" : "HIGH WORD · bits 63..32") : "BITS 31..0";
      var hint = document.createElement("span");
      hint.textContent = state.readable ? "click a bit to toggle via engine" : "write-only bank";
      label.appendChild(nameEl);
      label.appendChild(hint);
      var grid = document.createElement("div");
      grid.className = "bit-grid";
      for (var b = high; b >= low; b--) {
        var cell = document.createElement("button");
        cell.type = "button";
        cell.className = "bit-cell";
        cell.setAttribute("data-bit", String(b));
        var fieldIdx = -1;
        for (var f = 0; f < reg.fields.length; f++) {
          var fld = reg.fields[f];
          if (b >= fld.offset && b < fld.offset + fld.width) { fieldIdx = f; break; }
        }
        if (fieldIdx >= 0) cell.classList.add(fieldClass(fieldIdx));
        if (bits && bits[b]) cell.classList.add("on");
        var num = document.createElement("span");
        num.className = "bnum";
        num.textContent = String(b);
        var val = document.createElement("span");
        val.className = "bval";
        val.textContent = bits ? (bits[b] ? "1" : "0") : "?";
        cell.appendChild(num);
        cell.appendChild(val);
        grid.appendChild(cell);
      }
      block.appendChild(label);
      block.appendChild(grid);
      wordBanks.appendChild(block);
    }

    bitLegend.innerHTML = "";
    var hasFields = false;
    for (var i = 0; i < reg.fields.length; i++) {
      hasFields = true;
      var item = document.createElement("span");
      var sw = document.createElement("i");
      sw.className = "legend-" + (i % 5);
      var tx = document.createElement("span");
      tx.textContent = reg.fields[i].name + " [" + (reg.fields[i].offset + reg.fields[i].width - 1) + ":" + reg.fields[i].offset + "]";
      item.appendChild(sw);
      item.appendChild(tx);
      bitLegend.appendChild(item);
    }
    if (!hasFields) {
      var none = document.createElement("span");
      none.textContent = "no named fields in this register";
      bitLegend.appendChild(none);
    }

    fieldEditor.innerHTML = "";
    for (var k = 0; k < reg.fields.length; k++) {
      var fd = reg.fields[k];
      var row = document.createElement("div");
      row.className = "field-row-edit";
      var meta = document.createElement("div");
      meta.className = "fmeta";
      var fname = document.createElement("b");
      fname.textContent = fd.name;
      var frange = document.createElement("span");
      frange.textContent = "bits " + (fd.offset + fd.width - 1) + ":" + fd.offset + " · " + fd.width + " bits · max " + fd.max;
      meta.appendChild(fname);
      meta.appendChild(frange);
      var input = document.createElement("input");
      input.type = "number";
      input.min = "0";
      input.max = String(fd.max_dec);
      input.value = "0";
      input.setAttribute("data-field-input", fd.name);
      input.setAttribute("aria-label", fd.name + " value");
      var btn = document.createElement("button");
      btn.type = "button";
      btn.className = "pad-btn slim";
      btn.setAttribute("data-field-apply", fd.name);
      var applyText = document.createElement("span");
      applyText.textContent = reg.semantics === "w1c" ? "clear" : "insert";
      btn.appendChild(applyText);
      row.appendChild(meta);
      row.appendChild(input);
      row.appendChild(btn);
      fieldEditor.appendChild(row);
    }

    msgBar.textContent = snapshot.message;
    msgBar.className = "msg-bar " + snapshot.status;
    renderTrace();
  }

  function renderTrace() {
    traceList.innerHTML = "";
    var trace = snapshot.trace || [];
    traceCount.textContent = snapshot.trace_count + " transfers";
    if (!trace.length) {
      var empty = document.createElement("li");
      empty.className = "trace-empty";
      empty.textContent = "no transfers recorded";
      traceList.appendChild(empty);
      return;
    }
    for (var i = 0; i < trace.length; i++) {
      var e = trace[i];
      var li = document.createElement("li");
      var op = document.createElement("span");
      op.className = "t-op " + (e.op === "read" ? "op-read" : "op-write");
      op.textContent = e.op === "read" ? "R" : "W";
      var body = document.createElement("span");
      body.className = "t-body";
      var addr = document.createElement("span");
      addr.className = "t-addr";
      addr.textContent = e.addr;
      var meta = document.createElement("span");
      meta.className = "t-meta";
      meta.textContent = e.width + " bytes · 0x" + e.value;
      body.appendChild(addr);
      body.appendChild(meta);
      li.appendChild(op);
      li.appendChild(body);
      traceList.appendChild(li);
    }
    traceList.scrollTop = traceList.scrollHeight;
  }

  function applySnapshot(next) {
    snapshot = next;
    renderRegList();
    renderWorkbench();
  }

  /* ---- SVD map and PAC ---- */

  function renderSvd() {
    svdMeta.textContent = describe.device + " · " + describe.peripheral.name + " @ " + describe.peripheral.base;
    svdBody.innerHTML = "";
    var regs = describe.peripheral.registers;
    for (var i = 0; i < regs.length; i++) {
      var reg = regs[i];
      var tr = document.createElement("tr");
      function td(text, cls) {
        var cell = document.createElement("td");
        if (cls) cell.className = cls;
        cell.textContent = text;
        return cell;
      }
      tr.appendChild(td(reg.name));
      tr.appendChild(td(reg.offset));
      var acc = document.createElement("td");
      var badge = document.createElement("span");
      badge.className = "acc-badge acc-" + reg.semantics;
      badge.textContent = semLabel(reg.semantics);
      acc.appendChild(badge);
      tr.appendChild(acc);
      tr.appendChild(td(reg.width + "-bit"));
      var fieldsText = reg.fields.map(function (f) {
        return f.name + "[" + (f.offset + f.width - 1) + ":" + f.offset + "]";
      }).join(", ");
      tr.appendChild(td(fieldsText));
      svdBody.appendChild(tr);
    }
    pacCode.textContent = engine.demo_pac();
  }

  /* ---- BitFlags workbench ---- */

  function renderBitflags() {
    if (!engine) return;
    var res = JSON.parse(engine.demo_bitflags(bfA.value, bfB.value));
    if (!res.ok) {
      bfError.textContent = res.error;
      bfError.hidden = false;
      bfResults.innerHTML = "";
      bfRows.innerHTML = "";
      return;
    }
    bfError.hidden = true;
    var names = [
      ["a_bits", "a", "A", res.a],
      ["b_bits", "b", "B", res.b],
      ["and_bits", "and", "A & B", res.and],
      ["or_bits", "or", "A | B", res.or],
      ["xor_bits", "xor", "A ^ B", res.xor]
    ];
    bfRows.innerHTML = "";
    for (var n = 0; n < names.length; n++) {
      var row = document.createElement("div");
      row.className = "bf-row r-" + names[n][1];
      var label = document.createElement("span");
      label.textContent = names[n][2];
      var bits = document.createElement("div");
      bits.className = "bf-bits";
      var arr = res[names[n][0]];
      for (var b = 31; b >= 0; b--) {
        var i = document.createElement("i");
        if (arr[b]) i.className = "on";
        bits.appendChild(i);
      }
      var hex = document.createElement("span");
      hex.textContent = names[n][3];
      row.appendChild(label);
      row.appendChild(bits);
      row.appendChild(hex);
      bfRows.appendChild(row);
    }
    var cards = [
      ["A & B", res.and],
      ["A | B", res.or],
      ["A ^ B", res.xor],
      ["A.has(B)", res.has ? "true" : "false"],
      ["A.with_set(B)", res.with_set],
      ["A.with_cleared(B)", res.with_cleared]
    ];
    bfResults.innerHTML = "";
    for (var c = 0; c < cards.length; c++) {
      var card = document.createElement("div");
      card.className = "bf-res";
      var k = document.createElement("b");
      k.textContent = cards[c][0];
      var v = document.createElement("span");
      v.textContent = cards[c][1];
      card.appendChild(k);
      card.appendChild(v);
      bfResults.appendChild(card);
    }
  }

  /* ---- event wiring ---- */

  function bind() {
    regList.addEventListener("click", function (event) {
      var tab = event.target.closest("[data-reg]");
      if (!tab) return;
      currentName = tab.getAttribute("data-reg");
      renderRegList();
      renderWorkbench();
    });

    wordBanks.addEventListener("click", function (event) {
      var cell = event.target.closest("[data-bit]");
      if (!cell) return;
      applySnapshot(JSON.parse(engine.demo_toggle(currentName, Number(cell.getAttribute("data-bit")))));
    });

    fieldEditor.addEventListener("click", function (event) {
      var btn = event.target.closest("[data-field-apply]");
      if (!btn) return;
      var name = btn.getAttribute("data-field-apply");
      var input = fieldEditor.querySelector('[data-field-input="' + name + '"]');
      var val = input ? parseInt(input.value, 10) : 0;
      if (isNaN(val)) val = 0;
      applySnapshot(JSON.parse(engine.demo_field(currentName, name, val)));
    });

    btnWrite.addEventListener("click", function () {
      applySnapshot(JSON.parse(engine.demo_write(currentName, writeInput.value)));
    });
    btnRead.addEventListener("click", function () {
      applySnapshot(JSON.parse(engine.demo_read(currentName)));
    });
    btnReset.addEventListener("click", function () {
      applySnapshot(JSON.parse(engine.demo_reset()));
      renderBitflags();
    });

    document.addEventListener("click", function (event) {
      var preset = event.target.closest ? event.target.closest("[data-probe-offset]") : null;
      if (!preset) return;
      probeOffset.value = preset.getAttribute("data-probe-offset");
      if (preset.hasAttribute("data-probe-value")) probeValue.value = preset.getAttribute("data-probe-value");
    });

    $("probe-read").addEventListener("click", function () {
      applySnapshot(JSON.parse(engine.demo_probe_read(probeOffset.value)));
    });
    $("probe-write").addEventListener("click", function () {
      applySnapshot(JSON.parse(engine.demo_probe_write(probeOffset.value, probeValue.value)));
    });
    $("raw-read").addEventListener("click", function () {
      applySnapshot(JSON.parse(engine.demo_raw("read", probeOffset.value, probeValue.value)));
    });
    $("raw-write").addEventListener("click", function () {
      applySnapshot(JSON.parse(engine.demo_raw("write", probeOffset.value, probeValue.value)));
    });

    bfA.addEventListener("input", renderBitflags);
    bfB.addEventListener("input", renderBitflags);
  }

  import(new URL("engine/moonreg.js", document.baseURI).href).then(function (mod) {
    engine = mod;
    describe = JSON.parse(engine.demo_describe());
    snapshot = JSON.parse(engine.demo_reset());
    currentName = describe.peripheral.registers[0].name;
    if (lamp) { lamp.textContent = "engine online"; lamp.classList.add("online"); }
    renderRegList();
    renderWorkbench();
    renderSvd();
    renderBitflags();
    bind();
  }).catch(function () {
    if (banner) banner.classList.add("show");
    if (lamp) { lamp.textContent = "engine offline"; lamp.classList.add("offline"); }
    var title = $("reg-title");
    if (title) title.textContent = "UART0_CTRL";
  });
})();
