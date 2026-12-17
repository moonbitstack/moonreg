///|
/// Direction of a recorded bus transfer.
#derive(Eq, @debug.Debug)
pub(all) enum BusOpKind {
  Read
  Write
}

///|
/// One transfer captured by `SimBus`: direction, absolute address, transfer
/// width in bytes, and the value read or written.
#derive(Eq, @debug.Debug)
pub(all) struct BusTraceEntry {
  op : BusOpKind
  addr : UInt64
  width : Int32
  value : UInt64
}

///|
/// Four-target deterministic in-memory MMIO bus. Memory is a sparse word map
/// inside a bounded region; read-only and write-one-to-clear addresses can be
/// marked, and every transfer is appended to `trace`.
pub struct SimBus {
  region : @spec.BoundedRegion
  mem : Map[UInt64, UInt32]
  w1c_addrs : Map[UInt64, Bool]
  ro_addrs : Map[UInt64, Bool]
  trace : Array[BusTraceEntry]
}

///|
/// Create an empty bus covering `size` bytes starting at `base`.
pub fn SimBus::new(base : UInt64, size : UInt64) -> SimBus {
  {
    region: @spec.BoundedRegion::new(base, size),
    mem: Map([]),
    w1c_addrs: Map([]),
    ro_addrs: Map([]),
    trace: [],
  }
}

///|
/// Mark the 32-bit word at `offset` as write-one-to-clear: writes clear the bits
/// that are 1 in the written value.
pub fn SimBus::mark_w1c(self : SimBus, offset : UInt64) -> Unit {
  self.w1c_addrs[self.region.base + offset] = true
}

///|
/// Mark the 32-bit word at `offset` as read-only: writes are recorded in the
/// trace but leave memory unchanged.
pub fn SimBus::mark_ro(self : SimBus, offset : UInt64) -> Unit {
  self.ro_addrs[self.region.base + offset] = true
}

///|
/// Seed the 32-bit word at `offset` with `val` without recording a bus transfer.
pub fn SimBus::seed_u32(self : SimBus, offset : UInt64, val : UInt32) -> Unit {
  self.mem[self.region.base + offset] = val
}

///|
/// Implements `MmioBus` over the in-memory window, checking bounds and alignment
/// and recording every read and write in `trace`.
pub impl @spec.MmioBus for SimBus with fn read_u8(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 1)
  let word_off = off & 0xFFFF_FFFF_FFFF_FFFCUL
  let shift = ((off & 3UL) * 8UL).to_int()
  let word = self.mem.get(self.region.base + word_off).unwrap_or(0U)
  let b = ((word >> shift) & 0xFFU).to_byte()
  self.trace.push({ op: Read, addr, width: 1, value: b.to_int().to_uint64(), })
  b
}

///|
pub impl @spec.MmioBus for SimBus with fn read_u16(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 2)
  let word_off = off & 0xFFFF_FFFF_FFFF_FFFCUL
  let shift = ((off & 2UL) * 8UL).to_int()
  let word = self.mem.get(self.region.base + word_off).unwrap_or(0U)
  let v = ((word >> shift) & 0xFFFFU).to_uint16()
  self.trace.push({ op: Read, addr, width: 2, value: v.to_uint64(), })
  v
}

///|
pub impl @spec.MmioBus for SimBus with fn read_u32(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 4)
  let v = self.mem.get(addr).unwrap_or(0U)
  self.trace.push({ op: Read, addr, width: 4, value: v.to_uint64(), })
  v
}

///|
pub impl @spec.MmioBus for SimBus with fn read_u64(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 8)
  let lo = self.mem.get(addr).unwrap_or(0U).to_uint64()
  let hi = self.mem.get(addr + 4UL).unwrap_or(0U).to_uint64()
  let v = lo | (hi << 32)
  self.trace.push({ op: Read, addr, width: 8, value: v, })
  v
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u8(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 1)
  if self.ro_addrs.contains(addr) {
    return
  }
  let word_addr = self.region.base + (off & 0xFFFF_FFFF_FFFF_FFFCUL)
  let shift = ((off & 3UL) * 8UL).to_int()
  let prev = self.mem.get(word_addr).unwrap_or(0U)
  let mask = (0xFFU << shift).lnot()
  self.mem[word_addr] = (prev & mask) |
    (val.to_int().reinterpret_as_uint() << shift)
  self.trace.push({
    op: Write,
    addr,
    width: 1,
    value: val.to_int().to_uint64(),
  })
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u16(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 2)
  if self.ro_addrs.contains(addr) {
    return
  }
  let word_addr = self.region.base + (off & 0xFFFF_FFFF_FFFF_FFFCUL)
  let shift = ((off & 2UL) * 8UL).to_int()
  let prev = self.mem.get(word_addr).unwrap_or(0U)
  let mask = (0xFFFFU << shift).lnot()
  self.mem[word_addr] = (prev & mask) | (val.to_uint() << shift)
  self.trace.push({ op: Write, addr, width: 2, value: val.to_uint64(), })
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u32(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 4)
  if self.ro_addrs.contains(addr) {
    self.trace.push({ op: Write, addr, width: 4, value: val.to_uint64(), })
    return
  }
  if self.w1c_addrs.contains(addr) {
    let prev = self.mem.get(addr).unwrap_or(0U)
    self.mem[addr] = prev & val.lnot()
  } else {
    self.mem[addr] = val
  }
  self.trace.push({ op: Write, addr, width: 4, value: val.to_uint64(), })
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u64(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 8)
  if self.ro_addrs.contains(addr) {
    return
  }
  self.mem[addr] = (val & 0xFFFF_FFFFUL).to_uint()
  self.mem[addr + 4UL] = ((val >> 32) & 0xFFFF_FFFFUL).to_uint()
  self.trace.push({ op: Write, addr, width: 8, value: val, })
}
