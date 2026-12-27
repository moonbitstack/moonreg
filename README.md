<div align="center">

<img src="docs/assets/logo.svg" width="104" height="104" alt="moonreg">

# moonreg

**Memory-mapped registers with boundaries and types.**  
Phantom read/write permissions, bit fields, a deterministic test bus, SMT layout checks and CMSIS-SVD PAC generation for MoonBit.

<p>
  <a href="https://moonbitstack.github.io/moonreg/"><kbd>&nbsp;Home&nbsp;</kbd></a>
  &nbsp;
  <a href="https://moonbitstack.github.io/moonreg/guide.html"><kbd>&nbsp;Guide&nbsp;</kbd></a>
  &nbsp;
  <a href="https://moonbitstack.github.io/moonreg/api.html"><kbd>&nbsp;API reference&nbsp;</kbd></a>
  &nbsp;
  <a href="https://mooncakes.io/docs/moonbitstack/moonreg"><kbd>&nbsp;mooncakes&nbsp;</kbd></a>
</p>

</div>

---

moonreg models hardware registers as small values instead of raw addresses. A register handle carries its read/write permission in a phantom type; fields own their shift and mask; a bounded window refuses out-of-bounds or misaligned transfers before a bus is touched; and a deterministic in-memory bus lets a driver run its read/write sequence without hardware.

## Install

```sh
moon add moonbitstack/moonreg
```

## Quick start

```mbt
test "readme quick start" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x20UL)
  let ctrl : @moonreg.Reg[@moonreg.ReadWrite, UInt] = @moonreg.Reg::at(0x4000_0000UL)
  let mode = @moonreg.Field::new(4, 3)
  ctrl.write(bus, mode.insert(0U, 5U))
  println(mode.extract(ctrl.read(bus)))
}
```

Prints:

```
5
```

## What is in the box

| Piece | What it does |
| :-- | :-- |
| `MmioBus` | Open contract for any memory-mapped transport. Register handles take any implementation by reference, so a driver does not change between simulation, a debug probe and physical memory. |
| `Reg[Access, UInt]` | Phantom-typed 32-bit register handle. `ReadOnly` only reads, `WriteOnly` only writes, `ReadWrite` does both, and `Write1ToClear` clears bits through `clear_bits`. Calling a method the marker does not support is a compile error. |
| `BitFlags` | 32-bit flag word with `with_set`, `with_cleared`, `has`, `[bit]` indexing and `&`, `|`, `^`. |
| `Field` | Bit-range descriptor deriving `mask`, `extract` and `insert` from an offset and width. |
| `BoundedRegion` | Window of `base` and `size` bytes. `check_offset(offset, width)` refuses out-of-bounds or misaligned transfers with `Refused::OutOfBounds` or `Refused::Unaligned`; `require_offset` aborts at the call site with the offending location. |
| `SimBus` | Four-target deterministic in-memory bus. It records every transfer in `trace`, ignores writes to read-only words, and clears bits on write-one-to-clear words. |
| `SvdDevice`, `parse_svd` | CMSIS-SVD XML parser: peripherals, base addresses, registers, offsets, access strings and bit fields. |
| `generate_pac` | Turns a parsed SVD device into MoonBit peripheral access code: typed register constructors and `Field` bindings. |
| `verify_layout_smt` | Asks an SMT solver whether register slots `(name, offset, size)` fit the region and are pairwise disjoint. |

## Predictable refusal

```mbt
test "readme refusal" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x10UL)
  let out_of_window : @moonreg.Reg[@moonreg.ReadWrite, UInt] = @moonreg.Reg::at(0x4000_0010UL)
  let result : Result[UInt32, @moonreg.Refused] = Ok(out_of_window.read(bus)) catch {
    e => Err(e)
  }
  assert_true(result is Err(OutOfBounds(..)))

  let region = @moonreg.BoundedRegion::new(0x4000_0000UL, 0x10UL)
  let misaligned : Result[UInt64, @moonreg.Refused] = Ok(
    region.check_offset(0x2UL, 4),
  ) catch {
    e => Err(e)
  }
  assert_true(misaligned is Err(Unaligned(..)))
}
```

The same rule applies to writes: a `Reg[ReadOnly, UInt]` has no `write` method, so the forbidden case never reaches the bus.

## From an SVD description to a PAC

```mbt
test "readme svd to pac" {
  let svd =
    #|<device>
    #|<name>DemoMCU</name>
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
    #|<field><name>MODE</name><bitOffset>4</bitOffset><bitWidth>3</bitWidth></field>
    #|</fields>
    #|</register>
    #|</registers>
    #|</peripheral>
    #|</peripherals>
    #|</device>
  let device = @moonreg.parse_svd(svd)
  assert_eq(device.name, "DemoMCU")
  assert_eq(device.peripherals[0].registers[0].fields[1].name, "MODE")
  let pac = @moonreg.generate_pac(device)
  assert_true(pac.contains("pub fn UART0_CTRL() -> @spec.Reg[@spec.ReadWrite, UInt]"))
  assert_true(pac.contains("pub let UART0_CTRL_MODE : @spec.Field = @spec.Field::new(4, 3)"))
}
```

## Packages

| Package | Responsibility |
| :-- | :-- |
| `moonreg` | Umbrella import: workflow functions and re-exports of the shared register, bus and SVD types. |
| `moonreg/spec` | `MmioBus`, access markers, `Reg`, `BitFlags`, `Field`, `BoundedRegion`, `Refused` and `verify_layout_smt`. |
| `moonreg/sim` | `SimBus`, `BusOpKind` and `BusTraceEntry`. |
| `moonreg/svd` | `parse_svd`, `generate_pac`, `svdgen_cli_spec` and the `Svd*` model types. |
| `moonreg/laws` | Formal statements for bitfield bounds, alignment, disjoint slots, region containment and W1C monotonicity. |
| `moonreg/cmd/svdgen` | Command-line entry over the SVD workflow. |

Every package compiles for `wasm`, `wasm-gc`, `js` and `native`.

## Conformance

CI verifies all targets on `ubuntu-26.04`, `macos-26`, and `windows-2025`, and runs a parallel `conformance` job covering `moon prove src/laws` formal invariants, `scripts/verify_reg_ref.py`, `moon test` conformance suite.

## Licence

Apache-2.0. See [LICENSE](LICENSE).
