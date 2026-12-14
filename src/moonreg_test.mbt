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
  let sr : @moonreg.Reg[@moonreg.Write1ToClear] = @moonreg.Reg::at(
    0x4000_0004UL,
  )
  sr.clear_bits(bus, 0x05U)
  assert_eq(sr.read(bus), 10U)
}

///|
test "bounded region guards, smt layout verification and cmsis-svd pac generation" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x10UL)
  let oob_reg : @moonreg.Reg[@moonreg.ReadWrite] = @moonreg.Reg::at(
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
    #|      <registers>
    #|        <register>
    #|          <name>CTRL</name>
    #|          <addressOffset>0x0</addressOffset>
    #|          <access>read-write</access>
    #|          <fields>
    #|            <field><name>EN</name><bitOffset>0</bitOffset><bitWidth>1</bitWidth></field>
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
}
