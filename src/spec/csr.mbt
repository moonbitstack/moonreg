///|
/// Direction of a recorded CSR operation.
#derive(Eq, @debug.Debug)
pub(all) enum CsrOpKind {
  Read
  Write
  SetBits
  ClearBits
}

///|
/// One CSR access recorded by `SimCsrBus`.
#derive(Eq, @debug.Debug)
pub(all) struct CsrTraceEntry {
  op : CsrOpKind
  csr : UInt32
  value : UInt64
  prev : UInt64
}

///|
/// Open contract for architecture Control and Status Registers (RISC-V CSRs,
/// AArch64 system registers, x86 MSRs).
pub(open) trait CsrBus {
  fn csr_read(Self, UInt32) -> UInt64 raise Refused
  fn csr_write(Self, UInt32, UInt64) -> Unit raise Refused
  fn csr_set_bits(Self, UInt32, UInt64) -> UInt64 raise Refused
  fn csr_clear_bits(Self, UInt32, UInt64) -> UInt64 raise Refused
}

///|
/// Phantom-typed handle for a single architecture CSR.
pub struct CsrReg[Access, T] {
  csr : UInt32
  access : Access
  witness : T
}

///|
/// Construct a phantom-typed CSR handle for register number `csr`.
pub fn[Access : Default, T : Default] CsrReg::at(
  csr : UInt32,
) -> CsrReg[Access, T] {
  { csr, access: Default::default(), witness: Default::default(), }
}

///|
/// Read the CSR through `bus` (`csrr`).
pub fn[Access : CanRead, T : RegWord] CsrReg::read(
  self : CsrReg[Access, T],
  bus : &CsrBus,
) -> T raise Refused {
  let _ = self.access.allow_read()
  self.witness.from_u64(bus.csr_read(self.csr))
}

///|
/// Write `val` to the CSR through `bus` (`csrrw`).
pub fn[Access : CanWrite, T : RegWord] CsrReg::write(
  self : CsrReg[Access, T],
  bus : &CsrBus,
  val : T,
) -> Unit raise Refused {
  let _ = self.access.allow_write()
  bus.csr_write(self.csr, val.to_u64())
}

///|
/// Atomically set bits specified by `mask` (`csrrs`), returning the previous value.
pub fn[Access : CanRead + CanWrite, T : RegWord] CsrReg::set_bits(
  self : CsrReg[Access, T],
  bus : &CsrBus,
  mask : T,
) -> T raise Refused {
  let _ = CanRead::allow_read(self.access)
  let _ = CanWrite::allow_write(self.access)
  self.witness.from_u64(bus.csr_set_bits(self.csr, mask.to_u64()))
}

///|
/// Atomically clear bits specified by `mask` (`csrrc`), returning the previous value.
pub fn[Access : CanRead + CanWrite, T : RegWord] CsrReg::clear_bits(
  self : CsrReg[Access, T],
  bus : &CsrBus,
  mask : T,
) -> T raise Refused {
  let _ = CanRead::allow_read(self.access)
  let _ = CanWrite::allow_write(self.access)
  self.witness.from_u64(bus.csr_clear_bits(self.csr, mask.to_u64()))
}

///|
/// Deterministic in-memory CSR bus for unit testing RISC-V/ARM system code.
pub struct SimCsrBus {
  regs : Map[UInt32, UInt64]
  trace : Array[CsrTraceEntry]
}

///|
/// Create an empty `SimCsrBus`.
pub fn SimCsrBus::new() -> SimCsrBus {
  { regs: Map([]), trace: [], }
}

///|
/// Seed a CSR value without recording a trace entry.
pub fn SimCsrBus::seed(self : SimCsrBus, csr : UInt32, value : UInt64) -> Unit {
  self.regs[csr] = value
}

///|
pub impl CsrBus for SimCsrBus with fn csr_read(self, csr) {
  let v = self.regs.get(csr).unwrap_or(0UL)
  self.trace.push({ op: Read, csr, value: v, prev: v, })
  v
}

///|
pub impl CsrBus for SimCsrBus with fn csr_write(self, csr, value) {
  let prev = self.regs.get(csr).unwrap_or(0UL)
  self.regs[csr] = value
  self.trace.push({ op: Write, csr, value, prev, })
}

///|
pub impl CsrBus for SimCsrBus with fn csr_set_bits(self, csr, mask) {
  let prev = self.regs.get(csr).unwrap_or(0UL)
  let next = prev | mask
  self.regs[csr] = next
  self.trace.push({ op: SetBits, csr, value: mask, prev, })
  prev
}

