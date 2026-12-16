// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "BitFlags bracket bit indexing and bitwise operators" {
  let a = @spec.BitFlags::of(0b0101U)
  let b = @spec.BitFlags::of(0b0011U)
  assert_eq(a[0], true)
  assert_eq(a[1], false)
  assert_eq(a[2], true)
  assert_eq((a | b)[1], true)
  assert_eq((a & b).bits, 0b0001U)
  assert_eq((a ^ b).bits, 0b0110U)
  let reg = @spec.BoundedRegion::new(0x1000UL, 0x100UL)
  assert_eq(reg.require_offset(0x10UL, 4), 0x1010UL)
}
