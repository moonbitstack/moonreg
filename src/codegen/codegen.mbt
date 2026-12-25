// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
/// Attribute-driven register block, bitflag, and DMA POD code generator backed
/// by `moonast` and `@spec.verify_layout_smt`.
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
let pod_spec : @attr.Spec = @attr.Spec::new("reg.pod")

///|
fn parse_int64_str(s : String) -> Int64 raise @spec.Refused {
  let t = s.trim().to_owned()
  if t.is_empty() {
    raise @spec.Refused::SmtRejected("empty integer attribute value")
  }
  if t.has_prefix("0x") || t.has_prefix("0X") {
    let mut acc : Int64 = 0L
    let mut digits = 0
    for ch in t[2:] {
      if ch == '_' {
        continue
      }
      let d = if ch >= '0' && ch <= '9' {
        ch.to_int() - '0'.to_int()
      } else if ch >= 'a' && ch <= 'f' {
        10 + (ch.to_int() - 'a'.to_int())
      } else if ch >= 'A' && ch <= 'F' {
        10 + (ch.to_int() - 'A'.to_int())
      } else {
        raise @spec.Refused::SmtRejected("invalid hex integer: \{t}")
      }
      acc = (acc << 4) + d.to_int64()
      digits = digits + 1
    }
    if digits == 0 {
      raise @spec.Refused::SmtRejected("invalid hex integer: \{t}")
    }
    acc
  } else {
    let mut acc : Int64 = 0L
    let mut digits = 0
    for ch in t {
      if ch == '_' {
        continue
      }
      if ch >= '0' && ch <= '9' {
        acc = acc * 10L + (ch.to_int() - '0'.to_int()).to_int64()
        digits = digits + 1
      } else {
        raise @spec.Refused::SmtRejected("invalid decimal integer: \{t}")
      }
    }
    if digits == 0 {
      raise @spec.Refused::SmtRejected("invalid decimal integer: \{t}")
    }
    acc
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
    let (rname, off, bw) = slot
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
    let _ = rname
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
  out : StringBuilder,
) -> Unit raise {
  let slots : Array[(String, Int64, Int64)] = []
  let specs : Array[(String, Int64, Int64, String)] = []
  for field in fields {
    match @attr.find(field.attrs, "reg.reg") {
      None => ()
      Some(attr) => {
        let args = reg_spec.bind(attr)
        let off = parse_int64_str(args.str("offset").unwrap_or(""))
        let bw = width_bytes(args.str("width").unwrap_or("u32"))
        let acc = access_type(args.str("access").unwrap_or("rw"))
        slots.push((field.name, off, bw))
        specs.push((field.name, off, bw, acc))
      }
    }
  }
  validate_block_layout(name, slots, region_size)
  out.write_string("///|\n")
  out.write_string(
    "pub fn \{name}::region(base : UInt64) -> @spec.BoundedRegion {\n",
  )
  out.write_string("  @spec.BoundedRegion::new(base~, size=\{region_size}UL)\n")
  out.write_string("}\n\n")
  for sp in specs {
    let (fname, off, bw, acc) = sp
    let val_ty = width_value_type(bw)
    out.write_string("///|\n")
    out.write_string(
      "pub fn \{name}::\{fname}(region : @spec.BoundedRegion) -> @spec.Reg[\{acc}, \{val_ty}] {\n",
    )
    out.write_string("  @spec.Reg::new(region, offset=\{off}UL)\n")
    out.write_string("}\n\n")
  }
}

///|
fn emit_bitflags(name : String, repr : String, out : StringBuilder) -> Unit {
  let val_ty = match repr {
    "u8" => "Byte"
    "u16" => "UInt16"
    "u64" => "UInt64"
    _ => "UInt32"
  }
  out.write_string("///|\n")
  out.write_string(
    "pub fn \{name}::flags(bits : \{val_ty}) -> @spec.BitFlags {\n",
  )
  out.write_string("  @spec.BitFlags::new(bits.to_uint64())\n")
  out.write_string("}\n\n")
}

///|
fn emit_pod(
  name : String,
  fields : Array[@gen.Field],
  out : StringBuilder,
) -> Unit {
  out.write_string("///|\n")
  out.write_string(
    "pub fn \{name}::field_count() -> Int32 { \{fields.length()} }\n\n",
  )
}

///|
impl @gen.Generator for RegGen with fn generate(_self, decls) {
  let out = StringBuilder()
  out.write_string("// Generated by moonreg/codegen. DO NOT EDIT.\n\n")
  for decl in decls {
    match decl {
      Struct(name~, fields~, attrs~, ..) => {
        match @attr.find(attrs, "reg.block") {
          Some(attr) => {
            let args = block_spec.bind(attr)
            let size = parse_int64_str(args.str("size").unwrap_or(""))
            emit_block(name, fields, size, out)
          }
          None => ()
        }
        match @attr.find(attrs, "reg.bitflags") {
          Some(attr) => {
            let args = bitflags_spec.bind(attr)
            emit_bitflags(name, args.str("repr").unwrap_or("u32"), out)
          }
          None => ()
        }
        match @attr.find(attrs, "reg.pod") {
          Some(attr) => {
            let _ = pod_spec.bind(attr)
            emit_pod(name, fields, out)
          }
          None => ()
        }
      }
      _ => ()
    }
  }
  @quote.items(out.to_string()).render()
}

///|
/// Return the `moonast` generator implementing `#reg.block`, `#reg.bitflags`,
/// `#reg.reg`, and `#reg.pod`.
pub fn generator() -> &@gen.Generator {
  RegGen::{ }
}

///|
/// Parse MoonBit `source`, validate every `#reg.block` register layout against
/// bounds, alignment, overlap, and `@spec.verify_layout_smt`, and emit
/// generated MoonBit declarations.
pub fn compile_source(
  source : String,
  filename~ : String = "regs.mbt",
) -> String raise {
  @gen.render(generator(), [(filename, source)])
}
