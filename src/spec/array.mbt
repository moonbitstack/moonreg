///|
/// Bounds-checked strided array of homogeneous registers inside a
/// `BoundedRegion`, such as DMA channels, GPIO banks, or PLIC priority tables.
pub struct RegArray[Access, T] {
  region : BoundedRegion
  base_offset : UInt64
  stride : UInt64
  len : Int32
  access : Access
  witness : T
}

///|
/// Construct a strided register array and validate that the first and last
/// elements fit inside `region` and respect the natural alignment of `T`.
pub fn[Access : Default, T : Default + RegWord] RegArray::new(
  region : BoundedRegion,
  base_offset : UInt64,
  stride : UInt64,
  len : Int32,
) -> RegArray[Access, T] raise Refused {
  let w : T = Default::default()
  let bw = RegWord::byte_width(w)
  if len < 0 {
    raise Refused::OutOfBounds(offset=base_offset, width=bw, size=region.size)
  }
  if stride < bw.to_uint64() && len > 1 {
    raise Refused::Overlap("stride \{stride} smaller than element width \{bw}")
  }
  if len > 0 {
    let _ = region.check_offset(base_offset, bw)
    let last_off = base_offset + (len - 1).to_uint64() * stride
    let _ = region.check_offset(last_off, bw)
    if len > 1 && bw > 1 && stride % bw.to_uint64() != 0UL {
      raise Refused::Unaligned(offset=base_offset + stride, align=bw)
    }
  }
  { region, base_offset, stride, len, access: Access::default(), witness: w, }
}

///|
/// Number of register elements in this array.
pub fn[Access, T] RegArray::length(self : RegArray[Access, T]) -> Int32 {
  self.len
}

///|
/// Return the handle for element `index`, raising `Refused::OutOfBounds` if
/// `index` is negative or `>= len`.
pub fn[Access, T : RegWord] RegArray::get(
  self : RegArray[Access, T],
  index : Int32,
) -> Reg[Access, T] raise Refused {
  let bw = self.witness.byte_width()
  if index < 0 || index >= self.len {
    raise Refused::OutOfBounds(
      offset=self.base_offset,
      width=bw,
      size=self.region.size,
    )
  }
  let off = self.base_offset + index.to_uint64() * self.stride
  let addr = self.region.check_offset(off, bw)
  { addr, access: self.access, witness: self.witness, }
}

///|
/// Index into this register array (`regs[idx]`), aborting with source location
/// if `index` is out of bounds.
#alias("_[_]")
pub fn[Access, T : RegWord] RegArray::at(
  self : RegArray[Access, T],
  index : Int32,
) -> Reg[Access, T] {
  self.get(index) catch {
    err => abort("moonreg: \{err}")
  }
}

///|
/// Iterate over every element handle in order from `0` to `len - 1`.
pub fn[Access, T] RegArray::iter(
  self : RegArray[Access, T],
) -> Iter[Reg[Access, T]] {
  let mut i = 0
  Iter(fn() {
    if i >= self.len {
      return None
    }
    let idx = i
    i = i + 1
    let off = self.base_offset + idx.to_uint64() * self.stride
    Some({
      addr: self.region.base + off,
      access: self.access,
      witness: self.witness,
    })
  })
}
