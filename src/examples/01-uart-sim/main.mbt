///|
fn main {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x20UL)
  let ctrl : @moonreg.Reg[@moonreg.ReadWrite, UInt32] = @moonreg.Reg::at(
    0x4000_0000UL,
  )
  let mode = @moonreg.Field::new(4, 3)
  try! ctrl.write(bus, mode.insert(0U, 5U))
  let v = try! ctrl.read(bus)
  println(
    "01-uart-sim OK: ctrl=\{v}, mode=\{mode.extract(v)}, trace=\{bus.trace.length()}",
  )
}
