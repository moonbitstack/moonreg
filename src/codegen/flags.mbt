// Copyright 2026 Leo Cheng
// SPDX-License-Identifier: Apache-2.0

///|
fn emit_bitflags(
  name : String,
  repr : String,
  items : Array[@quote.Code],
) -> Unit raise {
  let val_ty = match repr {
    "u8" => "Byte"
    "u16" => "UInt16"
    "u64" => "UInt64"
    _ => "UInt32"
  }
  let conv = match repr {
    "u8" => "bits.to_int().reinterpret_as_uint()"
    "u16" => "bits.to_uint()"
    "u64" => "(bits & 0xFFFF_FFFFUL).to_uint()"
    _ => "bits"
  }
  items.push(
    @quote.items(
      "pub fn \{name}::flags(bits : \{val_ty}) -> @spec.BitFlags { @spec.BitFlags::of(\{conv}) }",
    ).render(),
  )
}