///|
pub impl CsrBus for SimCsrBus with fn csr_clear_bits(self, csr, mask) {
  let prev = self.regs.get(csr).unwrap_or(0UL)
  let next = prev & mask.lnot()
  self.regs[csr] = next
  self.trace.push({ op: ClearBits, csr, value: mask, prev, })
  prev
}

///|
/// Burst-read bytes from an MMIO FIFO data register at `addr` into `dst`.
pub fn read_fifo_slice(
  bus : &MmioBus,
  addr : UInt64,
  dst : @slice.MutByteSlice,
) -> Unit raise Refused {
  for i = 0; i < dst.length(); i = i + 1 {
    let b = bus.read_u8(addr)
    dst.set(i, b) catch {
      e => raise Refused::BusFault(Show::to_string(e))
    }
  }
}

///|
/// Burst-write bytes from `src` into an MMIO FIFO data register at `addr`.
pub fn write_fifo_slice(
  bus : &MmioBus,
  addr : UInt64,
  src : BytesView,
) -> Unit raise Refused {
  for i = 0; i < src.length(); i = i + 1 {
    bus.write_u8(addr, src[i])
  }
}

///|
/// Zero-copy DMA descriptor ring backed by `@moonvar.MutByteSlice`.
pub struct DmaRing[T] {
  buf : @slice.MutByteSlice
  capacity : Int32
  stride : Int32
  mut head : Int32
  mut tail : Int32
  mut count : Int32
  marker : T?
}

///|
/// Allocate a descriptor ring over `buf` holding `capacity` slots of `stride` bytes.
pub fn[T] DmaRing::new(
  buf : @slice.MutByteSlice,
  capacity : Int32,
  stride : Int32,
) -> DmaRing[T] raise Refused {
  if capacity <= 0 || stride <= 0 {
    raise Refused::BusFault("DMA ring capacity and stride must be positive")
  }
  let need = capacity * stride
  if need > buf.length() {
    raise Refused::OutOfBounds(
      offset=0UL,
      width=need,
      size=buf.length().to_uint64(),
    )
  }
  { buf, capacity, stride, head: 0, tail: 0, count: 0, marker: None, }
}

///|
/// Number of queued descriptors currently in the ring.
pub fn[T] DmaRing::len(self : DmaRing[T]) -> Int32 {
  self.count
}

///|
/// Maximum descriptor count this ring can hold.
pub fn[T] DmaRing::capacity(self : DmaRing[T]) -> Int32 {
  self.capacity
}

///|
/// Whether no descriptors are currently queued.
pub fn[T] DmaRing::is_empty(self : DmaRing[T]) -> Bool {
  self.count == 0
}

///|
/// Whether the ring has no free descriptor slots.
pub fn[T] DmaRing::is_full(self : DmaRing[T]) -> Bool {
  self.count >= self.capacity
}

///|
/// Encode `item` into the next free slot and advance `head`. Returns `false` if full.
pub fn[T : @pod.Pod] DmaRing::push(
  self : DmaRing[T],
  item : T,
) -> Bool raise Refused {
  if self.is_full() {
    return false
  }
  let sz = item.byte_size()
  if sz > self.stride {
    raise Refused::BusFault("POD size \{sz} exceeds ring stride \{self.stride}")
  }
  let off = self.head * self.stride
  item.encode_le(self.buf, off) catch {
    e => raise Refused::BusFault(Show::to_string(e))
  }
  self.head = (self.head + 1) % self.capacity
  self.count = self.count + 1
  true
}

///|
/// Return a zero-copy `PodView` over slot `index`.
pub fn[T] DmaRing::slot_view(
  self : DmaRing[T],
  index : Int32,
) -> @pod.PodView raise Refused {
  if index < 0 || index >= self.capacity {
    raise Refused::OutOfBounds(
      offset=index.to_uint64(),
      width=self.stride,
      size=self.buf.length().to_uint64(),
    )
  }
  let bytes = self.buf.to_bytes()
  let start = index * self.stride
  @pod.PodView::cast(bytes[start:start + self.stride], self.stride) catch {
    e => raise Refused::BusFault(Show::to_string(e))
  }
}

///|
/// Advance the consumer tail by one slot and return the consumed slot index.
pub fn[T] DmaRing::pop_index(self : DmaRing[T]) -> Int32? {
  if self.is_empty() {
    return None
  }
  let idx = self.tail
  self.tail = (self.tail + 1) % self.capacity
  self.count = self.count - 1
  Some(idx)
}
