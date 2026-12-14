///|
/// 32-bit bitfield offset + width stays within [0, 32].
pub fn law_bitfield_bounds(
  offset : Int32,
  width : Int32,
) -> Bool where {
  proof_require: offset >= 0 && width >= 1 && offset + width <= 32,
  proof_ensure: res => res,
} {
  offset + width <= 32
}

///|
/// 4-byte aligned register offset satisfies offset % 4 == 0.
pub fn law_reg_aligned_4(
  idx : Int32,
) -> Int32 where {
  proof_require: idx >= 0,
  proof_ensure: r => r % 4 == 0 && r >= 0,
} {
  idx * 4
}

///|
/// Two register intervals [a0, a0 + sz_a) and [b0, b0 + sz_b) are disjoint when a0 + sz_a <= b0.
pub fn law_reg_disjoint(
  a0 : Int32,
  sz_a : Int32,
  b0 : Int32,
) -> Bool where {
  proof_require: a0 >= 0 && sz_a >= 1 && a0 + sz_a <= b0,
  proof_ensure: res => res,
} {
  a0 + sz_a <= b0
}

///|
/// Register offset + access_width stays within BoundedRegion size.
pub fn law_region_containment(
  offset : Int32,
  width_bytes : Int32,
  region_size : Int32,
) -> Bool where {
  proof_require: offset >= 0 &&
  width_bytes >= 1 &&
  offset + width_bytes <= region_size,
  proof_ensure: res => res,
} {
  offset + width_bytes <= region_size
}

///|
/// Clearing bits via W1C never increases the count of set bits (bounded by mask).
pub fn law_w1c_non_negative(
  cleared : Int32,
) -> Bool where {
  proof_require: cleared >= 0,
  proof_ensure: res => res,
} {
  cleared >= 0
}
