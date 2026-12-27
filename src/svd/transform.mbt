///|
/// Declarative transformation pass applied to an `SvdDevice` before PAC emission.
#derive(Eq, @debug.Debug)
pub(all) enum RegTransform {
  StripPrefix(String)
  MergeArray(prefix~ : String, suffix~ : String)
  SetAccess(register~ : String, access~ : String)
  RenamePeripheral(from~ : String, to~ : String)
}

///|
/// Configuration controlling PAC code generation, merged via `@moonknob.Merge`.
#derive(Eq, @debug.Debug)
pub(all) struct PacConfig {
  emit_bit_ruler : Bool
  emit_enums : Bool
  emit_interrupts : Bool
  emit_reset_consts : Bool
}

///|
/// Default PAC generation configuration (bit rulers, enums, interrupts, resets enabled).
pub fn PacConfig::default() -> PacConfig {
  {
    emit_bit_ruler: true,
    emit_enums: true,
    emit_interrupts: true,
    emit_reset_consts: true,
  }
}

///|
/// Merge two `PacConfig` layers using `@moonknob.Wins` precedence rules.
pub fn PacConfig::merge(
  base : PacConfig,
  extra : PacConfig,
  wins~ : @moonknob.Wins = @moonknob.Wins::Extra,
) -> PacConfig {
  let m = @moonknob.Merge::new(wins)
  {
    emit_bit_ruler: m.pick(
      "emit_bit_ruler",
      base.emit_bit_ruler,
      Some(extra.emit_bit_ruler),
    ),
    emit_enums: m.pick("emit_enums", base.emit_enums, Some(extra.emit_enums)),
    emit_interrupts: m.pick(
      "emit_interrupts",
      base.emit_interrupts,
      Some(extra.emit_interrupts),
    ),
    emit_reset_consts: m.pick(
      "emit_reset_consts",
      base.emit_reset_consts,
      Some(extra.emit_reset_consts),
    ),
  }
}

///|
fn merge_array_regs(
  regs : Array[SvdRegister],
  prefix : String,
  suffix : String,
) -> Array[SvdRegister] {
  let matched : Array[SvdRegister] = []
  let kept : Array[SvdRegister] = []
  for r in regs {
    if r.name.has_prefix(prefix) && r.name.has_suffix(suffix) {
      let mid = r.name[prefix.length():r.name.length() - suffix.length()]
      if mid.length() > 0 {
        let mut all_digits = true
        for ch in mid {
          if ch < '0' || ch > '9' {
            all_digits = false
          }
        }
        if all_digits {
          matched.push(r)
          continue
        }
      }
    }
    kept.push(r)
  }
  if matched.length() <= 1 {
    return regs
  }
  matched.sort_by(fn(a, b) { a.offset.compare(b.offset) })
  let first = matched[0]
  let inc = matched[1].offset - first.offset
  let merged : SvdRegister = {
    ..first,
    name: "\{prefix}\{suffix}",
    dim: matched.length(),
    dim_increment: inc,
  }
  kept.push(merged)
  kept.sort_by(fn(a, b) { a.offset.compare(b.offset) })
  kept
}

///|
/// Apply a sequence of `RegTransform` passes to an `SvdDevice` without mutating
/// the input.
pub fn apply_transforms(
  dev : SvdDevice,
  transforms : ArrayView[RegTransform],
) -> SvdDevice {
  let mut cur = dev
  for tr in transforms {
    let next_periphs : Array[SvdPeripheral] = []
    for p in cur.peripherals {
      match tr {
        RenamePeripheral(from~, to~) =>
          next_periphs.push({
            ..p,
            name: if p.name == from {
              to
            } else {
              p.name
            },
          })
        StripPrefix(pfx) => {
          let regs = p.registers.map(fn(r) {
            match r.name.strip_prefix(pfx) {
              Some(rest) => { ..r, name: rest.to_owned(), }
              None => r
            }
          })
          next_periphs.push({ ..p, registers: regs, })
        }
        SetAccess(register~, access~) => {
          let regs = p.registers.map(fn(r) {
            if r.name == register {
              { ..r, access, }
            } else {
              r
            }
          })
          next_periphs.push({ ..p, registers: regs, })
        }
        MergeArray(prefix~, suffix~) =>
          next_periphs.push({
            ..p,
            registers: merge_array_regs(p.registers, prefix, suffix),
          })
      }
    }
    cur = { ..cur, peripherals: next_periphs, }
  }
  cur
}
