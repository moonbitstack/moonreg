///|
/// Packed 32-bit flag word. Combining flags with `|`, `&` and `^` stays inside
/// the mask type, and `[bit]` tests one bit without exposing the raw integer.
#derive(Eq, @debug.Debug)
pub(all) struct BitFlags {
  bits : UInt32
}

///|
/// Wrap a raw 32-bit word as `BitFlags`.
pub fn BitFlags::of(bits : UInt32) -> BitFlags {
  { bits, }
}

///|
/// Empty flag set (no bits set).
pub fn BitFlags::empty() -> BitFlags {
  { bits: 0U, }
}

///|
/// Whether no bits are set.
pub fn BitFlags::is_empty(self : BitFlags) -> Bool {
  self.bits == 0U
}

///|
/// Whether every bit set in `mask` is also set in `self`.
pub fn BitFlags::has(self : BitFlags, mask : UInt32) -> Bool {
  (self.bits & mask) == mask
}

///|
/// Whether `self` and `other` share at least one set bit.
pub fn BitFlags::intersects(self : BitFlags, other : BitFlags) -> Bool {
  (self.bits & other.bits) != 0U
}

///|
/// Return a copy of these flags with every bit in `mask` set.
pub fn BitFlags::with_set(self : BitFlags, mask : UInt32) -> BitFlags {
  { bits: self.bits | mask, }
}

///|
/// Return a copy of these flags with every bit in `mask` cleared.
pub fn BitFlags::with_cleared(self : BitFlags, mask : UInt32) -> BitFlags {
  { bits: self.bits & mask.lnot(), }
}

///|
/// Return the bitwise complement of these flags.
pub fn BitFlags::complement(self : BitFlags) -> BitFlags {
  { bits: self.bits.lnot(), }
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
/// Multi-bit field at `offset` and `width` bits inside a 32-bit register.
#derive(Eq, @debug.Debug)
pub(all) struct Field {
  offset : Int32
  width : Int32
}

///|
/// Create a field descriptor for `width` bits starting at bit `offset`.
pub fn Field::new(offset : Int32, width : Int32) -> Field {
  { offset, width, }
}

///|
/// The field's bits shifted into place, ready to mask a register word.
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
/// Extract the field from `raw`, shifted down to bit 0.
pub fn Field::extract(self : Field, raw : UInt32) -> UInt32 {
  (raw & self.mask()) >> self.offset
}

///|
/// Return `raw` with the field replaced by `val`; bits outside the field are
/// preserved.
pub fn Field::insert(self : Field, raw : UInt32, val : UInt32) -> UInt32 {
  let m = self.mask()
  (raw & m.lnot()) | ((val << self.offset) & m)
}

///|
/// Whether any bit of this field is non-zero in `raw`.
pub fn Field::is_set(self : Field, raw : UInt32) -> Bool {
  (raw & self.mask()) != 0U
}

///|
/// Whether two bitfields overlap on any bit position.
pub fn Field::overlaps(self : Field, other : Field) -> Bool {
  (self.mask() & other.mask()) != 0U
}

///|
/// Bind a raw value to this field to form a composable `FieldValue`.
pub fn Field::val(self : Field, value : UInt32) -> FieldValue {
  let m = self.mask()
  { mask: m, value: (value << self.offset) & m, }
}

///|
/// Form a `FieldValue` that clears all bits of this field to 0.
pub fn Field::clear(self : Field) -> FieldValue {
  { mask: self.mask(), value: 0U, }
}

///|
/// Masked value update for one or more fields combined with `+`.
#derive(Eq, @debug.Debug)
pub(all) struct FieldValue {
  mask : UInt32
  value : UInt32
}

///|
/// Create a `FieldValue` from an explicit shifted `mask` and `value`.
pub fn FieldValue::new(mask : UInt32, value : UInt32) -> FieldValue {
  { mask, value: value & mask, }
}

///|
/// Apply this masked update to `raw`, preserving bits outside `mask`.
pub fn FieldValue::apply(self : FieldValue, raw : UInt32) -> UInt32 {
  (raw & self.mask.lnot()) | (self.value & self.mask)
}

///|
/// Whether every bit selected by `mask` in `raw` equals `value`.
pub fn FieldValue::matches_all(self : FieldValue, raw : UInt32) -> Bool {
  (raw & self.mask) == self.value
}

///|
/// Whether any non-zero bit in `value` is also set in `raw`.
pub fn FieldValue::matches_any(self : FieldValue, raw : UInt32) -> Bool {
  (raw & self.value) != 0U
}

///|
pub impl Add for FieldValue with fn add(self, other) {
  let combined_mask = self.mask | other.mask
  let combined_val = (self.value & other.mask.lnot()) |
    (other.value & other.mask)
  { mask: combined_mask, value: combined_val, }
}
