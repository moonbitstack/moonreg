///|
test "differential parity vs python bitwise field and w1c reference" {
  let f = @moonreg.Field::new(4, 3)
  let raw : UInt32 = 0x12340000U
  let inserted = f.insert(raw, 5U)
  assert_eq(inserted, 305397840U)
  assert_eq(f.extract(inserted), 5U)
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x100UL)
  bus.mark_w1c(0x04UL)
  bus.seed_u32(0x04UL, 0x0FU)
  let sr : @moonreg.Reg[@moonreg.Write1ToClear, UInt32] = @moonreg.Reg::at(
    0x4000_0004UL,
  )
  sr.clear_bits(bus, 0x05U)
  assert_eq(sr.read(bus), 10U)
}

///|
test "bounded region guards, smt layout verification and cmsis-svd pac generation" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x10UL)
  let oob_reg : @moonreg.Reg[@moonreg.ReadWrite, UInt32] = @moonreg.Reg::at(
    0x4000_0010UL,
  )
  let oob_res : Result[UInt32, @moonreg.Refused] = Ok(oob_reg.read(bus)) catch {
    e => Err(e)
  }
  assert_true(oob_res is Err(OutOfBounds(..)))
  let sat = @moonreg.verify_layout_smt(
    [("CTRL", 0L, 4L), ("STAT", 4L, 4L), ("DATA", 8L, 4L)][:],
    16L,
  )
  assert_true(sat)
  let overlap = @moonreg.verify_layout_smt(
    [("A", 0L, 8L), ("B", 4L, 4L)][:],
    16L,
  )
  assert_true(!overlap)
  let svd_xml =
    #|<device>
    #|  <name>DemoMCU</name>
    #|  <peripherals>
    #|    <peripheral>
    #|      <name>UART0</name>
    #|      <baseAddress>0x40000000</baseAddress>
    #|      <interrupt><name>UART0</name><value>37</value></interrupt>
    #|      <registers>
    #|        <register>
    #|          <name>CTRL</name>
    #|          <addressOffset>0x0</addressOffset>
    #|          <resetValue>0x00000001</resetValue>
    #|          <access>read-write</access>
    #|          <fields>
    #|            <field>
    #|              <name>EN</name><bitOffset>0</bitOffset><bitWidth>1</bitWidth>
    #|              <enumeratedValues>
    #|                <enumeratedValue><name>ON</name><value>1</value></enumeratedValue>
    #|              </enumeratedValues>
    #|            </field>
    #|          </fields>
    #|        </register>
    #|      </registers>
    #|    </peripheral>
    #|  </peripherals>
    #|</device>
    #|
  let dev = @moonreg.parse_svd(svd_xml)
  assert_eq(dev.name, "DemoMCU")
  let pac = @moonreg.generate_pac(dev)
  assert_true(pac.contains("pub fn UART0_CTRL()"))
  assert_true(pac.contains("UART0_CTRL_EN"))
  assert_true(pac.contains("UART0_IRQ_UART0"))
  assert_true(pac.contains("UART0_CTRL_EN_ON"))
  assert_true(pac.contains("UART0_CTRL_RESET"))
  assert_true(pac.contains("/// |31..1 RSVD|0 EN|"))
}

///|
test "width-generic modify, w1s, rc, reg array, hooks, watchpoints, and faults" {
  let bus = @moonreg.SimBus::new(0x5000_0000UL, 0x100UL)
  let r8 : @moonreg.Reg[@moonreg.ReadWrite, Byte] = @moonreg.Reg::at(
    0x5000_0001UL,
  )
  r8.write(bus, b'\x5A')
  assert_eq(r8.read(bus), b'\x5A')
  let r16 : @moonreg.Reg[@moonreg.ReadWrite, UInt16] = @moonreg.Reg::at(
    0x5000_0002UL,
  )
  r16.write(bus, 0xBEEF)
  assert_eq(r16.read(bus), 0xBEEF)
  let ctrl : @moonreg.Reg[@moonreg.ReadWrite, UInt32] = @moonreg.Reg::at(
    0x5000_0010UL,
  )
  let f_en = @moonreg.Field::new(0, 1)
  let f_mode = @moonreg.Field::new(4, 3)
  let f_div = @moonreg.Field::new(8, 4)
  bus.seed_u32(0x10UL, 0x8000_0000U)
  let before = bus.trace.length()
  let next = ctrl.modify_fields(
    bus,
    f_en.val(1U) + f_mode.val(5U) + f_div.val(9U),
  )
  assert_eq(next, 0x8000_0951U)
  assert_eq(bus.trace.length() - before, 2)
  assert_eq(bus.trace[before].op, Read)
  assert_eq(bus.trace[before + 1].op, Write)
  assert_true(ctrl.is_set(bus, f_en))
  assert_true(ctrl.matches_all(bus, f_mode.val(5U) + f_div.val(9U)))
  assert_true(ctrl.matches_any(bus, f_en.val(1U)))
  // W1S and RC semantics
  bus.mark_w1s(0x20UL)
  bus.seed_u32(0x20UL, 0x01U)
  let w1s : @moonreg.Reg[@moonreg.Write1ToSet, UInt32] = @moonreg.Reg::at(
    0x5000_0020UL,
  )
  w1s.set_bits(bus, 0x04U)
  assert_eq(w1s.read(bus), 0x05U)
  bus.mark_rc(0x24UL)
  bus.seed_u32(0x24UL, 0x33U)
  let rc : @moonreg.Reg[@moonreg.ReadToClear, UInt32] = @moonreg.Reg::at(
    0x5000_0024UL,
  )
  assert_eq(rc.read(bus), 0x33U)
  assert_eq(rc.read(bus), 0U)
  // Strided RegArray + subregion
  let sub = bus.region.subregion(0x40UL, 0x20UL)
  let arr : @moonreg.RegArray[@moonreg.ReadWrite, UInt32] = @moonreg.RegArray::new(
    sub, 0UL, 4UL, 4,
  )
  arr[2].write(bus, 0xCAFE_BABEU)
  assert_eq(arr[2].read(bus), 0xCAFE_BABEU)
  let arr_oob : Result[
    @moonreg.Reg[@moonreg.ReadWrite, UInt32],
    @moonreg.Refused,
  ] = Ok(arr.get(4)) catch { e => Err(e) }
  assert_true(arr_oob is Err(OutOfBounds(..)))
  // Hooks, watchpoints, fault injection
  let mut watched = 0UL
  bus.watch(0x30UL, fn(e) { watched = e.value })
  bus.on_read(0x30UL, fn(v) { v | 0x80U })
  bus.seed_u32(0x30UL, 0x01U)
  let hooked : @moonreg.Reg[@moonreg.ReadOnly, UInt32] = @moonreg.Reg::at(
    0x5000_0030UL,
  )
  assert_eq(hooked.read(bus), 0x81U)
  assert_eq(watched, 0x81UL)
  assert_eq(bus.watchpoints_hit(), 1)
  bus.set_fault(@moonreg.FaultPolicy::FlipBit(addr=0x5000_0030UL, bit=0))
  assert_eq(hooked.read(bus), 0x80U)
  bus.set_fault(@moonreg.FaultPolicy::TimeoutAfter(0))
  let timed : Result[UInt32, @moonreg.Refused] = Ok(hooked.read(bus)) catch {
    e => Err(e)
  }
  assert_true(timed is Err(Timeout(..)))
  bus.clear_faults()
  // RO write_u8 still records trace
  bus.mark_ro(0x34UL)
  bus.seed_u32(0x34UL, 0x42U)
  let ro8 : @moonreg.Reg[@moonreg.WriteOnly, Byte] = @moonreg.Reg::at(
    0x5000_0034UL,
  )
  let t0 = bus.trace.length()
  ro8.write(bus, b'\xFF')
  assert_eq(bus.trace.length(), t0 + 1)
  assert_eq(bus.mem.get(0x5000_0034UL).unwrap_or(0U), 0x42U)
}

