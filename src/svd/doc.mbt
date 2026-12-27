///|
/// Render an ASCII bit-ruler doc comment line for `reg`, e.g.
/// `/// |31..16 RSVD|15..8 DIV|7..1 RSVD|0 EN|`.
pub fn format_bit_ruler(reg : SvdRegister) -> String {
  let width = if reg.size == 8 || reg.size == 16 || reg.size == 64 {
    reg.size
  } else {
    32
  }
  let sorted = reg.fields.copy()
  sorted.sort_by(fn(a, b) { b.bit_offset.compare(a.bit_offset) })
  let sb = StringBuilder()
  sb.write_string("/// |")
  let mut cursor = width - 1
  for f in sorted {
    let hi = f.bit_offset + f.bit_width - 1
    let lo = f.bit_offset
    if hi < cursor {
      let rhi = cursor
      let rlo = hi + 1
      if rhi == rlo {
        sb.write_string("\{rhi} RSVD|")
      } else {
        sb.write_string("\{rhi}..\{rlo} RSVD|")
      }
    }
    if hi == lo {
      sb.write_string("\{lo} \{f.name}|")
    } else {
      sb.write_string("\{hi}..\{lo} \{f.name}|")
    }
    cursor = lo - 1
  }
  if cursor >= 0 {
    if cursor == 0 {
      sb.write_string("0 RSVD|")
    } else {
      sb.write_string("\{cursor}..0 RSVD|")
    }
  }
  sb.to_string()
}
