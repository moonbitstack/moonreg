// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "native volatile bus read/write and hardware fences" {
  let bus = scratch_bus()
  let r32 : @spec.Reg[@spec.ReadWrite, UInt32] = @spec.Reg::in_region(
    bus.region,
    0UL,
  )
  r32.write(bus, 0x1234_5678U)
  io_wmb()
  io_mb()
  io_rmb()
  compiler_fence()
  assert_eq(r32.read(bus), 0x1234_5678U)
  let r64 : @spec.Reg[@spec.ReadWrite, UInt64] = @spec.Reg::in_region(
    bus.region,
    8UL,
  )
  r64.write(bus, 0x0102_0304_0506_0708UL)
  assert_eq(r64.read(bus), 0x0102_0304_0506_0708UL)
}