///|
test "csr bus, ip-xact, transforms, pac config merge, and sim_from_device" {
  let csr = @moonreg.SimCsrBus::new()
  let mstatus : @moonreg.CsrReg[@moonreg.ReadWrite, UInt64] = @moonreg.CsrReg::at(
    0x300U,
  )
  mstatus.write(csr, 0x08UL)
  assert_eq(mstatus.set_bits(csr, 0x80UL), 0x08UL)
  assert_eq(mstatus.read(csr), 0x88UL)
  assert_eq(mstatus.clear_bits(csr, 0x08UL), 0x88UL)
  assert_eq(mstatus.read(csr), 0x80UL)
  // IP-XACT parse
  let ipxact_xml =
    #|<ipxact:component>
    #|  <ipxact:name>SoC</ipxact:name>
    #|  <ipxact:memoryMaps>
    #|    <ipxact:memoryMap>
    #|      <ipxact:name>MM</ipxact:name>
    #|      <ipxact:addressBlock>
    #|        <ipxact:name>DMA</ipxact:name>
    #|        <ipxact:baseAddress>0x60000000</ipxact:baseAddress>
    #|        <ipxact:register>
    #|          <ipxact:name>CH0_CTRL</ipxact:name>
    #|          <ipxact:addressOffset>0x0</ipxact:addressOffset>
    #|          <ipxact:size>32</ipxact:size>
    #|          <ipxact:access>read-write</ipxact:access>
    #|          <ipxact:reset><ipxact:value>0x11</ipxact:value></ipxact:reset>
    #|        </ipxact:register>
    #|        <ipxact:register>
    #|          <ipxact:name>CH1_CTRL</ipxact:name>
    #|          <ipxact:addressOffset>0x4</ipxact:addressOffset>
    #|          <ipxact:size>32</ipxact:size>
    #|          <ipxact:access>read-write</ipxact:access>
    #|        </ipxact:register>
    #|      </ipxact:addressBlock>
    #|    </ipxact:memoryMap>
    #|  </ipxact:memoryMaps>
    #|</ipxact:component>
  let dev = @moonreg.parse_ipxact(ipxact_xml)
  let folded = @moonreg.apply_transforms(
    dev,
    [@moonreg.RegTransform::MergeArray(prefix="CH", suffix="_CTRL")][:],
  )
  assert_eq(folded.peripherals[0].registers.length(), 1)
  assert_eq(folded.peripherals[0].registers[0].dim, 2)
  let pac = @moonreg.generate_pac(folded)
  assert_true(pac.contains("RegArray"))
  // sim_from_device loads resetValue
  let sbus = @moonreg.sim_from_device(dev, "DMA")
  let ch0 : @moonreg.Reg[@moonreg.ReadWrite, UInt32] = @moonreg.Reg::at(
    0x6000_0000UL,
  )
  assert_eq(ch0.read(sbus), 0x11U)
  // PacConfig merge via moonknob
  let base_cfg = @moonreg.PacConfig::default()
  let override_cfg : @moonreg.PacConfig = { ..base_cfg, emit_bit_ruler: false, }
  let merged = @moonreg.PacConfig::merge(base_cfg, override_cfg)
  assert_true(!merged.emit_bit_ruler)
  assert_true(merged.emit_enums)
}
