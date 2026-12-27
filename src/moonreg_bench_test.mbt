///|
fn raw_write_u32(
  bus : @moonreg.SimBus,
  addr : UInt64,
  value : UInt32,
) -> Unit raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.write_u32(addr, value)
}

///|
fn raw_read_u32(
  bus : @moonreg.SimBus,
  addr : UInt64,
) -> UInt32 raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.read_u32(addr)
}

///|
fn raw_write_u64(
  bus : @moonreg.SimBus,
  addr : UInt64,
  value : UInt64,
) -> Unit raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.write_u64(addr, value)
}

///|
fn raw_read_u64(
  bus : @moonreg.SimBus,
  addr : UInt64,
) -> UInt64 raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.read_u64(addr)
}

///|
test "bitflags field and bounded region edge cases" {
  let flags = @moonreg.BitFlags::of(0x8000_0001U)
  assert_true(flags[0])
  assert_true(flags[31])
  assert_true(!flags[30])
  assert_true(!flags[-1])
  assert_true(!flags[32])
  assert_true(flags.has(0x8000_0001U))
  assert_true(!flags.has(0x3U))
  assert_eq(flags.with_set(0x2U).bits, 0x8000_0003U)
  assert_eq(flags.with_cleared(0x1U).bits, 0x8000_0000U)
  let full = @moonreg.Field::new(0, 32)
  assert_eq(full.mask(), 0xFFFF_FFFFU)
  assert_eq(full.extract(0xDEAD_BEEFU), 0xDEAD_BEEFU)
  assert_eq(full.insert(0U, 0x1234_5678U), 0x1234_5678U)
  let top = @moonreg.Field::new(24, 8)
  assert_eq(top.mask(), 0xFF00_0000U)
  assert_eq(top.insert(0x0055_0000U, 0xABU), 0xAB55_0000U)
  assert_eq(top.extract(0xAB55_0000U), 0xABU)
  let empty = @moonreg.Field::new(3, 0)
  assert_eq(empty.mask(), 0U)
  assert_eq(empty.insert(0xFFFF_FFFFU, 0x7U), 0xFFFF_FFFFU)
  let region = @moonreg.BoundedRegion::new(0x4000_0000UL, 0x20UL)
  assert_eq(region.check_offset(0x1CUL, 4), 0x4000_001CUL)
  let tail : Result[UInt64, @moonreg.Refused] = Ok(
    region.check_offset(0x1DUL, 4),
  ) catch {
    e => Err(e)
  }
  assert_true(tail is Err(OutOfBounds(..)))
  let misaligned : Result[UInt64, @moonreg.Refused] = Ok(
    region.check_offset(0x2UL, 4),
  ) catch {
    e => Err(e)
  }
  assert_true(misaligned is Err(Unaligned(..)))
  assert_eq(region.require_offset(0x8UL, 8), 0x4000_0008UL)
}

///|
test "simbus partial widths, 64-bit words, and trace recording" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x40UL)
  let iface : &@moonreg.MmioBus = bus
  iface.write_u8(0x4000_0001UL, b'\xAB')
  iface.write_u16(0x4000_0002UL, 0xCDEF)
  assert_eq(iface.read_u32(0x4000_0000UL), 0xCDEF_AB00U)
  assert_eq(iface.read_u8(0x4000_0001UL), b'\xAB')
  iface.write_u64(0x4000_0010UL, 0x0102_0304_0506_0708UL)
  assert_eq(iface.read_u64(0x4000_0010UL), 0x0102_0304_0506_0708UL)
  assert_eq(iface.read_u32(0x4000_0010UL), 0x0506_0708U)
  assert_eq(iface.read_u32(0x4000_0014UL), 0x0102_0304U)
  assert_eq(bus.trace.length(), 8)
  assert_eq(bus.trace[4].width, 8)
  assert_eq(bus.trace[4].value, 0x0102_0304_0506_0708UL)
}

///|
test "simbus read-only guard and w1c clear semantics" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x40UL)
  bus.seed_u32(0x4UL, 0x0000_0080U)
  bus.mark_ro(0x4UL)
  raw_write_u32(bus, 0x4000_0004UL, 0U)
  assert_eq(raw_read_u32(bus, 0x4000_0004UL), 0x0000_0080U)
  assert_eq(bus.trace.length(), 2)
  assert_eq(bus.trace[0].op, Write)
  assert_eq(bus.trace[0].value, 0UL)
  bus.seed_u32(0xCUL, 0x0000_000FU)
  bus.mark_w1c(0xCUL)
  let irq : @moonreg.Reg[@moonreg.Write1ToClear, UInt32] = @moonreg.Reg::at(
    0x4000_000CUL,
  )
  irq.clear_bits(bus, 0x5U)
  assert_eq(irq.read(bus), 0xAU)
  irq.clear_bits(bus, 0x2U)
  assert_eq(irq.read(bus), 0x8U)
}

