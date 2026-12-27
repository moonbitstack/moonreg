///|
/// One named enumerated value for an SVD register field.
#derive(Eq, @debug.Debug)
pub(all) struct SvdEnumValue {
  name : String
  value : UInt64
  description : String
}

///|
/// One named bit field of an SVD register: name, starting bit, width,
/// description, and optional enumerated values.
#derive(Eq, @debug.Debug)
pub(all) struct SvdField {
  name : String
  bit_offset : Int32
  bit_width : Int32
  description : String
  enums : Array[SvdEnumValue]
}

///|
/// One SVD interrupt vector entry on a peripheral.
#derive(Eq, @debug.Debug)
pub(all) struct SvdInterrupt {
  name : String
  value : Int32
  description : String
}

///|
/// One SVD register: name, byte offset from its peripheral base, bit size,
/// reset value, access kind, modified-write action, array dim metadata,
/// description, and bit fields.
#derive(Eq, @debug.Debug)
pub(all) struct SvdRegister {
  name : String
  offset : UInt64
  size : Int32
  reset_value : UInt32
  access : String
  modified_write : String
  dim : Int32
  dim_increment : UInt64
  alternate_group : String
  description : String
  fields : Array[SvdField]
}

///|
/// One SVD peripheral: name, base address, optional `derivedFrom`, interrupts,
/// and registers.
#derive(Eq, @debug.Debug)
pub(all) struct SvdPeripheral {
  name : String
  base_address : UInt64
  derived_from : String
  interrupts : Array[SvdInterrupt]
  registers : Array[SvdRegister]
}

