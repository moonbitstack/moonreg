// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Attribute-driven register block, bitfield, bitflag, and DMA POD code
/// generator backed by `moonast` and `@spec.verify_layout_smt`.
priv struct RegGen {}

///|
impl @gen.Generator for RegGen with fn name(_) {
  "moonreg"
}

///|
let bitflags_spec : @attr.Spec = @attr.Spec::new("reg.bitflags").optional(
  "repr",
  Str,
)

///|
let block_spec : @attr.Spec = @attr.Spec::new("reg.block").required("size", Str)

///|
let reg_spec : @attr.Spec = @attr.Spec::new("reg.reg")
  .required("offset", Str)
  .optional("width", Str)
  .optional("access", Str)

///|
let field_spec : @attr.Spec = @attr.Spec::new("reg.field").required("bits", Str)

///|
let pod_spec : @attr.Spec = @attr.Spec::new("reg.pod")

///|
fn parse_attr_int(raw : String) -> Int64 raise @spec.Refused {
  let t = raw.trim().to_owned()
  if t.is_empty() {
    raise @spec.Refused::SmtRejected("empty integer attribute value")
  }
  let (base, digits) : (Int64, StringView) = if t.has_prefix("0x") ||
    t.has_prefix("0X") {
    (16L, t[2:])
  } else {
    (10L, t[:])
  }
  let mut acc : Int64 = 0L
  let mut count = 0
  for ch in digits {
    if ch == '_' {
      continue
    }
    let d : Int64 = if ch >= '0' && ch <= '9' {
      (ch.to_int() - '0'.to_int()).to_int64()
    } else if base == 16L && ch >= 'a' && ch <= 'f' {
      (10 + ch.to_int() - 'a'.to_int()).to_int64()
    } else if base == 16L && ch >= 'A' && ch <= 'F' {
      (10 + ch.to_int() - 'A'.to_int()).to_int64()
    } else {
      raise @spec.Refused::SmtRejected("invalid integer: \{t}")
    }
    acc = acc * base + d
    count = count + 1
  }
  if count == 0 {
    raise @spec.Refused::SmtRejected("invalid integer: \{t}")
  }
  acc
}

///|
fn parse_bit_range(spec : String) -> (Int32, Int32) raise @spec.Refused {
  let t = spec.trim().to_owned()
  let parts : Array[StringView] = t.split("..=").collect()
  if parts.length() == 2 {
    let hi = parse_attr_int(parts[0].to_owned()).to_int()
    let lo = parse_attr_int(parts[1].to_owned()).to_int()
    if lo < 0 || hi < lo {
      raise @spec.Refused::SmtRejected("invalid bit range: \{t}")
    }
    (lo, hi - lo + 1)
  } else {
    let bit = parse_attr_int(t).to_int()
    if bit < 0 {
      raise @spec.Refused::SmtRejected("invalid bit index: \{t}")
    }
    (bit, 1)
  }
}

///|
fn width_bytes(width : String) -> Int64 raise @spec.Refused {
  match width {
    "u8" | "1" => 1L
    "u16" | "2" => 2L
    "u32" | "4" => 4L
    "u64" | "8" => 8L
    _ =>
      raise @spec.Refused::SmtRejected("unsupported register width: \{width}")
  }
}

///|
fn access_type(access : String) -> String raise @spec.Refused {
  match access {
    "ro" | "ReadOnly" => "@spec.ReadOnly"
    "wo" | "WriteOnly" => "@spec.WriteOnly"
    "rw" | "ReadWrite" => "@spec.ReadWrite"
    "w1c" | "Write1ToClear" => "@spec.Write1ToClear"
    "w1s" | "Write1ToSet" => "@spec.Write1ToSet"
    "rc" | "ReadToClear" => "@spec.ReadToClear"
    _ =>
      raise @spec.Refused::SmtRejected("unsupported register access: \{access}")
  }
}

///|
fn width_value_type(bytes : Int64) -> String {
  match bytes {
    1L => "Byte"
    2L => "UInt16"
    4L => "UInt32"
    _ => "UInt64"
  }
}

