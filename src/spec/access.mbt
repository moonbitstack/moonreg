///|
/// Phantom access marker for registers that can be read but not written, such as
/// a status register.
pub(all) enum ReadOnly {
  ReadOnly
}

///|
/// Phantom access marker for registers that accept writes but cannot be read
/// back, such as a transmit data register.
pub(all) enum WriteOnly {
  WriteOnly
}

///|
/// Phantom access marker for registers that can be both read and written, such
/// as a control or configuration register.
pub(all) enum ReadWrite {
  ReadWrite
}

///|
/// Phantom access marker for write-one-to-clear registers: writing a 1 clears
/// the matching bit, while writing a 0 leaves it unchanged.
pub(all) enum Write1ToClear {
  Write1ToClear
}

///|
/// Phantom access marker for write-one-to-set registers: writing a 1 sets the
/// matching bit, while writing a 0 leaves it unchanged.
pub(all) enum Write1ToSet {
  Write1ToSet
}

///|
/// Phantom access marker for read-to-clear registers: reading clears latched
/// status bits on the hardware side.
pub(all) enum ReadToClear {
  ReadToClear
}

///|
pub impl Default for ReadOnly with fn default() {
  ReadOnly
}

///|
pub impl Default for WriteOnly with fn default() {
  WriteOnly
}

///|
pub impl Default for ReadWrite with fn default() {
  ReadWrite
}

///|
pub impl Default for Write1ToClear with fn default() {
  Write1ToClear
}

///|
pub impl Default for Write1ToSet with fn default() {
  Write1ToSet
}

///|
pub impl Default for ReadToClear with fn default() {
  ReadToClear
}

///|
/// Capability implemented by access markers that allow reading a register.
pub(open) trait CanRead {
  fn allow_read(Self) -> Bool
}

///|
/// Capability implemented by access markers that allow writing a register.
pub(open) trait CanWrite {
  fn allow_write(Self) -> Bool
}

///|
/// Capability implemented by access markers that allow clearing bits with a
/// write-one-to-clear transfer.
pub(open) trait CanW1C {
  fn allow_w1c(Self) -> Bool
}

///|
/// Capability implemented by access markers that allow setting bits with a
/// write-one-to-set transfer.
pub(open) trait CanW1S {
  fn allow_w1s(Self) -> Bool
}

///|
pub impl CanRead for ReadOnly with fn allow_read(_self) {
  true
}

///|
pub impl CanRead for ReadWrite with fn allow_read(_self) {
  true
}

///|
pub impl CanRead for Write1ToClear with fn allow_read(_self) {
  true
}

///|
pub impl CanRead for Write1ToSet with fn allow_read(_self) {
  true
}

///|
pub impl CanRead for ReadToClear with fn allow_read(_self) {
  true
}

///|
pub impl CanWrite for WriteOnly with fn allow_write(_self) {
  true
}

///|
pub impl CanWrite for ReadWrite with fn allow_write(_self) {
  true
}

///|
pub impl CanW1C for Write1ToClear with fn allow_w1c(_self) {
  true
}

///|
pub impl CanW1S for Write1ToSet with fn allow_w1s(_self) {
  true
}

///|
/// Width-generic register word contract dispatching typed reads and writes over
/// any `MmioBus` (`Byte`, `UInt16`, `UInt32`, `UInt64`).
pub(open) trait RegWord {
  fn byte_width(Self) -> Int32
  fn read_bus(Self, &MmioBus, UInt64) -> Self raise Refused
  fn write_bus(Self, &MmioBus, UInt64, Self) -> Unit raise Refused
  fn to_u64(Self) -> UInt64
  fn from_u64(Self, UInt64) -> Self
}

///|
pub impl RegWord for Byte with fn byte_width(_self) {
  1
}

///|
pub impl RegWord for Byte with fn read_bus(_self, bus, addr) {
  bus.read_u8(addr)
}

///|
pub impl RegWord for Byte with fn write_bus(_self, bus, addr, val) {
  bus.write_u8(addr, val)
}

///|
pub impl RegWord for Byte with fn to_u64(self) {
  self.to_int().to_uint64()
}

///|
pub impl RegWord for Byte with fn from_u64(_self, bits) {
  (bits & 0xFFUL).to_byte()
}

///|
pub impl RegWord for UInt16 with fn byte_width(_self) {
  2
}

///|
pub impl RegWord for UInt16 with fn read_bus(_self, bus, addr) {
  bus.read_u16(addr)
}

///|
pub impl RegWord for UInt16 with fn write_bus(_self, bus, addr, val) {
  bus.write_u16(addr, val)
}

///|
pub impl RegWord for UInt16 with fn to_u64(self) {
  self.to_uint64()
}

///|
pub impl RegWord for UInt16 with fn from_u64(_self, bits) {
  (bits & 0xFFFFUL).to_uint16()
}

///|
pub impl RegWord for UInt32 with fn byte_width(_self) {
  4
}

///|
pub impl RegWord for UInt32 with fn read_bus(_self, bus, addr) {
  bus.read_u32(addr)
}

///|
pub impl RegWord for UInt32 with fn write_bus(_self, bus, addr, val) {
  bus.write_u32(addr, val)
}

///|
pub impl RegWord for UInt32 with fn to_u64(self) {
  self.to_uint64()
}

///|
pub impl RegWord for UInt32 with fn from_u64(_self, bits) {
  (bits & 0xFFFF_FFFFUL).to_uint()
}

///|
pub impl RegWord for UInt64 with fn byte_width(_self) {
  8
}

///|
pub impl RegWord for UInt64 with fn read_bus(_self, bus, addr) {
  bus.read_u64(addr)
}

///|
pub impl RegWord for UInt64 with fn write_bus(_self, bus, addr, val) {
  bus.write_u64(addr, val)
}

///|
pub impl RegWord for UInt64 with fn to_u64(self) {
  self
}

///|
pub impl RegWord for UInt64 with fn from_u64(_self, bits) {
  bits
}
