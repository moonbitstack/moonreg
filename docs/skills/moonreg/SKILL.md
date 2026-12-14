---
name: moonreg
description: Phantom-typed MMIO registers, bitfields, SimBus, SMT layout verification, and CMSIS-SVD PAC generator for MoonBit.
---

# moonreg

Use `moonbitstack/moonreg` for hardware register modelling, `SimBus` bare-metal testing, SMT layout proofs, and CMSIS-SVD PAC generation.

```mbt
test "skill reg" {
  let f = @moonreg.Field::new(4, 3)
  assert_eq(f.extract(f.insert(0U, 5U)), 5U)
}
```