///|
fn validate_block_layout(
  name : String,
  slots : Array[(String, Int64, Int64)],
  region_size : Int64,
) -> Unit raise @spec.Refused {
  if region_size <= 0L {
    raise @spec.Refused::SmtRejected(
      "block \{name}: size must be positive, got \{region_size}",
    )
  }
  for slot in slots {
    let (_, off, bw) = slot
    if off < 0L || off + bw > region_size {
      raise @spec.Refused::OutOfBounds(
        offset=off.reinterpret_as_uint64(),
        width=bw.to_int(),
        size=region_size.reinterpret_as_uint64(),
      )
    }
    if off % bw != 0L {
      raise @spec.Refused::Unaligned(
        offset=off.reinterpret_as_uint64(),
        align=bw.to_int(),
      )
    }
  }
  for i = 0; i < slots.length(); i = i + 1 {
    let (ni, oi, wi) = slots[i]
    for j = i + 1; j < slots.length(); j = j + 1 {
      let (nj, oj, wj) = slots[j]
      if oi < oj + wj && oj < oi + wi {
        raise @spec.Refused::Overlap(
          "block \{name}: registers \{ni} and \{nj} overlap",
        )
      }
    }
  }
  let ok = @spec.verify_layout_smt(slots[:], region_size)
  if !ok {
    raise @spec.Refused::SmtRejected("block \{name}: SMT layout check failed")
  }
}

///|
fn emit_block(
  name : String,
  fields : Array[@gen.Field],
  region_size : Int64,
  items : Array[@quote.Code],
) -> Unit raise {
  let slots : Array[(String, Int64, Int64)] = []
  let specs : Array[(String, Int64, Int64, String)] = []
  let bitfields : Array[(String, Int32, Int32)] = []
  for field in fields {
    match @attr.find(field.attrs, "reg.reg") {
      None => ()
      Some(attr) => {
        let args = reg_spec.bind(attr)
        let off = parse_attr_int(args.str("offset").unwrap_or(""))
        let bw = width_bytes(args.str("width").unwrap_or("u32"))
        let acc = access_type(args.str("access").unwrap_or("rw"))
        slots.push((field.name, off, bw))
        specs.push((field.name, off, bw, acc))
      }
    }
    match @attr.find(field.attrs, "reg.field") {
      None => ()
      Some(attr) => {
        let args = field_spec.bind(attr)
        let (bit_off, bit_w) = parse_bit_range(args.str("bits").unwrap_or(""))
        bitfields.push((field.name, bit_off, bit_w))
      }
    }
  }
  validate_block_layout(name, slots, region_size)
  if bitfields.length() > 0 {
    let ok = @spec.verify_fields_smt(bitfields[:], word_bits=32)
    if !ok {
      raise @spec.Refused::Overlap("block \{name}: overlapping bitfields")
    }
  }
  let region_fn = @quote.items(
    "pub fn \{name}::region(base : UInt64) -> @spec.BoundedRegion { @spec.BoundedRegion::new(base, \{region_size}UL) }",
  ).render()
  items.push(region_fn)
  for sp in specs {
    let (fname, off, bw, acc) = sp
    let val_ty = width_value_type(bw)
    let reg_fn = @quote.items(
      "pub fn \{name}::\{fname}(region : @spec.BoundedRegion) -> @spec.Reg[\{acc}, \{val_ty}] { @spec.Reg::at(region.require_offset(\{off}UL, \{bw})) }",
    ).render()
    items.push(reg_fn)
  }
  for bf in bitfields {
    let (bf_name, bit_off, bit_w) = bf
    let bf_fn = @quote.items(
      "pub fn \{name}::field_\{bf_name}() -> @spec.Field { @spec.Field::new(\{bit_off}, \{bit_w}) }",
    ).render()
    items.push(bf_fn)
  }
}

///|
impl @gen.Generator for RegGen with fn generate(_self, decls) {
  let items : Array[@quote.Code] = []
  for decl in decls {
    match decl {
      Struct(name~, fields~, attrs~, ..) => {
        match @attr.find(attrs, "reg.block") {
          Some(attr) => {
            let args = block_spec.bind(attr)
            let size = parse_attr_int(args.str("size").unwrap_or(""))
            emit_block(name, fields, size, items)
          }
          None => ()
        }
        match @attr.find(attrs, "reg.bitflags") {
          Some(attr) => {
            let args = bitflags_spec.bind(attr)
            emit_bitflags(name, args.str("repr").unwrap_or("u32"), items)
          }
          None => ()
        }
        match @attr.find(attrs, "reg.pod") {
          Some(attr) => {
            let _ = pod_spec.bind(attr)
            emit_pod(name, fields, items)
          }
          None => ()
        }
      }
      _ => ()
    }
  }
  @quote.join(items)
}

///|
/// Return the `moonast` generator implementing `#reg.block`, `#reg.reg`,
/// `#reg.field`, `#reg.bitflags`, and `#reg.pod`.
pub fn generator() -> &@gen.Generator {
  RegGen::{ }
}

///|
/// Parse MoonBit `source`, validate every `#reg.block` register layout and
/// `#reg.field` bit range against bounds, alignment, overlap, and SMT checks,
/// and emit generated MoonBit declarations.
pub fn compile_source(
  source : String,
  filename~ : String = "regs.mbt",
) -> String raise {
  @gen.render(generator(), [(filename, source)])
}
