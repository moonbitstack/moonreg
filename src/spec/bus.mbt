///|
/// Every way a register access or layout check can be refused: an offset outside
/// its bounded window, a misaligned transfer, overlapping register slots, a
/// rejected SMT layout, malformed SVD/IP-XACT input, or an injected bus fault.
#derive(Eq, @debug.Debug)
pub(all) suberror Refused {
  OutOfBounds(offset~ : UInt64, width~ : Int32, size~ : UInt64)
  Unaligned(offset~ : UInt64, align~ : Int32)
  Overlap(String)
  SmtRejected(String)
  SvdParse(String)
  Timeout(addr~ : UInt64)
  DecodeError(addr~ : UInt64)
  BusFault(String)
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
    Timeout(addr~) => logger.write_string("Refused::Timeout(addr=\{addr})")
    DecodeError(addr~) =>
      logger.write_string("Refused::DecodeError(addr=\{addr})")
    BusFault(m) => logger.write_string("Refused::BusFault(\{m})")
  }
}

///|
/// Open contract for a memory-mapped bus: native volatile memory, a deterministic
/// test bus, a debug probe, or a custom transport. Register handles take any
/// implementation by reference, so a driver written against `Reg` never changes.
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
/// Spatially bounded MMIO peripheral window starting at `base` and spanning
/// `size` bytes. Offsets are checked against the window before any bus transfer.
#derive(Eq, @debug.Debug)
pub(all) struct BoundedRegion {
  base : UInt64
  size : UInt64
}

///|
/// Create a window of `size` bytes starting at `base`.
pub fn BoundedRegion::new(base : UInt64, size : UInt64) -> BoundedRegion {
  { base, size, }
}

///|
/// Slice a bounded sub-window starting at `offset` and spanning `size` bytes.
pub fn BoundedRegion::subregion(
  self : BoundedRegion,
  offset : UInt64,
  size : UInt64,
) -> BoundedRegion raise Refused {
  if offset > self.size || size > self.size - offset {
    raise Refused::OutOfBounds(offset~, width=size.to_int(), size=self.size)
  }
  { base: self.base + offset, size, }
}

///|
/// Resolve `offset` for a transfer of `width` bytes: refuse an out-of-bounds
/// offset with `OutOfBounds` and a misaligned one with `Unaligned`.
pub fn BoundedRegion::check_offset(
  self : BoundedRegion,
  offset : UInt64,
  width : Int32,
) -> UInt64 raise Refused {
  let w = width.to_uint64()
  if width <= 0 || offset > self.size || w > self.size - offset {
    raise Refused::OutOfBounds(offset~, width~, size=self.size)
  }
  if width > 1 && offset % w != 0UL {
    raise Refused::Unaligned(offset~, align=width)
  }
  self.base + offset
}

///|
/// Assert `offset` is aligned and in-bounds for `width`, capturing the caller's
/// source location so a violation aborts with the offending call site.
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
/// Verify with an SMT solver that all `(name, offset, size)` register intervals
/// are pairwise disjoint and fit inside `region_size`.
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
    let (_, offi, szi) = regs[i]
    for j = i + 1; j < regs.length(); j = j + 1 {
      let (_, offj, szj) = regs[j]
      if offi <= offj {
        sb.write_string("(assert (<= (+ off_\{i} \{szi}) off_\{j}))\n")
      } else {
        sb.write_string("(assert (<= (+ off_\{j} \{szj}) off_\{i}))\n")
      }
    }
  }
  sb.write_string("(check-sat)\n")
  let res = @moonsmt.solve_smt2(sb.to_string()[:]) catch {
    e => raise Refused::SmtRejected(Show::to_string(e))
  }
  res.length() > 0 && res[0] == "sat"
}

///|
/// Verify with an SMT solver that all `(name, bit_offset, bit_width)` bitfields
/// are pairwise disjoint and fit inside `[0, word_bits)`.
pub fn verify_fields_smt(
  fields : ArrayView[(String, Int32, Int32)],
  word_bits~ : Int32 = 32,
) -> Bool raise Refused {
  let slots : Array[(String, Int64, Int64)] = []
  for f in fields {
    let (name, off, w) = f
    slots.push((name, off.to_int64(), w.to_int64()))
  }
  verify_layout_smt(slots[:], word_bits.to_int64())
}
