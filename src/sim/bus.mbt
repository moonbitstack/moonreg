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
/// inside a bounded region with read-only, W1C, W1S, RC semantics, dynamic
/// hooks, watchpoints, fault injection, and a complete transfer trace.
pub struct SimBus {
  region : @spec.BoundedRegion
  mem : Map[UInt64, UInt32]
  w1c_addrs : Map[UInt64, Bool]
  w1s_addrs : Map[UInt64, Bool]
  rc_addrs : Map[UInt64, Bool]
  ro_addrs : Map[UInt64, Bool]
  read_hooks : Map[UInt64, (UInt32) -> UInt32]
  write_hooks : Map[UInt64, (UInt32) -> Unit]
  watch_cbs : Map[UInt64, Array[(BusTraceEntry) -> Unit]]
  mut watch_hits : Int32
  mut fault : FaultPolicy
  mut ops_seen : Int32
  trace : Array[BusTraceEntry]
}

///|
/// Create an empty bus covering `size` bytes starting at `base`.
pub fn SimBus::new(base : UInt64, size : UInt64) -> SimBus {
  {
    region: @spec.BoundedRegion::new(base, size),
    mem: Map([]),
    w1c_addrs: Map([]),
    w1s_addrs: Map([]),
    rc_addrs: Map([]),
    ro_addrs: Map([]),
    read_hooks: Map([]),
    write_hooks: Map([]),
    watch_cbs: Map([]),
    watch_hits: 0,
    fault: FaultPolicy::None,
    ops_seen: 0,
    trace: [],
  }
}

///|
/// Construct a `SimBus` seeded from `(offset, reset_value, access)` tuples.
pub fn SimBus::from_device(
  base : UInt64,
  size : UInt64,
  regs : ArrayView[(UInt64, UInt32, String)],
) -> SimBus {
  let bus = SimBus::new(base, size)
  for r in regs {
    let (off, reset, access) = r
    bus.seed_u32(off, reset)
    match access {
      "ro" | "read-only" => bus.mark_ro(off)
      "w1c" | "oneToClear" => bus.mark_w1c(off)
      "w1s" | "oneToSet" => bus.mark_w1s(off)
      "rc" | "readToClear" => bus.mark_rc(off)
      _ => ()
    }
  }
  bus
}

///|
/// Mark the 32-bit word at `offset` as write-one-to-clear.
pub fn SimBus::mark_w1c(self : SimBus, offset : UInt64) -> Unit {
  self.w1c_addrs[self.region.base + offset] = true
}

///|
/// Mark the 32-bit word at `offset` as write-one-to-set.
pub fn SimBus::mark_w1s(self : SimBus, offset : UInt64) -> Unit {
  self.w1s_addrs[self.region.base + offset] = true
}

///|
/// Mark the 32-bit word at `offset` as read-to-clear.
pub fn SimBus::mark_rc(self : SimBus, offset : UInt64) -> Unit {
  self.rc_addrs[self.region.base + offset] = true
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
fn SimBus::record(self : SimBus, entry : BusTraceEntry) -> Unit {
  self.trace.push(entry)
  self.notify_watch(entry)
}

///|
fn SimBus::apply_read_word(self : SimBus, addr : UInt64) -> UInt32 {
  let raw = self.mem.get(addr).unwrap_or(0U)
  let val = match self.read_hooks.get(addr) {
    Some(cb) => cb(raw)
    None => raw
  }
  if self.rc_addrs.contains(addr) {
    self.mem[addr] = 0U
  }
  val
}

///|
fn SimBus::apply_write_word(self : SimBus, addr : UInt64, val : UInt32) -> Unit {
  if self.ro_addrs.contains(addr) {
    return
  }
  if self.w1c_addrs.contains(addr) {
    let prev = self.mem.get(addr).unwrap_or(0U)
    self.mem[addr] = prev & val.lnot()
  } else if self.w1s_addrs.contains(addr) {
    let prev = self.mem.get(addr).unwrap_or(0U)
    self.mem[addr] = prev | val
  } else {
    self.mem[addr] = val
  }
  match self.write_hooks.get(addr) {
    Some(cb) => cb(val)
    None => ()
  }
}

///|
pub impl @spec.MmioBus for SimBus with fn read_u8(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 1)
  let _ = self.check_fault(addr)
  let word_addr = self.region.base + (off & 0xFFFF_FFFF_FFFF_FFFCUL)
  let shift = ((off & 3UL) * 8UL).to_int()
  let word = self.apply_read_word(word_addr)
  let b = ((word >> shift) & 0xFFU).to_byte()
  let v = self.maybe_flip(addr, b.to_int().to_uint64())
  let fb = (v & 0xFFUL).to_byte()
  self.record({ op: Read, addr, width: 1, value: v, })
  fb
}

