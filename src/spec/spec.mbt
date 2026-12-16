///|
#derive(Eq, @debug.Debug)
pub(all) suberror Refused {
  OutOfBounds(offset~ : UInt64, width~ : Int32, size~ : UInt64)
  Unaligned(offset~ : UInt64, align~ : Int32)
  Overlap(String)
  SmtRejected(String)
  SvdParse(String)
}

///|
pub impl Show for Refused with fn output(self, logger) {
  match self {
    OutOfBounds(offset~, width~, size~) =>
      logger.write_string(
        "Refused::OutOfBounds(offset=\{offset}, width=\{width}, size=\{size})",
      )
    Unaligned(offset~, align~) =>
      logger.write_string(
        "Refused::Unaligned(offset=\{offset}, align=\{align})",
      )
    Overlap(m) => logger.write_string("Refused::Overlap(\{m})")
    SmtRejected(m) => logger.write_string("Refused::SmtRejected(\{m})")
    SvdParse(m) => logger.write_string("Refused::SvdParse(\{m})")
  }
}

///|
/// Open MMIO bus contract (physical volatile native or deterministic SimBus).
pub(open) trait MmioBus {
  fn read_u8(Self, UInt64) -> Byte raise Refused
  fn read_u16(Self, UInt64) -> UInt16 raise Refused
  fn read_u32(Self, UInt64) -> UInt32 raise Refused
  fn read_u64(Self, UInt64) -> UInt64 raise Refused
  fn write_u8(Self, UInt64, Byte) -> Unit raise Refused
  fn write_u16(Self, UInt64, UInt16) -> Unit raise Refused
  fn write_u32(Self, UInt64, UInt32) -> Unit raise Refused
  fn write_u64(Self, UInt64, UInt64) -> Unit raise Refused
}

///|
/// Phantom access markers for compile-time register safety.
pub(all) enum ReadOnly {
  ReadOnly
}

///|
pub(all) enum WriteOnly {
  WriteOnly
}

///|
pub(all) enum ReadWrite {
  ReadWrite
}

