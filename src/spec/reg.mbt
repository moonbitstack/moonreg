///|
/// Phantom-typed, width-generic MMIO register handle.
pub struct Reg[Access, T] {
  addr : UInt64
  access : Access
  witness : T
}

///|
/// Construct a phantom-typed handle to the register at `addr`. Both the access
/// marker and word width are chosen by the type annotation.
pub fn[Access : Default, T : Default] Reg::at(addr : UInt64) -> Reg[Access, T] {
  { addr, access: Default::default(), witness: Default::default(), }
}

///|
/// Construct a register handle inside `region` at `offset`, checking bounds and
/// natural alignment for `T` up front.
pub fn[Access : Default, T : Default + RegWord] Reg::in_region(
  region : BoundedRegion,
  offset : UInt64,
) -> Reg[Access, T] raise Refused {
  let w : T = Default::default()
  let addr = region.check_offset(offset, RegWord::byte_width(w))
  { addr, access: Default::default(), witness: w, }
}

///|
/// Return the absolute bus address of this register handle.
pub fn[Access, T] Reg::addr(self : Reg[Access, T]) -> UInt64 {
  self.addr
}

///|
/// Read the register through `bus`; available only when the access marker
/// implements `CanRead`.
pub fn[Access : CanRead, T : RegWord] Reg::read(
  self : Reg[Access, T],
  bus : &MmioBus,
) -> T raise Refused {
  let _ = self.access.allow_read()
  self.witness.read_bus(bus, self.addr)
}

///|
/// Write `val` to the register through `bus`; available only when the access
/// marker implements `CanWrite`.
pub fn[Access : CanWrite, T : RegWord] Reg::write(
  self : Reg[Access, T],
  bus : &MmioBus,
  val : T,
) -> Unit raise Refused {
  let _ = self.access.allow_write()
  self.witness.write_bus(bus, self.addr, val)
}

///|
/// Clear the bits set in `mask` through `bus`; available only when the access
/// marker implements `CanW1C`.
pub fn[Access : CanW1C, T : RegWord] Reg::clear_bits(
  self : Reg[Access, T],
  bus : &MmioBus,
  mask : T,
) -> Unit raise Refused {
  let _ = self.access.allow_w1c()
  self.witness.write_bus(bus, self.addr, mask)
}

///|
/// Set the bits set in `mask` through `bus`; available only when the access
/// marker implements `CanW1S`.
pub fn[Access : CanW1S, T : RegWord] Reg::set_bits(
  self : Reg[Access, T],
  bus : &MmioBus,
  mask : T,
) -> Unit raise Refused {
  let _ = self.access.allow_w1s()
  self.witness.write_bus(bus, self.addr, mask)
}

///|
/// Perform a single-read, single-write read-modify-write update using closure
/// `f`, returning the written value.
pub fn[Access : CanRead + CanWrite, T : RegWord] Reg::modify(
  self : Reg[Access, T],
  bus : &MmioBus,
  f : (T) -> T,
) -> T raise Refused {
  let _ = CanRead::allow_read(self.access)
  let _ = CanWrite::allow_write(self.access)
  let cur = self.witness.read_bus(bus, self.addr)
  let next = f(cur)
  self.witness.write_bus(bus, self.addr, next)
  next
}

///|
/// Atomically update one or more combined `FieldValue` entries with a single
/// bus read followed by a single bus write.
pub fn[Access : CanRead + CanWrite] Reg::modify_fields(
  self : Reg[Access, UInt32],
  bus : &MmioBus,
  vals : FieldValue,
) -> UInt32 raise Refused {
  self.modify(bus, fn(cur) { vals.apply(cur) })
}

///|
/// Read a single multi-bit field from a 32-bit register.
pub fn[Access : CanRead] Reg::read_field(
  self : Reg[Access, UInt32],
  bus : &MmioBus,
  field : Field,
) -> UInt32 raise Refused {
  field.extract(self.read(bus))
}

///|
/// Test whether any bit of `field` is non-zero in the current register value.
pub fn[Access : CanRead] Reg::is_set(
  self : Reg[Access, UInt32],
  bus : &MmioBus,
  field : Field,
) -> Bool raise Refused {
  field.is_set(self.read(bus))
}

///|
/// Test whether all fields in `vals` match the current register value.
pub fn[Access : CanRead] Reg::matches_all(
  self : Reg[Access, UInt32],
  bus : &MmioBus,
  vals : FieldValue,
) -> Bool raise Refused {
  vals.matches_all(self.read(bus))
}

///|
/// Test whether any field mask bit in `vals` matches the current register value.
pub fn[Access : CanRead] Reg::matches_any(
  self : Reg[Access, UInt32],
  bus : &MmioBus,
  vals : FieldValue,
) -> Bool raise Refused {
  vals.matches_any(self.read(bus))
}
