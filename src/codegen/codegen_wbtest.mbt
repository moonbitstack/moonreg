// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
test "compile_source emits region, typed registers, fields, bitflags, and pod impl" {
  let src =
    #|#reg.block(size="0x10")
    #|pub struct UartRegs {
    #|  #reg.reg(offset="0x0", width="u32", access="rw")
    #|  ctrl : UInt32
    #|  #reg.reg(offset="0x4", width="u32", access="ro")
    #|  stat : UInt32
    #|  #reg.reg(offset="0x8", width="u32", access="w1c")
    #|  irq : UInt32
    #|  #reg.reg(offset="0xC", width="u32", access="w1s")
    #|  set : UInt32
    #|  #reg.field(bits="7..=4")
    #|  mode : UInt32
    #|  #reg.field(bits="0")
    #|  en : UInt32
    #|}
    #|
    #|#reg.bitflags(repr="u32")
    #|pub struct UartFlags {
    #|  raw : UInt32
    #|}
    #|
    #|#reg.pod
    #|pub struct DmaDesc {
    #|  addr : UInt64
    #|  len : UInt32
    #|}
  let out = compile_source(src, filename="uart.mbt")
  assert_true(out.contains("UartRegs::region"))
  assert_true(out.contains("UartRegs::ctrl"))
  assert_true(out.contains("@spec.ReadOnly"))
  assert_true(out.contains("@spec.Write1ToClear"))
  assert_true(out.contains("@spec.Write1ToSet"))
  assert_true(out.contains("@spec.Reg::at"))
  assert_true(out.contains("UartRegs::field_mode"))
  assert_true(out.contains("UartFlags::flags"))
  assert_true(out.contains("@spec.BitFlags::of"))
  assert_true(out.contains("pub impl @pod.Pod for DmaDesc"))
  assert_true(out.contains("DmaDesc::decode_le"))
  assert_true(out.contains("DmaDesc::layout"))
}

///|
test "compile_source rejects overlapping registers and bitfields" {
  let src =
    #|#reg.block(size="0x10")
    #|pub struct BadOverlap {
    #|  #reg.reg(offset="0x0", width="u32", access="rw")
    #|  a : UInt32
    #|  #reg.reg(offset="0x2", width="u16", access="ro")
    #|  b : UInt16
    #|}
  let res : Result[String, Error] = Ok(compile_source(src)) catch {
    e => Err(e)
  }
  assert_true(res is Err(@spec.Refused::Overlap(_)))
  let bad_bits =
    #|#reg.block(size="0x10")
    #|pub struct BadBits {
    #|  #reg.field(bits="7..=4")
    #|  f1 : UInt32
    #|  #reg.field(bits="5..=2")
    #|  f2 : UInt32
    #|}
  let rbits : Result[String, Error] = Ok(compile_source(bad_bits)) catch {
    e => Err(e)
  }
  assert_true(rbits is Err(@spec.Refused::Overlap(_)))
}

///|
test "compile_source rejects out-of-bounds and unaligned registers" {
  let oob =
    #|#reg.block(size="0x08")
    #|pub struct BadOob {
    #|  #reg.reg(offset="0x8", width="u32", access="rw")
    #|  a : UInt32
    #|}
  let r1 : Result[String, Error] = Ok(compile_source(oob)) catch { e => Err(e) }
  assert_true(r1 is Err(@spec.Refused::OutOfBounds(..)))
  let unaligned =
    #|#reg.block(size="0x10")
    #|pub struct BadAlign {
    #|  #reg.reg(offset="0x2", width="u32", access="rw")
    #|  a : UInt32
    #|}
  let r2 : Result[String, Error] = Ok(compile_source(unaligned)) catch {
    e => Err(e)
  }
  assert_true(r2 is Err(@spec.Refused::Unaligned(..)))
}
