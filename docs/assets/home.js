/* Home page live readout: runs the compiled MoonBit engine in the tab. */
(function () {
  "use strict";
  var list = document.getElementById("live-steps");
  if (!list) return;
  var regs = document.getElementById("live-regs");

  function addRow(label, text, status) {
    var li = document.createElement("li");
    if (status === "refused") li.className = "is-refused";
    else if (status === "ok") li.className = "is-ok";
    var b = document.createElement("b");
    b.textContent = label;
    var span = document.createElement("span");
    span.textContent = text;
    li.appendChild(b);
    li.appendChild(span);
    list.appendChild(li);
  }

  function missing() {
    addRow("engine", "docs/engine/moonreg.js is not built in this checkout. Build src/examples/browser and copy browser.js to docs/engine/moonreg.js.", "refused");
  }

  import(new URL("engine/moonreg.js", document.baseURI).href).then(function (engine) {
    var describe = JSON.parse(engine.demo_describe());
    var state = JSON.parse(engine.demo_reset());
    var s1 = JSON.parse(engine.demo_write("CTRL", "0x00000151"));
    var s2 = JSON.parse(engine.demo_raw("write", "0x04", "0x00000000"));
    var s3 = JSON.parse(engine.demo_probe_read("0x40"));
    list.innerHTML = "";
    addRow("power-on", "SVD " + describe.device + " / " + describe.peripheral.name + " parsed at " + describe.base, "ok");
    addRow(describe.peripheral.registers[0].name + " write", s1.message, s1.status);
    addRow("STATUS raw write", s2.message, s2.status);
    addRow("offset 0x40", s3.message, s3.status);
    if (regs) {
      var byName = {};
      for (var i = 0; i < s3.registers.length; i++) byName[s3.registers[i].name] = s3.registers[i];
      regs.innerHTML = "";
      ["CTRL", "STATUS", "IRQ"].forEach(function (name) {
        if (!byName[name]) return;
        var item = document.createElement("span");
        var k = document.createElement("b");
        k.textContent = name;
        var v = document.createElement("code");
        v.textContent = byName[name].value || "write-only";
        item.appendChild(k);
        item.appendChild(v);
        regs.appendChild(item);
      });
    }
  }).catch(missing);
})();