///|
test "simbus refuses out-of-bounds and unaligned accesses" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x10UL)
  let oob : Result[UInt32, @moonreg.Refused] = Ok(
    raw_read_u32(bus, 0x4000_0010UL),
  ) catch {
    e => Err(e)
  }
  assert_true(oob is Err(OutOfBounds(..)))
  let write_oob : Result[Unit, @moonreg.Refused] = Ok(
    raw_write_u32(bus, 0x4000_0010UL, 1U),
  ) catch {
    e => Err(e)
  }
  assert_true(write_oob is Err(OutOfBounds(..)))
  let unaligned : Result[UInt64, @moonreg.Refused] = Ok(
    raw_read_u64(bus, 0x4000_0004UL),
  ) catch {
    e => Err(e)
  }
  assert_true(unaligned is Err(Unaligned(..)))
  let ok64 : Result[Unit, @moonreg.Refused] = Ok(
    raw_write_u64(bus, 0x4000_0008UL, 0x1122_3344_5566_7788UL),
  ) catch {
    e => Err(e)
  }
  assert_true(ok64 is Ok(_))
  assert_eq(raw_read_u64(bus, 0x4000_0008UL), 0x1122_3344_5566_7788UL)
}

///|
test "svd parser and pac generation for multiple peripherals and fields" {
  let xml =
    #|<device>
    #|<name>BenchMCU</name>
    #|<peripherals>
    #|<peripheral>
    #|<name>UART0</name>
    #|<baseAddress>0x40000000</baseAddress>
    #|<registers>
    #|<register>
    #|<name>CTRL</name>
    #|<addressOffset>0x00</addressOffset>
    #|<access>read-write</access>
    #|<fields>
    #|<field><name>EN</name><bitOffset>0</bitOffset><bitWidth>1</bitWidth></field>
    #|<field><name>MODE</name><bitOffset>4</bitOffset><bitWidth>3</bitWidth></field>
    #|</fields>
    #|</register>
    #|<register>
    #|<name>STATUS</name>
    #|<addressOffset>0x04</addressOffset>
    #|<access>read-only</access>
    #|<fields>
    #|<field><name>READY</name><bitOffset>7</bitOffset><bitWidth>1</bitWidth></field>
    #|</fields>
    #|</register>
    #|<register>
    #|<name>DATA</name>
    #|<addressOffset>0x08</addressOffset>
    #|<access>write-only</access>
    #|<fields>
    #|<field><name>TX</name><bitOffset>0</bitOffset><bitWidth>8</bitWidth></field>
    #|</fields>
    #|</register>
    #|</registers>
    #|</peripheral>
    #|<peripheral>
    #|<name>TIMER0</name>
    #|<baseAddress>0x40001000</baseAddress>
    #|<registers>
    #|<register>
    #|<name>LOAD</name>
    #|<addressOffset>0x10</addressOffset>
    #|<access>read-write</access>
    #|<fields>
    #|<field><name>COUNT</name><bitOffset>0</bitOffset><bitWidth>16</bitWidth></field>
    #|</fields>
    #|</register>
    #|</registers>
    #|</peripheral>
    #|</peripherals>
    #|</device>
  let dev = @moonreg.parse_svd(xml)
  assert_eq(dev.name, "BenchMCU")
  assert_eq(dev.peripherals.length(), 2)
  assert_eq(dev.peripherals[0].name, "UART0")
  assert_eq(dev.peripherals[0].registers.length(), 3)
  assert_eq(dev.peripherals[0].registers[0].fields[1].name, "MODE")
  assert_eq(dev.peripherals[0].registers[0].fields[1].bit_offset, 4)
  assert_eq(dev.peripherals[0].registers[0].fields[1].bit_width, 3)
  assert_eq(dev.peripherals[0].registers[1].access, "read-only")
  assert_eq(dev.peripherals[1].base_address, 0x4000_1000UL)
  let pac = @moonreg.generate_pac(dev)
  assert_true(
    pac.contains("pub fn UART0_CTRL() -> @spec.Reg[@spec.ReadWrite, UInt32]"),
  )
  assert_true(
    pac.contains("pub fn UART0_STATUS() -> @spec.Reg[@spec.ReadOnly, UInt32]"),
  )
  assert_true(
    pac.contains("pub fn UART0_DATA() -> @spec.Reg[@spec.WriteOnly, UInt32]"),
  )
  assert_true(pac.contains("pub let UART0_BASE"))
  assert_true(
    pac.contains("UART0_CTRL_MODE : @spec.Field = @spec.Field::new(4, 3)"),
  )
  assert_true(pac.contains("pub fn TIMER0_LOAD()"))
  assert_true(pac.contains("TIMER0_LOAD_COUNT"))
  let bad : Result[@moonreg.SvdDevice, @moonreg.Refused] = Ok(
    @moonreg.parse_svd("<device><name>x</dev"),
  ) catch {
    e => Err(e)
  }
  assert_true(bad is Err(SvdParse(_)))
}
