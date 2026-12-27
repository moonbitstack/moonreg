---
name: moonreg
description: Phantom-typed MMIO registers, bit fields, bounded regions, deterministic SimBus testing, SMT layout verification, and CMSIS-SVD PAC generation for MoonBit. Use when modelling memory-mapped hardware registers or generating peripheral access code.
---

# moonreg

Install and import the library:

```sh
moon add moonbitstack/moonreg
```

```mbt
test "skill import" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x20UL)
  let ctrl : @moonreg.Reg[@moonreg.ReadWrite, UInt] = @moonreg.Reg::at(0x4000_0000UL)
  ctrl.write(bus, 0x51U)
  assert_eq(ctrl.read(bus), 0x51U)
}
```

## Drive a register block on SimBus

Pick the access marker that matches the hardware. `SimBus` records every transfer, ignores writes to read-only words, and clears bits on write-one-to-clear words.

```mbt
test "skill drive a register block" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x20UL)
  bus.seed_u32(0x04UL, 0x80U)
  let status : @moonreg.Reg[@moonreg.ReadOnly, UInt] = @moonreg.Reg::at(0x4000_0004UL)
  assert_eq(status.read(bus), 0x80U)

  bus.seed_u32(0x0CUL, 0x05U)
  bus.mark_w1c(0x0CUL)
  let irq : @moonreg.Reg[@moonreg.Write1ToClear, UInt] = @moonreg.Reg::at(0x4000_000CUL)
  irq.clear_bits(bus, 0x01U)
  assert_eq(irq.read(bus), 0x04U)
}
```

## Extract and insert a field

`Field` owns the offset, width and mask; `BitFlags` combines whole-word flags without leaking raw shifts into call sites.

```mbt
test "skill field and flags" {
  let mode = @moonreg.Field::new(4, 3)
  let word = mode.insert(0x1234_0000U, 5U)
  assert_eq(mode.extract(word), 5U)
  assert_eq(mode.mask(), 0x70U)
  let flags = @moonreg.BitFlags::of(0b0100_0000U)
  assert_true(flags[6])
  assert_eq((flags | @moonreg.BitFlags::of(0x3U)).bits, 0x43U)
}
```

## Handle refusal instead of ignoring it

Check offsets through `BoundedRegion`, or catch `Refused` from a register read/write. `OutOfBounds` and `Unaligned` carry the offending numbers; `verify_layout_smt` checks a register table for overlap and containment.

```mbt
test "skill bounds and layout" {
  let region = @moonreg.BoundedRegion::new(0x4000_0000UL, 0x10UL)
  let bad : Result[UInt64, @moonreg.Refused] = Ok(region.check_offset(0x10UL, 4)) catch {
    e => Err(e)
  }
  assert_true(bad is Err(OutOfBounds(..)))
  assert_true(
    @moonreg.verify_layout_smt(
      [("CTRL", 0L, 4L), ("STATUS", 4L, 4L)][:],
      16L,
    ),
  )
}
```

## Generate a PAC from CMSIS-SVD

`parse_svd` accepts SVD XML text and returns an `SvdDevice`; `generate_pac` emits typed `Reg` constructors and `Field` bindings. Malformed XML raises `Refused::SvdParse`.

```mbt
test "skill svd to pac" {
  let svd =
    #|<device>
    #|<name>SkillMCU</name>
    #|<peripherals>
    #|<peripheral>
    #|<name>UART0</name>
    #|<baseAddress>0x40000000</baseAddress>
    #|<registers>
    #|<register>
    #|<name>CTRL</name>
    #|<addressOffset>0x00</addressOffset>
    #|<access>read-write</access>
    #|<fields>
    #|<field><name>EN</name><bitOffset>0</bitOffset><bitWidth>1</bitWidth></field>
    #|</fields>
    #|</register>
    #|</registers>
    #|</peripheral>
    #|</peripherals>
    #|</device>
  let dev = @moonreg.parse_svd(svd)
  let pac = @moonreg.generate_pac(dev)
  assert_true(pac.contains("pub fn UART0_CTRL() -> @spec.Reg[@spec.ReadWrite, UInt]"))
  assert_true(pac.contains("UART0_CTRL_EN"))
}
```

## Rules to remember

- `Reg[ReadOnly, UInt]` has no `write`; `Reg[WriteOnly, UInt]` has no `read`. If a call does not compile, the access marker is the reason, not a missing import.
- `Write1ToClear` registers clear bits with `clear_bits(bus, mask)`; writing 1 clears the matching bit.
- `SimBus` offsets passed to `seed_u32`, `mark_ro` and `mark_w1c` are relative to the bus base address.
- `verify_layout_smt` takes an `ArrayView` of `(name, offset, size)`; slice an array literal with `[:]`.
- `Field::new(offset, width)` is for 32-bit words; `SimBus` also offers `read_u64` / `write_u64` through `MmioBus` for 64-bit registers.
