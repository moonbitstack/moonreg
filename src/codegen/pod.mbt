// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn pod_field_size(ty : String) -> Int32 raise @spec.Refused {
  match ty {
    "Byte" => 1
    "UInt16" => 2
    "UInt32" | "Int32" | "Int" | "UInt" | "Float" => 4
    "UInt64" | "Int64" | "Double" => 8
    _ =>
      raise @spec.Refused::SmtRejected("unsupported #reg.pod field type: \{ty}")
  }
}

///|
fn emit_pod(
  name : String,
  fields : Array[@gen.Field],
  items : Array[@quote.Code],
) -> Unit raise {
  let mut offset = 0
  let mut max_align = 1
  let enc = StringBuilder()
  let dec = StringBuilder()
  let ctor = StringBuilder()
  for i = 0; i < fields.length(); i = i + 1 {
    let f = fields[i]
    let sz = pod_field_size(f.ty)
    if sz > max_align {
      max_align = sz
    }
    let cur = offset
    offset = offset + sz
    match f.ty {
      "Byte" => {
        enc.write_string(
          "  buf.put_u8(base + \{cur}, self.\{f.name}.to_int())\n",
        )
        dec.write_string(
          "  let f_\{i} = (view.get_u16_le(index, field_off=\{cur}) & 0xFF).to_byte()\n",
        )
      }
      "UInt16" => {
        enc.write_string(
          "  buf.put_u16(base + \{cur}, self.\{f.name}.to_int())\n",
        )
        dec.write_string(
          "  let f_\{i} = view.get_u16_le(index, field_off=\{cur}).to_uint16()\n",
        )
      }
      "UInt32" | "UInt" => {
        enc.write_string("  buf.put_u32(base + \{cur}, self.\{f.name})\n")
        dec.write_string(
          "  let f_\{i} = view.get_u32_le(index, field_off=\{cur})\n",
        )
      }
      "Int32" | "Int" => {
        enc.write_string("  buf.put_i32(base + \{cur}, self.\{f.name})\n")
        dec.write_string(
          "  let f_\{i} = view.get_i32_le(index, field_off=\{cur})\n",
        )
      }
      "UInt64" => {
        enc.write_string("  buf.put_u64(base + \{cur}, self.\{f.name})\n")
        dec.write_string(
          "  let f_\{i} = view.get_u64_le(index, field_off=\{cur})\n",
        )
      }
      "Int64" => {
        enc.write_string("  buf.put_i64(base + \{cur}, self.\{f.name})\n")
        dec.write_string(
          "  let f_\{i} = view.get_u64_le(index, field_off=\{cur}).reinterpret_as_int64()\n",
        )
      }
      "Float" => {
        enc.write_string("  buf.put_f32(base + \{cur}, self.\{f.name})\n")
        dec.write_string(
          "  let f_\{i} = view.get_f32_le(index, field_off=\{cur})\n",
        )
      }
      _ => {
        enc.write_string("  buf.put_f64(base + \{cur}, self.\{f.name})\n")
        dec.write_string(
          "  let f_\{i} = view.get_f64_le(index, field_off=\{cur})\n",
        )
      }
    }
    ctor.write_string("    \{f.name}: f_\{i},\n")
  }
  items.push(
    @quote.items(
      "pub fn \{name}::layout() -> @pod.PodLayout { @pod.PodLayout::new(\{offset}, align=\{max_align}) }",
    ).render(),
  )
  items.push(
    @quote.items(
      "pub fn \{name}::field_count() -> Int32 { \{fields.length()} }",
    ).render(),
  )
  let impl_src = "pub impl @pod.Pod for \{name} with fn byte_size(_self) { \{offset} }\n" +
    "pub impl @pod.Pod for \{name} with fn encode_le(self, buf, base) {\n" +
    enc.to_string() +
    "}\n" +
    "pub fn \{name}::decode_le(view : @pod.PodView, index : Int32) -> \{name} raise @slice.Refused {\n" +
    dec.to_string() +
    "  {\n" +
    ctor.to_string() +
    "  }\n" +
    "}"
  items.push(@quote.items(impl_src).render())
}
