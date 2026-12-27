// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "register layout law invariants" {
  assert_true(@laws.law_bitfield_bounds(0, 1))
  assert_true(@laws.law_bitfield_bounds(16, 16))
  assert_eq(@laws.law_reg_aligned_4(0), 0)
  assert_eq(@laws.law_reg_aligned_4(5), 20)
  assert_true(@laws.law_reg_disjoint(0, 4, 4))
  assert_true(@laws.law_reg_disjoint(4, 8, 16))
  assert_true(@laws.law_region_containment(12, 4, 16))
  assert_true(@laws.law_w1c_non_negative(0))
  assert_true(@laws.law_w1c_non_negative(7))
  assert_eq(@laws.law_field_extract_insert_roundtrip(5, 8), 5)
  assert_true(@laws.law_disjoint_fields_non_interference(0, 4, 4, 8))
  assert_true(@laws.law_reg_array_stride_in_bounds(0, 3, 4, 4, 16))
  assert_eq(@laws.law_pod_fields_compact(8, 4), 12)
}