///|
pub(all) enum Write1ToClear {
  Write1ToClear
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
pub(open) trait CanRead {
  fn allow_read(Self) -> Bool
}

///|
pub(open) trait CanWrite {
  fn allow_write(Self) -> Bool
}

///|
pub(open) trait CanW1C {
  fn allow_w1c(Self) -> Bool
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
/// Phantom-typed 32-bit MMIO register handle.
pub struct Reg[Access] {
  addr : UInt64
  access : Access
}

///|
pub fn[Access : Default] Reg::at(addr : UInt64) -> Reg[Access] {
  { addr, access: Access::default(), }
}

///|
pub fn[Access : CanRead] Reg::read(
  self : Reg[Access],
  bus : &MmioBus,
) -> UInt32 raise Refused {
  let _ = self.access.allow_read()
  bus.read_u32(self.addr)
}

///|
pub fn[Access : CanWrite] Reg::write(
  self : Reg[Access],
  bus : &MmioBus,
  val : UInt32,
) -> Unit raise Refused {
  let _ = self.access.allow_write()
  bus.write_u32(self.addr, val)
}

///|
pub fn[Access : CanW1C] Reg::clear_bits(
  self : Reg[Access],
  bus : &MmioBus,
  mask : UInt32,
) -> Unit raise Refused {
  let _ = self.access.allow_w1c()
  bus.write_u32(self.addr, mask)
}

///|
#derive(Eq, @debug.Debug)
pub(all) struct BitFlags {
  bits : UInt32
}

///|
pub fn BitFlags::of(bits : UInt32) -> BitFlags {
  { bits, }
}

///|
pub fn BitFlags::has(self : BitFlags, mask : UInt32) -> Bool {
  (self.bits & mask) == mask
}

///|
pub fn BitFlags::with_set(self : BitFlags, mask : UInt32) -> BitFlags {
  { bits: self.bits | mask, }
}

///|
pub fn BitFlags::with_cleared(self : BitFlags, mask : UInt32) -> BitFlags {
  { bits: self.bits & mask.lnot(), }
}

///|
/// Test whether bit `index` (`0..31`) is set (`flags[bit]`).
#alias("_[_]")
pub fn BitFlags::bit(self : BitFlags, index : Int32) -> Bool {
  index >= 0 && index < 32 && (self.bits & (1U << index)) != 0U
}

///|
pub impl BitAnd for BitFlags with fn land(self, other) {
  { bits: self.bits & other.bits, }
}

///|
pub impl BitOr for BitFlags with fn lor(self, other) {
  { bits: self.bits | other.bits, }
}

///|
pub impl BitXOr for BitFlags with fn lxor(self, other) {
  { bits: self.bits ^ other.bits, }
}

///|
/// Multi-bit field inside a 32-bit register.
#derive(Eq, @debug.Debug)
pub(all) struct Field {
  offset : Int32
  width : Int32
}

///|
pub fn Field::new(offset : Int32, width : Int32) -> Field {
  { offset, width, }
}

///|
pub fn Field::mask(self : Field) -> UInt32 {
  if self.width >= 32 {
    0xFFFF_FFFFU
  } else if self.width <= 0 {
    0U
  } else {
    ((1U << self.width) - 1U) << self.offset
  }
}

///|
pub fn Field::extract(self : Field, raw : UInt32) -> UInt32 {
  (raw & self.mask()) >> self.offset
}

///|
pub fn Field::insert(self : Field, raw : UInt32, val : UInt32) -> UInt32 {
  let m = self.mask()
  (raw & m.lnot()) | ((val << self.offset) & m)
}

///|
/// Spatially bounded MMIO peripheral block.
#derive(Eq, @debug.Debug)
pub(all) struct BoundedRegion {
  base : UInt64
  size : UInt64
}

///|
pub fn BoundedRegion::new(base : UInt64, size : UInt64) -> BoundedRegion {
  { base, size, }
}

///|
pub fn BoundedRegion::check_offset(
  self : BoundedRegion,
  offset : UInt64,
  width : Int32,
) -> UInt64 raise Refused {
  let w = width.to_uint64()
  if offset + w > self.size {
    raise Refused::OutOfBounds(offset~, width~, size=self.size)
  }
  if width > 1 && offset % w != 0UL {
    raise Refused::Unaligned(offset~, align=width)
  }
  self.base + offset
}

///|
/// Assert `offset` is aligned and in-bounds for `width`, capturing caller `SourceLoc`.
#callsite(autofill(loc))
pub fn BoundedRegion::require_offset(
  self : BoundedRegion,
  offset : UInt64,
  width : Int32,
  loc~ : SourceLoc,
) -> UInt64 {
  self.check_offset(offset, width) catch {
    err => abort("moonreg: \{err} (at \{loc})")
  }
}

///|
/// Verify via moonsmt that all `(name, offset, size)` register intervals are pairwise disjoint and fit inside `region_size`.
pub fn verify_layout_smt(
  regs : ArrayView[(String, Int64, Int64)],
  region_size : Int64,
) -> Bool raise Refused {
  let sb = StringBuilder()
  sb.write_string("(set-logic QF_LIA)\n")
  for i = 0; i < regs.length(); i = i + 1 {
    let (_, off, sz) = regs[i]
    if off < 0L || sz <= 0L || off + sz > region_size {
      return false
    }
    sb.write_string("(declare-const off_\{i} Int)\n")
    sb.write_string("(assert (= off_\{i} \{off}))\n")
    sb.write_string(
      "(assert (and (>= off_\{i} 0) (<= (+ off_\{i} \{sz}) \{region_size})))\n",
    )
  }
  for i = 0; i < regs.length(); i = i + 1 {
    let (_, _, szi) = regs[i]
    for j = i + 1; j < regs.length(); j = j + 1 {
      let (_, _, szj) = regs[j]
      sb.write_string(
        "(assert (or (<= (+ off_\{i} \{szi}) off_\{j}) (<= (+ off_\{j} \{szj}) off_\{i})))\n",
      )
    }
  }
  sb.write_string("(check-sat)\n")
  let res = @moonsmt.solve_smt2(sb.to_string()[:]) catch {
    e => raise Refused::SmtRejected(Show::to_string(e))
  }
  res.length() > 0 && res[0] == "sat"
}