///|
pub impl @spec.MmioBus for SimBus with fn read_u16(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 2)
  let _ = self.check_fault(addr)
  let word_addr = self.region.base + (off & 0xFFFF_FFFF_FFFF_FFFCUL)
  let shift = ((off & 2UL) * 8UL).to_int()
  let word = self.apply_read_word(word_addr)
  let v = self.maybe_flip(addr, ((word >> shift) & 0xFFFFU).to_uint64())
  self.record({ op: Read, addr, width: 2, value: v, })
  (v & 0xFFFFUL).to_uint16()
}

///|
pub impl @spec.MmioBus for SimBus with fn read_u32(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 4)
  let _ = self.check_fault(addr)
  let v = self.maybe_flip(addr, self.apply_read_word(addr).to_uint64())
  self.record({ op: Read, addr, width: 4, value: v, })
  (v & 0xFFFF_FFFFUL).to_uint()
}

///|
pub impl @spec.MmioBus for SimBus with fn read_u64(self, addr) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 8)
  let _ = self.check_fault(addr)
  let lo = self.apply_read_word(addr).to_uint64()
  let hi = self.apply_read_word(addr + 4UL).to_uint64()
  let v = self.maybe_flip(addr, lo | (hi << 32))
  self.record({ op: Read, addr, width: 8, value: v, })
  v
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u8(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 1)
  let _ = self.check_fault(addr)
  let word_addr = self.region.base + (off & 0xFFFF_FFFF_FFFF_FFFCUL)
  if !self.ro_addrs.contains(addr) && !self.ro_addrs.contains(word_addr) {
    let shift = ((off & 3UL) * 8UL).to_int()
    let prev = self.mem.get(word_addr).unwrap_or(0U)
    let mask = (0xFFU << shift).lnot()
    let next = (prev & mask) | (val.to_int().reinterpret_as_uint() << shift)
    self.mem[word_addr] = next
    match self.write_hooks.get(word_addr) {
      Some(cb) => cb(next)
      None => ()
    }
  }
  self.record({ op: Write, addr, width: 1, value: val.to_int().to_uint64(), })
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u16(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 2)
  let _ = self.check_fault(addr)
  let word_addr = self.region.base + (off & 0xFFFF_FFFF_FFFF_FFFCUL)
  if !self.ro_addrs.contains(addr) && !self.ro_addrs.contains(word_addr) {
    let shift = ((off & 2UL) * 8UL).to_int()
    let prev = self.mem.get(word_addr).unwrap_or(0U)
    let mask = (0xFFFFU << shift).lnot()
    let next = (prev & mask) | (val.to_uint() << shift)
    self.mem[word_addr] = next
    match self.write_hooks.get(word_addr) {
      Some(cb) => cb(next)
      None => ()
    }
  }
  self.record({ op: Write, addr, width: 2, value: val.to_uint64(), })
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u32(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 4)
  let _ = self.check_fault(addr)
  self.apply_write_word(addr, val)
  self.record({ op: Write, addr, width: 4, value: val.to_uint64(), })
}

///|
pub impl @spec.MmioBus for SimBus with fn write_u64(self, addr, val) {
  let off = addr - self.region.base
  let _ = self.region.check_offset(off, 8)
  let _ = self.check_fault(addr)
  self.apply_write_word(addr, (val & 0xFFFF_FFFFUL).to_uint())
  self.apply_write_word(addr + 4UL, ((val >> 32) & 0xFFFF_FFFFUL).to_uint())
  self.record({ op: Write, addr, width: 8, value: val, })
}