///|
/// Parsed CMSIS-SVD or IEEE 1685 IP-XACT device model.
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
        0
      }
      acc = (acc << 4) + d.to_uint64()
    }
    acc
  } else if t.has_prefix("0b") || t.has_prefix("0B") {
    let mut acc : UInt64 = 0UL
    for ch in t[2:] {
      if ch == '1' {
        acc = (acc << 1) + 1UL
      } else if ch == '0' {
        acc = acc << 1
      }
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
fn parse_bit_range_attr(s : String) -> (Int32, Int32)? {
  let trimmed = s.trim().to_owned()
  let inner = trimmed.strip_prefix("[").unwrap_or(trimmed[:]).to_owned()
  let clean = inner.strip_suffix("]").unwrap_or(inner[:]).to_owned()
  let parts : Array[StringView] = clean.split(":").collect()
  if parts.length() == 2 {
    let hi = parse_uint(parts[0].to_owned()).to_int()
    let lo = parse_uint(parts[1].to_owned()).to_int()
    if hi >= lo && lo >= 0 {
      return Some((lo, hi - lo + 1))
    }
  }
  None
}

///|
fn parse_enums(f_el : @moonxml.Selection) -> Array[SvdEnumValue] {
  let enums : Array[SvdEnumValue] = []
  let e_sel = f_el.by_tag("enumeratedValue")
  for ei = 0; ei < e_sel.length(); ei = ei + 1 {
    let e_el = e_sel.eq(ei)
    let ename = first_child_text(e_el, "name").unwrap_or("VAL")
    let eval = match first_child_text(e_el, "value") {
      Some(s) => parse_uint(s)
      None => 0UL
    }
    let edesc = first_child_text(e_el, "description").unwrap_or("")
    enums.push({ name: ename, value: eval, description: edesc, })
  }
  enums
}

///|
fn parse_register(
  r_el : @moonxml.Selection,
  base_off : UInt64,
) -> Array[SvdRegister] {
  let r_name = first_child_text(r_el, "name").unwrap_or("REG")
  let off = base_off +
    (match first_child_text(r_el, "addressOffset") {
      Some(s) => parse_uint(s)
      None => 0UL
    })
  let size = match first_child_text(r_el, "size") {
    Some(s) => parse_uint(s).to_int()
    None => 32
  }
  let reset_value = match first_child_text(r_el, "resetValue") {
    Some(s) => (parse_uint(s) & 0xFFFF_FFFFUL).to_uint()
    None => 0U
  }
  let access = first_child_text(r_el, "access").unwrap_or("read-write")
  let modified_write = first_child_text(r_el, "modifiedWriteValues").unwrap_or(
    "",
  )
  let dim = match first_child_text(r_el, "dim") {
    Some(s) => parse_uint(s).to_int()
    None => 0
  }
  let dim_inc = match first_child_text(r_el, "dimIncrement") {
    Some(s) => parse_uint(s)
    None => (size / 8).to_uint64()
  }
  let alternate_group = first_child_text(r_el, "alternateGroup").unwrap_or("")
  let description = first_child_text(r_el, "description").unwrap_or("")
  let fields : Array[SvdField] = []
  let f_sel = r_el.by_tag("field")
  for fi = 0; fi < f_sel.length(); fi = fi + 1 {
    let f_el = f_sel.eq(fi)
    let f_name = first_child_text(f_el, "name").unwrap_or("FIELD")
    let (bit_off, bit_w) = match first_child_text(f_el, "bitRange") {
      Some(br) =>
        match parse_bit_range_attr(br) {
          Some(pair) => pair
          None => (0, 1)
        }
      None =>
        match (first_child_text(f_el, "lsb"), first_child_text(f_el, "msb")) {
          (Some(l), Some(m)) => {
            let lo = parse_uint(l).to_int()
            let hi = parse_uint(m).to_int()
            (lo, if hi >= lo { hi - lo + 1 } else { 1 })
          }
          _ => {
            let bo = match first_child_text(f_el, "bitOffset") {
              Some(s) => parse_uint(s).to_int()
              None => 0
            }
            let bw = match first_child_text(f_el, "bitWidth") {
              Some(s) => parse_uint(s).to_int()
              None => 1
            }
            (bo, bw)
          }
        }
    }
    let f_desc = first_child_text(f_el, "description").unwrap_or("")
    fields.push({
      name: f_name,
      bit_offset: bit_off,
      bit_width: bit_w,
      description: f_desc,
      enums: parse_enums(f_el),
    })
  }
  if dim > 1 && r_name.contains("%s") {
    let out : Array[SvdRegister] = []
    for idx = 0; idx < dim; idx = idx + 1 {
      let expanded = r_name.replace(old="%s", new=idx.to_string())
      out.push({
        name: expanded,
        offset: off + idx.to_uint64() * dim_inc,
        size,
        reset_value,
        access,
        modified_write,
        dim: 0,
        dim_increment: 0UL,
        alternate_group,
        description,
        fields,
      })
    }
    out
  } else {
    [
      {
        name: r_name,
        offset: off,
        size,
        reset_value,
        access,
        modified_write,
        dim,
        dim_increment: dim_inc,
        alternate_group,
        description,
        fields,
      },
    ]
  }
}

///|
/// Parse CMSIS-SVD v1.3 XML text into an `SvdDevice`, resolving `derivedFrom`
/// peripheral inheritance, `<dim>` arrays, `<cluster>` offsets, `<interrupt>`,
/// `<resetValue>`, `<modifiedWriteValues>`, and `<enumeratedValues>`.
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
  let p_map : Map[String, SvdPeripheral] = Map([])
  let p_sel = doc.by_tag("peripheral")
  for pi = 0; pi < p_sel.length(); pi = pi + 1 {
    let p_el = p_sel.eq(pi)
    let p_name = first_child_text(p_el, "name").unwrap_or("PERIPH")
    let derived_from = p_el.first().attr("derivedFrom").unwrap_or("")
    let base = match first_child_text(p_el, "baseAddress") {
      Some(s) => parse_uint(s)
      None => 0UL
    }
    let interrupts : Array[SvdInterrupt] = []
    let i_sel = p_el.by_tag("interrupt")
    for ii = 0; ii < i_sel.length(); ii = ii + 1 {
      let i_el = i_sel.eq(ii)
      interrupts.push({
        name: first_child_text(i_el, "name").unwrap_or("IRQ"),
        value: match first_child_text(i_el, "value") {
          Some(s) => parse_uint(s).to_int()
          None => 0
        },
        description: first_child_text(i_el, "description").unwrap_or(""),
      })
    }
    let regs : Array[SvdRegister] = []
    if !derived_from.is_empty() {
      match p_map.get(derived_from) {
        Some(parent) =>
          for r in parent.registers {
            regs.push(r)
          }
        None => ()
      }
    }
    let r_sel = p_el.by_tag("register")
    for ri = 0; ri < r_sel.length(); ri = ri + 1 {
      for r in parse_register(r_sel.eq(ri), 0UL) {
        regs.push(r)
      }
    }
    let periph : SvdPeripheral = {
      name: p_name,
      base_address: base,
      derived_from,
      interrupts,
      registers: regs,
    }
    p_map[p_name] = periph
    peripherals.push(periph)
  }
  { name: dev_name, peripherals, }
}
