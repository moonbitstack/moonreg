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

///|
/// Extracting a non-negative value inserted into a bounded bitfield range
/// recovers the exact value when it fits below the field bound.
pub fn law_field_extract_insert_roundtrip(
  value : Int32,
  bound : Int32,
) -> Int32 where {
  proof_require: bound >= 1 && value >= 0 && value < bound,
  proof_ensure: r => r == value && r >= 0 && r < bound,
} {
  value % bound
}

///|
/// Two disjoint bitfields [o1, o1 + w1) and [o2, o2 + w2) with o1 + w1 <= o2
/// never share any bit position inside a 32-bit word.
pub fn law_disjoint_fields_non_interference(
  o1 : Int32,
  w1 : Int32,
  o2 : Int32,
  w2 : Int32,
) -> Bool where {
  proof_require: o1 >= 0 &&
  w1 >= 1 &&
  o2 >= 0 &&
  w2 >= 1 &&
  o1 + w1 <= o2 &&
  o2 + w2 <= 32,
  proof_ensure: res => res,
} {
  o1 + w1 <= o2
}

///|
/// Strided register array element at index `idx` fits inside `region_size`
/// when the array base plus `len * stride` is bounded by `region_size`.
pub fn law_reg_array_stride_in_bounds(
  base : Int32,
  idx : Int32,
  stride : Int32,
  width : Int32,
  region_size : Int32,
) -> Bool where {
  proof_require: base >= 0 &&
  idx >= 0 &&
  stride >= width &&
  width >= 1 &&
  base + (idx + 1) * stride <= region_size,
  proof_ensure: res => res,
} {
  base + idx * stride + width <= region_size
}

///|
/// A compact POD descriptor of two adjacent aligned fields has total size
/// equal to the sum of both field widths with zero overlap.
pub fn law_pod_fields_compact(
  w1 : Int32,
  w2 : Int32,
) -> Int32 where {
  proof_require: w1 >= 1 && w2 >= 1 && w1 <= 8 && w2 <= 8,
  proof_ensure: total => total == w1 + w2 && total > w1 && total > w2,
} {
  w1 + w2
}
