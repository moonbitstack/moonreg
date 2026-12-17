///|
/// One named bit field of an SVD register: name, starting bit, and width.
#derive(Eq, @debug.Debug)
pub(all) struct SvdField {
  name : String
  bit_offset : Int32
  bit_width : Int32
}

///|
/// One SVD register: name, byte offset from its peripheral base, access string,
/// and its fields.
#derive(Eq, @debug.Debug)
pub(all) struct SvdRegister {
  name : String
  offset : UInt64
  access : String
  fields : Array[SvdField]
}

///|
/// One SVD peripheral: name, base address, and registers.
#derive(Eq, @debug.Debug)
pub(all) struct SvdPeripheral {
  name : String
  base_address : UInt64
  registers : Array[SvdRegister]
}

///|
/// Parsed CMSIS-SVD device: name and peripherals.
#derive(Eq, @debug.Debug)
pub(all) struct SvdDevice {
  name : String
  peripherals : Array[SvdPeripheral]
}

///|
fn parse_uint(s : String) -> UInt64 {
  let t = s.trim().to_owned()
  if t.has_prefix("0x") || t.has_prefix("0X") {
    let mut acc : UInt64 = 0UL
    for ch in t[2:] {
      let d = if ch >= '0' && ch <= '9' {
        ch.to_int() - '0'.to_int()
      } else if ch >= 'a' && ch <= 'f' {
        10 + (ch.to_int() - 'a'.to_int())
      } else if ch >= 'A' && ch <= 'F' {
        10 + (ch.to_int() - 'A'.to_int())
      } else {
        0
      }
      acc = (acc << 4) + d.to_uint64()
    }
    acc
  } else {
    let mut acc : UInt64 = 0UL
    for ch in t {
      if ch >= '0' && ch <= '9' {
        acc = acc * 10UL + (ch.to_int() - '0'.to_int()).to_uint64()
      }
    }
    acc
  }
}

///|
fn first_child_text(sel : @moonxml.Selection, tag : String) -> String? {
  let found = sel.by_tag(tag)
  if found.length() > 0 {
    Some(found.first().text().trim().to_owned())
  } else {
    None
  }
}

///|
/// Parse CMSIS-SVD XML text into an `SvdDevice`, reading peripherals,
/// registers, access kinds, and bit fields. Malformed XML raises
/// `Refused::SvdParse`.
pub fn parse_svd(xml_src : String) -> SvdDevice raise @spec.Refused {
  let doc = @xml.loads(xml_src) catch {
    e => raise @spec.Refused::SvdParse(Show::to_string(e))
  }
  let name_sel = doc.by_tag("name")
  let dev_name = if name_sel.length() > 0 {
    name_sel.first().text().trim().to_owned()
  } else {
    "Device"
  }
  let peripherals : Array[SvdPeripheral] = []
  let p_sel = doc.by_tag("peripheral")
  for pi = 0; pi < p_sel.length(); pi = pi + 1 {
    let p_el = p_sel.eq(pi)
    let p_name = first_child_text(p_el, "name").unwrap_or("PERIPH")
    let base = match first_child_text(p_el, "baseAddress") {
      Some(s) => parse_uint(s)
      None => 0UL
    }
    let regs : Array[SvdRegister] = []
    let r_sel = p_el.by_tag("register")
    for ri = 0; ri < r_sel.length(); ri = ri + 1 {
      let r_el = r_sel.eq(ri)
      let r_name = first_child_text(r_el, "name").unwrap_or("REG")
      let off = match first_child_text(r_el, "addressOffset") {
        Some(s) => parse_uint(s)
        None => 0UL
      }
      let access = first_child_text(r_el, "access").unwrap_or("read-write")
      let fields : Array[SvdField] = []
      let f_sel = r_el.by_tag("field")
      for fi = 0; fi < f_sel.length(); fi = fi + 1 {
        let f_el = f_sel.eq(fi)
        let f_name = first_child_text(f_el, "name").unwrap_or("FIELD")
        let bit_off = match first_child_text(f_el, "bitOffset") {
          Some(s) => parse_uint(s).to_int()
          None => 0
        }
        let bit_w = match first_child_text(f_el, "bitWidth") {
          Some(s) => parse_uint(s).to_int()
          None => 1
        }
        fields.push({ name: f_name, bit_offset: bit_off, bit_width: bit_w, })
      }
      regs.push({ name: r_name, offset: off, access, fields, })
    }
    peripherals.push({ name: p_name, base_address: base, registers: regs, })
  }
  { name: dev_name, peripherals, }
}

///|
/// Generate MoonBit Peripheral Access Crate source from an `SvdDevice`: a
/// `pub let` base address per peripheral, a typed `Reg` constructor per
/// register, and a `Field` binding per bit field.
pub fn generate_pac(dev : SvdDevice) -> String {
  let sb = StringBuilder()
  sb.write_string("// Generated PAC for \{dev.name} by moonreg\n\n")
  for p in dev.peripherals {
    sb.write_string(
      "///|\npub let \{p.name}_BASE : UInt64 = \{p.base_address}UL\n\n",
    )
    for r in p.registers {
      let ty = match r.access {
        "read-only" => "ReadOnly"
        "write-only" => "WriteOnly"
        _ => "ReadWrite"
      }
      let addr = p.base_address + r.offset
      sb.write_string(
        "///|\npub fn \{p.name}_\{r.name}() -> @spec.Reg[@spec.\{ty}] {\n  @spec.Reg::at(\{addr}UL)\n}\n\n",
      )
      for f in r.fields {
        sb.write_string(
          "///|\npub let \{p.name}_\{r.name}_\{f.name} : @spec.Field = @spec.Field::new(\{f.bit_offset}, \{f.bit_width})\n\n",
        )
      }
    }
  }
  sb.to_string()
}

///|
/// Command-line specification for `svdgen`: one required positional input path
/// naming the `.svd` file to read.
pub fn svdgen_cli_spec() -> @mooncli.Spec {
  @mooncli.Spec::of(
    "svdgen",
    version="0.0.1",
    about="Generate MoonBit Peripheral Access Crates (PAC) from CMSIS-SVD files.",
    positionals=[
      @mooncli.ArgSpec::of(
        "input",
        about="Path to .svd XML file",
        required=true,
      ),
    ],
  )
}
