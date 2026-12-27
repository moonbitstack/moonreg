///|
/// Parse an IEEE 1685 IP-XACT XML memory map into the shared `SvdDevice` model.
/// Accepts both `ipxact:` and `spirit:` namespace-prefixed element names.
pub fn parse_ipxact(xml_src : String) -> SvdDevice raise @spec.Refused {
  let clean = xml_src
    .replace_all(old="ipxact:", new="")
    .replace_all(old="spirit:", new="")
  let doc = @xml.loads(clean) catch {
    e => raise @spec.Refused::SvdParse(Show::to_string(e))
  }
  let dev_name = first_child_text(doc.by_tag("component"), "name").unwrap_or(
    first_child_text(doc.by_tag("memoryMap"), "name").unwrap_or("IPXACT"),
  )
  let peripherals : Array[SvdPeripheral] = []
  let blocks = doc.by_tag("addressBlock")
  for bi = 0; bi < blocks.length(); bi = bi + 1 {
    let b_el = blocks.eq(bi)
    let p_name = first_child_text(b_el, "name").unwrap_or("BLOCK")
    let base = match first_child_text(b_el, "baseAddress") {
      Some(s) => parse_uint(s)
      None => 0UL
    }
    let regs : Array[SvdRegister] = []
    let r_sel = b_el.by_tag("register")
    for ri = 0; ri < r_sel.length(); ri = ri + 1 {
      let r_el = r_sel.eq(ri)
      let r_name = first_child_text(r_el, "name").unwrap_or("REG")
      let off = match first_child_text(r_el, "addressOffset") {
        Some(s) => parse_uint(s)
        None => 0UL
      }
      let size = match first_child_text(r_el, "size") {
        Some(s) => parse_uint(s).to_int()
        None => 32
      }
      let access = first_child_text(r_el, "access").unwrap_or("read-write")
      let reset_value = match first_child_text(r_el, "value") {
        Some(s) => (parse_uint(s) & 0xFFFF_FFFFUL).to_uint()
        None => 0U
      }
      let fields : Array[SvdField] = []
      let f_sel = r_el.by_tag("field")
      for fi = 0; fi < f_sel.length(); fi = fi + 1 {
        let f_el = f_sel.eq(fi)
        fields.push({
          name: first_child_text(f_el, "name").unwrap_or("FIELD"),
          bit_offset: match first_child_text(f_el, "bitOffset") {
            Some(s) => parse_uint(s).to_int()
            None => 0
          },
          bit_width: match first_child_text(f_el, "bitWidth") {
            Some(s) => parse_uint(s).to_int()
            None => 1
          },
          description: first_child_text(f_el, "description").unwrap_or(""),
          enums: [],
        })
      }
      regs.push({
        name: r_name,
        offset: off,
        size,
        reset_value,
        access,
        modified_write: "",
        dim: 0,
        dim_increment: 0UL,
        alternate_group: "",
        description: first_child_text(r_el, "description").unwrap_or(""),
        fields,
      })
    }
    peripherals.push({
      name: p_name,
      base_address: base,
      derived_from: "",
      interrupts: [],
      registers: regs,
    })
  }
  { name: dev_name, peripherals, }
}
