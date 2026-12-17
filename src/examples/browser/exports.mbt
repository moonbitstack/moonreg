///|
/// Static description of the demo device derived from the parsed SVD, plus its PAC.
#export_name("demo_describe")
pub fn demo_describe() -> String {
  describe_json()
}

///|
/// Reset the simulated register window to power-on values and return the full state.
#export_name("demo_reset")
pub fn demo_reset() -> String {
  reset_state()
}

///|
/// Read one register through its phantom-typed handle and return the new snapshot.
#export_name("demo_read")
pub fn demo_read(name : String) -> String {
  op_read(name)
}

///|
/// Write one register (or a W1C clear mask) and return the new snapshot.
#export_name("demo_write")
pub fn demo_write(name : String, value : String) -> String {
  op_write(name, value)
}

///|
/// Toggle a single bit using BitFlags / W1C rules and return the new snapshot.
#export_name("demo_toggle")
pub fn demo_toggle(name : String, bit : Int32) -> String {
  op_toggle(name, bit)
}

///|
/// Insert a named field value with Field::insert and return the new snapshot.
#export_name("demo_field")
pub fn demo_field(name : String, field : String, value : Int32) -> String {
  op_field(name, field, value)
}

///|
/// Typed read at an arbitrary window offset: shows bounds and alignment refusals.
#export_name("demo_probe_read")
pub fn demo_probe_read(offset : String) -> String {
  op_probe_read(offset)
}

///|
/// Typed write at an arbitrary window offset: shows bounds and alignment refusals.
#export_name("demo_probe_write")
pub fn demo_probe_write(offset : String, value : String) -> String {
  op_probe_write(offset, value)
}

///|
/// Raw MmioBus probe that bypasses Reg, for observing SimBus RO/W1C hardware guards.
#export_name("demo_raw")
pub fn demo_raw(op : String, offset : String, value : String) -> String {
  op_raw(op, offset, value)
}

///|
/// Evaluate BitFlags operations on two 32-bit operands.
#export_name("demo_bitflags")
pub fn demo_bitflags(a : String, b : String) -> String {
  bitflags_json(a, b)
}

///|
/// The PAC source generated for the demo SVD by generate_pac.
#export_name("demo_pac")
pub fn demo_pac() -> String {
  @moonreg.generate_pac(bench.val.device)
}
