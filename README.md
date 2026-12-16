# moonreg

Phantom-typed MMIO registers (`Reg[Access]`), `BitFlags`, multi-bit `Field`, spatially bounded regions (`BoundedRegion`), 4-target deterministic `SimBus`, `moonsmt` layout disjointness verification, and CMSIS-SVD PAC generator (`svdgen`) for MoonBit.

## Packages

| Package | Responsibility |
| :---: | :--- |
| `spec` | `MmioBus` trait, phantom access markers (`ReadOnly`/`WriteOnly`/`ReadWrite`/`Write1ToClear`), `Reg`, `BitFlags`, `Field`, `BoundedRegion`, `verify_layout_smt` (`moonsmt`) |
| `sim` | Four-target deterministic `SimBus` with W1C, RO guard, and `BusTraceEntry` log |
| `svd` | CMSIS-SVD XML parser (`moonxml`), MoonBit PAC generator `generate_pac`, `svdgen_cli_spec` |
| `laws` | Formally proved bitfield, alignment, disjointness & bounds invariants (`moon prove`) |

## Quick Start

```mbt
test "readme quick start" {
  let bus = @moonreg.SimBus::new(0x4000_0000UL, 0x20UL)
  let ctrl : @moonreg.Reg[@moonreg.ReadWrite] = @moonreg.Reg::at(0x4000_0000UL)
  ctrl.write(bus, 0x50U)
  let f = @moonreg.Field::new(4, 3)
  assert_eq(f.extract(ctrl.read(bus)), 5U)
}
```

## Consistency

| Component | Reference | Error |
| :---: | :---: | :---: |
| `Field::insert` / `extract` & W1C | Python bitwise reference | Exact bit-for-bit |

## Conformance

- SVD/CMSIS-SVD register field masks, bounded read/write, and bitflag laws proved in `src/laws` (`moon prove src/laws`) and checked via `scripts/verify_reg_ref.py`.

## Licence

Apache-2.0. See [LICENSE](LICENSE).
