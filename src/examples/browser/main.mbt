// A thin foreign-library package that re-exposes moonreg to JavaScript for the
// docs site. Every value shown by the register bench is computed here through
// the published library API; the page only lays out what these functions return.

///|
const BASE : UInt64 = 0x4000_0000UL

///|
const SIZE : UInt64 = 0x40UL

///|
let default_svd : String =
  #|<device>
  #|  <name>REGDEMO</name>
  #|  <peripherals>
  #|    <peripheral>
  #|      <name>UART0</name>
  #|      <baseAddress>0x40000000</baseAddress>
  #|      <registers>
  #|        <register>
  #|          <name>CTRL</name>
  #|          <addressOffset>0x00</addressOffset>
  #|          <access>read-write</access>
  #|          <fields>
  #|            <field><name>EN</name><bitOffset>0</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>MODE</name><bitOffset>4</bitOffset><bitWidth>3</bitWidth></field>
  #|            <field><name>IRQ_EN</name><bitOffset>8</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>PRESCALE</name><bitOffset>16</bitOffset><bitWidth>8</bitWidth></field>
  #|          </fields>
  #|        </register>
  #|        <register>
  #|          <name>STATUS</name>
  #|          <addressOffset>0x04</addressOffset>
  #|          <access>read-only</access>
  #|          <fields>
  #|            <field><name>BUSY</name><bitOffset>0</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>ERR</name><bitOffset>1</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>READY</name><bitOffset>7</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>FIFO</name><bitOffset>8</bitOffset><bitWidth>4</bitWidth></field>
  #|          </fields>
  #|        </register>
  #|        <register>
  #|          <name>DATA</name>
  #|          <addressOffset>0x08</addressOffset>
  #|          <access>write-only</access>
  #|          <fields>
  #|            <field><name>TX</name><bitOffset>0</bitOffset><bitWidth>8</bitWidth></field>
  #|            <field><name>TAG</name><bitOffset>8</bitOffset><bitWidth>4</bitWidth></field>
  #|          </fields>
  #|        </register>
  #|        <register>
  #|          <name>IRQ</name>
  #|          <addressOffset>0x0C</addressOffset>
  #|          <access>read-write</access>
  #|          <fields>
  #|            <field><name>TXC</name><bitOffset>0</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>RXC</name><bitOffset>1</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>ERR</name><bitOffset>2</bitOffset><bitWidth>1</bitWidth></field>
  #|            <field><name>OVF</name><bitOffset>3</bitOffset><bitWidth>1</bitWidth></field>
  #|          </fields>
  #|        </register>
  #|        <register>
  #|          <name>CFG64</name>
  #|          <addressOffset>0x10</addressOffset>
  #|          <access>read-write</access>
  #|          <fields>
  #|            <field><name>DIV</name><bitOffset>0</bitOffset><bitWidth>8</bitWidth></field>
  #|            <field><name>GAIN</name><bitOffset>8</bitOffset><bitWidth>4</bitWidth></field>
  #|            <field><name>THRESH</name><bitOffset>12</bitOffset><bitWidth>12</bitWidth></field>
  #|            <field><name>EN64</name><bitOffset>24</bitOffset><bitWidth>1</bitWidth></field>
  #|          </fields>
  #|        </register>
  #|      </registers>
  #|    </peripheral>
  #|  </peripherals>
  #|</device>

///|
priv suberror DemoError {
  CompileRefused(String)
  HardwareRefused(String)
  BadArgument(String)
}

///|
priv struct Bench {
  bus : @moonreg.SimBus
  device : @moonreg.SvdDevice
  mut status : String
  mut message : String
}

///|
fn fresh_bus() -> @moonreg.SimBus {
  let bus = @moonreg.SimBus::new(BASE, SIZE)
  bus.seed_u32(0x00UL, 0x0000_0010U)
  bus.seed_u32(0x04UL, 0x0000_0080U)
  bus.seed_u32(0x0CUL, 0x0000_0005U)
  bus.seed_u32(0x10UL, 0x0000_0003U)
  bus.seed_u32(0x14UL, 0x0000_00A5U)
  bus.mark_ro(0x04UL)
  bus.mark_w1c(0x0CUL)
  bus
}

///|
fn parse_default_svd() -> @moonreg.SvdDevice {
  @moonreg.parse_svd(default_svd) catch {
    e => abort("moonreg demo SVD is invalid: \{Show::to_string(e)}")
  }
}

///|
fn bus_read_u32(
  bus : @moonreg.SimBus,
  addr : UInt64,
) -> UInt32 raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.read_u32(addr)
}

///|
fn bus_write_u32(
  bus : @moonreg.SimBus,
  addr : UInt64,
  value : UInt32,
) -> Unit raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.write_u32(addr, value)
}

///|
fn bus_read_u64(
  bus : @moonreg.SimBus,
  addr : UInt64,
) -> UInt64 raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.read_u64(addr)
}

///|
fn bus_write_u64(
  bus : @moonreg.SimBus,
  addr : UInt64,
  value : UInt64,
) -> Unit raise @moonreg.Refused {
  let iface : &@moonreg.MmioBus = bus
  iface.write_u64(addr, value)
}

///|
fn capture(body : () -> String raise DemoError) -> String {
  let res : Result[String, DemoError] = Ok(body()) catch { e => Err(e) }
  match res {
    Ok(s) => s
    Err(e) => fail_bench(e)
  }
}

///|
fn new_bench() -> Bench {
  {
    bus: fresh_bus(),
    device: parse_default_svd(),
    status: "ok",
    message: "Bus reset: 64-byte register window at 0x40000000.",
  }
}

///|
let bench : Ref[Bench] = Ref(new_bench())

///|
fn hex_uint(value : UInt64, digits : Int32) -> String {
  let raw = value.to_string(radix=16)
  let sb = StringBuilder()
  for i = raw.length(); i < digits; i = i + 1 {
    sb.write_string("0")
  }
  sb.write_string(raw)
  sb.to_string()
}

///|
fn hex32(value : UInt32) -> String {
  "0x" + hex_uint(value.to_uint64(), 8)
}

///|
fn hex64(value : UInt64) -> String {
  "0x" + hex_uint(value, 16)
}

///|
fn hex_addr(value : UInt64) -> String {
  "0x" + hex_uint(value, 8)
}

///|
fn obj(pairs : Array[(String, Json)]) -> Json {
  Json::object(Map(pairs))
}

///|
fn parse_hex(text : String) -> Result[UInt64, String] {
  let raw = text.trim().to_owned()
  let digits = if raw.has_prefix("0x") || raw.has_prefix("0X") {
    raw[2:].to_owned()
  } else {
    raw
  }
  if digits.length() == 0 || digits.length() > 16 {
    return Err("enter 1 to 16 hexadecimal digits")
  }
  let mut acc : UInt64 = 0UL
  for ch in digits {
    let d = if ch >= '0' && ch <= '9' {
      ch.to_int() - '0'.to_int()
    } else if ch >= 'a' && ch <= 'f' {
      10 + (ch.to_int() - 'a'.to_int())
    } else if ch >= 'A' && ch <= 'F' {
      10 + (ch.to_int() - 'A'.to_int())
    } else {
      return Err("not a hexadecimal digit: '\{ch}'")
    }
    acc = (acc << 4) + d.to_uint64()
  }
  Ok(acc)
}

///|
fn access_semantics(access : String) -> String {
  match access {
    "read-only" => "ro"
    "write-only" => "wo"
    _ => "rw"
  }
}

///|
fn register_semantics(reg : @moonreg.SvdRegister) -> String {
  if reg.name == "IRQ" {
    "w1c"
  } else {
    access_semantics(reg.access)
  }
}

///|
fn register_width(reg : @moonreg.SvdRegister) -> Int32 {
  if reg.name == "CFG64" {
    64
  } else {
    32
  }
}

///|
fn find_register(
  device : @moonreg.SvdDevice,
  name : String,
) -> @moonreg.SvdRegister? {
  if device.peripherals.length() == 0 {
    return None
  }
  for reg in device.peripherals[0].registers {
    if reg.name == name {
      return Some(reg)
    }
  }
  None
}

///|
fn find_field(reg : @moonreg.SvdRegister, name : String) -> @moonreg.SvdField? {
  for field in reg.fields {
    if field.name == name {
      return Some(field)
    }
  }
  None
}

///|
fn peek_u32(bus : @moonreg.SimBus, offset : UInt64) -> UInt32 {
  bus.mem.get(BASE + offset).unwrap_or(0U)
}

///|
fn peek_u64(bus : @moonreg.SimBus, offset : UInt64) -> UInt64 {
  peek_u32(bus, offset).to_uint64() |
  (peek_u32(bus, offset + 4UL).to_uint64() << 32)
}

///|
fn field_json(field : @moonreg.SvdField) -> Json {
  let max_value : UInt32 = if field.bit_width >= 32 {
    0xFFFF_FFFFU
  } else if field.bit_width <= 0 {
    0U
  } else {
    (1U << field.bit_width) - 1U
  }
  obj([
    ("name", Json::string(field.name)),
    ("offset", Json::number(field.bit_offset.to_double())),
    ("width", Json::number(field.bit_width.to_double())),
    ("max", Json::string(hex32(max_value))),
    ("max_dec", Json::number(max_value.to_double())),
  ])
}

///|
fn register_meta_json(reg : @moonreg.SvdRegister) -> Json {
  let fields = Json::array(reg.fields.map(fn(field) { field_json(field) }))
  let sem = register_semantics(reg)
  obj([
    ("name", Json::string(reg.name)),
    ("offset", Json::string("0x" + hex_uint(reg.offset, 2))),
    ("offset_dec", Json::number(reg.offset.to_int().to_double())),
    ("address", Json::string(hex_addr(BASE + reg.offset))),
    ("access", Json::string(reg.access)),
    ("semantics", Json::string(sem)),
    ("width", Json::number(register_width(reg).to_double())),
    ("fields", fields),
  ])
}

///|
fn register_state_json(
  reg : @moonreg.SvdRegister,
  bus : @moonreg.SimBus,
) -> Json {
  let sem = register_semantics(reg)
  let width = register_width(reg)
  let value = if sem == "wo" {
    Json::null()
  } else if width == 64 {
    Json::string(hex64(peek_u64(bus, reg.offset)))
  } else {
    Json::string(hex32(peek_u32(bus, reg.offset)))
  }
  let bits : Json = if sem == "wo" {
    Json::null()
  } else if width == 64 {
    let lo = @moonreg.BitFlags::of(peek_u32(bus, reg.offset))
    let hi = @moonreg.BitFlags::of(peek_u32(bus, reg.offset + 4UL))
    let arr : Array[Json] = []
    for i = 0; i < 32; i = i + 1 {
      arr.push(Json::boolean(lo[i]))
    }
    for i = 0; i < 32; i = i + 1 {
      arr.push(Json::boolean(hi[i]))
    }
    Json::array(arr)
  } else {
    let flags = @moonreg.BitFlags::of(peek_u32(bus, reg.offset))
    let arr : Array[Json] = []
    for i = 0; i < 32; i = i + 1 {
      arr.push(Json::boolean(flags[i]))
    }
    Json::array(arr)
  }
  obj([
    ("name", Json::string(reg.name)),
    ("value", value),
    ("bits", bits),
    ("readable", Json::boolean(sem != "wo")),
    ("writable", Json::boolean(sem != "ro")),
  ])
}

///|
fn trace_json(bus : @moonreg.SimBus, limit : Int32) -> Json {
  let trace = bus.trace
  let start = if trace.length() > limit { trace.length() - limit } else { 0 }
  let entries : Array[Json] = []
  for i = start; i < trace.length(); i = i + 1 {
    let entry = trace[i]
    let op = match entry.op {
      Read => "read"
      Write => "write"
    }
    entries.push(
      obj([
        ("op", Json::string(op)),
        ("addr", Json::string(hex_addr(entry.addr))),
        ("width", Json::number(entry.width.to_double())),
        ("value", Json::string(hex_uint(entry.value, entry.width * 2))),
      ]),
    )
  }
  Json::array(entries)
}

///|
fn snapshot_json() -> String {
  let state = bench.val
  let device = state.device
  let peripheral_name = if device.peripherals.length() > 0 {
    device.peripherals[0].name
  } else {
    ""
  }
  let regs = if device.peripherals.length() > 0 {
    Json::array(
      device.peripherals[0].registers.map(fn(reg) {
        register_state_json(reg, state.bus)
      }),
    )
  } else {
    Json::array([])
  }
  obj([
    ("device", Json::string(device.name)),
    ("peripheral", Json::string(peripheral_name)),
    ("base", Json::string(hex_addr(BASE))),
    ("size", Json::number(SIZE.to_int().to_double())),
    ("registers", regs),
    ("trace", trace_json(state.bus, 48)),
    ("trace_count", Json::number(state.bus.trace.length().to_double())),
    ("status", Json::string(state.status)),
    ("message", Json::string(state.message)),
  ]).stringify()
}

///|
fn settle(status : String, message : String) -> String {
  bench.val.status = status
  bench.val.message = message
  snapshot_json()
}

///|
fn fail_bench(err : DemoError) -> String {
  match err {
    CompileRefused(message) => settle("compile", message)
    HardwareRefused(message) => settle("refused", message)
    BadArgument(message) => settle("error", message)
  }
}

///|
fn require_register(name : String) -> @moonreg.SvdRegister raise DemoError {
  match find_register(bench.val.device, name) {
    Some(reg) => reg
    None => raise DemoError::BadArgument("unknown register: " + name)
  }
}

///|
fn read_checked(
  bus : @moonreg.SimBus,
  addr : UInt64,
  sem : String,
) -> UInt32 raise DemoError {
  match sem {
    "rw" => {
      let reg : @moonreg.Reg[@moonreg.ReadWrite] = @moonreg.Reg::at(addr)
      let res : Result[UInt32, @moonreg.Refused] = Ok(reg.read(bus)) catch {
        e => Err(e)
      }
      match res {
        Ok(v) => v
        Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
      }
    }
    "ro" => {
      let reg : @moonreg.Reg[@moonreg.ReadOnly] = @moonreg.Reg::at(addr)
      let res : Result[UInt32, @moonreg.Refused] = Ok(reg.read(bus)) catch {
        e => Err(e)
      }
      match res {
        Ok(v) => v
        Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
      }
    }
    "w1c" => {
      let reg : @moonreg.Reg[@moonreg.Write1ToClear] = @moonreg.Reg::at(addr)
      let res : Result[UInt32, @moonreg.Refused] = Ok(reg.read(bus)) catch {
        e => Err(e)
      }
      match res {
        Ok(v) => v
        Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
      }
    }
    _ =>
      raise DemoError::CompileRefused(
        "Reg[WriteOnly] has no read method: the access marker only implements CanWrite, so r.read(bus) does not type-check.",
      )
  }
}

///|
fn write_checked(
  bus : @moonreg.SimBus,
  addr : UInt64,
  sem : String,
  value : UInt32,
) -> Unit raise DemoError {
  match sem {
    "rw" => {
      let reg : @moonreg.Reg[@moonreg.ReadWrite] = @moonreg.Reg::at(addr)
      let res : Result[Unit, @moonreg.Refused] = Ok(reg.write(bus, value)) catch {
        e => Err(e)
      }
      match res {
        Ok(_) => ()
        Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
      }
    }
    "wo" => {
      let reg : @moonreg.Reg[@moonreg.WriteOnly] = @moonreg.Reg::at(addr)
      let res : Result[Unit, @moonreg.Refused] = Ok(reg.write(bus, value)) catch {
        e => Err(e)
      }
      match res {
        Ok(_) => ()
        Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
      }
    }
    "w1c" => {
      let reg : @moonreg.Reg[@moonreg.Write1ToClear] = @moonreg.Reg::at(addr)
      let res : Result[Unit, @moonreg.Refused] = Ok(reg.clear_bits(bus, value)) catch {
        e => Err(e)
      }
      match res {
        Ok(_) => ()
        Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
      }
    }
    _ =>
      raise DemoError::CompileRefused(
        "Reg[ReadOnly] has no write method: the phantom access marker only implements CanRead, so a write is rejected at compile time before any bus op exists.",
      )
  }
}

///|
fn describe_json() -> String {
  let device = bench.val.device
  let periph = if device.peripherals.length() > 0 {
    let p = device.peripherals[0]
    obj([
      ("name", Json::string(p.name)),
      ("base", Json::string("0x" + hex_uint(p.base_address, 8))),
      (
        "registers",
        Json::array(p.registers.map(fn(reg) { register_meta_json(reg) })),
      ),
    ])
  } else {
    Json::null()
  }
  obj([
    ("device", Json::string(device.name)),
    ("base", Json::string(hex_addr(BASE))),
    ("size", Json::number(SIZE.to_int().to_double())),
    ("peripheral", periph),
    ("pac", Json::string(@moonreg.generate_pac(device))),
  ]).stringify()
}

///|
fn reset_state() -> String {
  bench.val = new_bench()
  snapshot_json()
}

///|
fn op_read(name : String) -> String {
  capture(fn() raise DemoError {
    let reg = require_register(name)
    let sem = register_semantics(reg)
    let addr = BASE + reg.offset
    let width = register_width(reg)
    if width == 64 {
      let bus = bench.val.bus
      let res : Result[UInt64, @moonreg.Refused] = Ok(bus_read_u64(bus, addr)) catch {
        e => Err(e)
      }
      match res {
        Ok(value) => {
          bench.val.status = "ok"
          bench.val.message = "Read \{name} = \{hex64(value)} through MmioBus::read_u64."
        }
        Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
      }
    } else {
      let value = read_checked(bench.val.bus, addr, sem)
      bench.val.status = "ok"
      bench.val.message = "Read \{name} = \{hex32(value)} through Reg[\{access_label(sem)}]::read."
    }
    snapshot_json()
  })
}

///|
fn access_label(sem : String) -> String {
  match sem {
    "ro" => "ReadOnly"
    "wo" => "WriteOnly"
    "w1c" => "Write1ToClear"
    _ => "ReadWrite"
  }
}

///|
fn op_write(name : String, value_text : String) -> String {
  match parse_hex(value_text) {
    Err(message) => return settle("error", message)
    Ok(raw) =>
      capture(fn() raise DemoError {
        let reg = require_register(name)
        let sem = register_semantics(reg)
        let addr = BASE + reg.offset
        let width = register_width(reg)
        let value = (raw & 0xFFFF_FFFFUL).to_uint()
        if width == 64 {
          let bus = bench.val.bus
          let res : Result[Unit, @moonreg.Refused] = Ok(
            bus_write_u64(bus, addr, raw),
          ) catch {
            e => Err(e)
          }
          match res {
            Ok(_) => ()
            Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
          }
          bench.val.status = "ok"
          bench.val.message = "Wrote \{name} <- \{hex64(raw)} through MmioBus::write_u64 (two 32-bit words)."
        } else if sem == "w1c" {
          write_checked(bench.val.bus, addr, sem, value)
          bench.val.status = "ok"
          bench.val.message = "clear_bits(\{name}, \{hex32(value)}) cleared bits where the mask has a 1."
        } else {
          write_checked(bench.val.bus, addr, sem, value)
          bench.val.status = "ok"
          bench.val.message = "Wrote \{name} <- \{hex32(value)} through Reg[\{access_label(sem)}]."
        }
        snapshot_json()
      })
  }
}

///|
fn op_toggle(name : String, bit : Int32) -> String {
  capture(fn() raise DemoError {
    let reg = require_register(name)
    let sem = register_semantics(reg)
    let addr = BASE + reg.offset
    let width = register_width(reg)
    if bit < 0 || bit >= width {
      raise DemoError::BadArgument(
        "bit \{bit} is outside a \{width}-bit register",
      )
    }
    match sem {
      "ro" =>
        raise DemoError::CompileRefused(
          "Reg[ReadOnly] exposes only read: status bits cannot be flipped from software.",
        )
      "wo" =>
        raise DemoError::CompileRefused(
          "Reg[WriteOnly] exposes only write: write a whole value instead of toggling read-modify-write bits.",
        )
      "w1c" => {
        let current = read_checked(bench.val.bus, addr, sem)
        let mask = 1U << bit
        if (current & mask) == 0U {
          bench.val.status = "ok"
          bench.val.message = "Bit \{bit} of \{name} is already 0; writing 0 to a W1C bit leaves it clear."
          return snapshot_json()
        }
        write_checked(bench.val.bus, addr, sem, mask)
        bench.val.status = "ok"
        bench.val.message = "clear_bits(\{name}, \{hex32(mask)}) cleared W1C bit \{bit}."
        snapshot_json()
      }
      "rw" => {
        if width == 64 {
          let bus = bench.val.bus
          let res : Result[UInt64, @moonreg.Refused] = Ok(
            bus_read_u64(bus, addr),
          ) catch {
            e => Err(e)
          }
          let current = match res {
            Ok(value) => value
            Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
          }
          let (word, local_bit, shift) = if bit < 32 {
            (current.to_uint(), bit, 0)
          } else {
            (((current >> 32) & 0xFFFF_FFFFUL).to_uint(), bit - 32, 32)
          }
          let flags = @moonreg.BitFlags::of(word)
          let mask = 1U << local_bit
          let next_word = if flags[local_bit] {
            flags.with_cleared(mask).bits
          } else {
            flags.with_set(mask).bits
          }
          let next = if shift == 0 {
            (current & 0xFFFF_FFFF_0000_0000UL) | next_word.to_uint64()
          } else {
            (current & 0x0000_0000_FFFF_FFFFUL) | (next_word.to_uint64() << 32)
          }
          let wrote : Result[Unit, @moonreg.Refused] = Ok(
            bus_write_u64(bus, addr, next),
          ) catch {
            e => Err(e)
          }
          match wrote {
            Ok(_) => ()
            Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
          }
          bench.val.status = "ok"
          bench.val.message = "Toggled bit \{bit} of \{name} with BitFlags and wrote \{hex64(next)} through write_u64."
        } else {
          let current = read_checked(bench.val.bus, addr, sem)
          let flags = @moonreg.BitFlags::of(current)
          let mask = 1U << bit
          let next = if flags[bit] {
            flags.with_cleared(mask)
          } else {
            flags.with_set(mask)
          }
          write_checked(bench.val.bus, addr, sem, next.bits)
          bench.val.status = "ok"
          bench.val.message = "Toggled bit \{bit} of \{name}: \{hex32(current)} -> \{hex32(next.bits)} via BitFlags."
        }
        snapshot_json()
      }
      _ => raise DemoError::BadArgument("unsupported register semantics")
    }
  })
}

///|
fn op_field(name : String, field_name : String, value : Int32) -> String {
  capture(fn() raise DemoError {
    let reg = require_register(name)
    let field = match find_field(reg, field_name) {
      Some(f) => f
      None => raise DemoError::BadArgument("unknown field: " + field_name)
    }
    let shape = @moonreg.Field::new(field.bit_offset, field.bit_width)
    let max_value = ((1U << field.bit_width) - 1U).reinterpret_as_int()
    if value < 0 || value > max_value {
      raise DemoError::BadArgument(
        "field \{field_name} accepts 0..\{max_value}",
      )
    }
    let sem = register_semantics(reg)
    let addr = BASE + reg.offset
    let width = register_width(reg)
    let mask = shape.mask()
    let extracted_bits = shape.insert(0U, value.reinterpret_as_uint())
    match sem {
      "ro" =>
        raise DemoError::CompileRefused(
          "Reg[ReadOnly] has no write path: a field of STATUS cannot be modified.",
        )
      "wo" => {
        write_checked(bench.val.bus, addr, sem, extracted_bits)
        bench.val.status = "ok"
        bench.val.message = "insert(\{field_name}=\{value}) -> \{hex32(extracted_bits)} (mask \{hex32(mask)}), written to \{name}."
      }
      "w1c" => {
        write_checked(bench.val.bus, addr, sem, extracted_bits)
        bench.val.status = "ok"
        bench.val.message = "W1C clear mask for \{field_name}=\{value}: \{hex32(extracted_bits)} (mask \{hex32(mask)})."
      }
      "rw" =>
        if width == 64 {
          let bus = bench.val.bus
          let res : Result[UInt64, @moonreg.Refused] = Ok(
            bus_read_u64(bus, addr),
          ) catch {
            e => Err(e)
          }
          let current = match res {
            Ok(v) => v
            Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
          }
          let low = current.to_uint()
          let next_low = shape.insert(low, value.reinterpret_as_uint())
          let next = (current & 0xFFFF_FFFF_0000_0000UL) | next_low.to_uint64()
          let wrote : Result[Unit, @moonreg.Refused] = Ok(
            bus_write_u64(bus, addr, next),
          ) catch {
            e => Err(e)
          }
          match wrote {
            Ok(_) => ()
            Err(e) => raise DemoError::HardwareRefused(Show::to_string(e))
          }
          bench.val.status = "ok"
          bench.val.message = "insert(\{field_name}=\{value}) -> \{hex64(next)} (mask \{hex32(mask)}), wrote 64-bit \{name}."
        } else {
          let current = read_checked(bench.val.bus, addr, sem)
          let next = shape.insert(current, value.reinterpret_as_uint())
          let readback = shape.extract(next)
          write_checked(bench.val.bus, addr, sem, next)
          bench.val.status = "ok"
          bench.val.message = "insert(\{field_name}=\{value}) -> \{hex32(next)} (mask \{hex32(mask)}); extract -> \{readback}."
        }
      _ => raise DemoError::BadArgument("unsupported register semantics")
    }
    snapshot_json()
  })
}

///|
fn aligned_offset(text : String) -> Result[UInt64, String] {
  match parse_hex(text) {
    Err(message) => Err(message)
    Ok(offset) => Ok(offset)
  }
}

///|
fn op_probe_read(offset_text : String) -> String {
  match aligned_offset(offset_text) {
    Err(message) => settle("error", message)
    Ok(offset) => {
      let addr = BASE + offset
      let reg : @moonreg.Reg[@moonreg.ReadWrite] = @moonreg.Reg::at(addr)
      let res : Result[UInt32, @moonreg.Refused] = Ok(reg.read(bench.val.bus)) catch {
        e => Err(e)
      }
      match res {
        Ok(value) => {
          bench.val.status = "ok"
          bench.val.message = "Reg[ReadWrite]::at(\{hex_addr(addr)}).read -> \{hex32(value)}."
          snapshot_json()
        }
        Err(e) => settle("refused", Show::to_string(e))
      }
    }
  }
}

///|
fn op_probe_write(offset_text : String, value_text : String) -> String {
  match (aligned_offset(offset_text), parse_hex(value_text)) {
    (Err(message), _) | (_, Err(message)) => settle("error", message)
    (Ok(offset), Ok(raw)) => {
      let addr = BASE + offset
      let reg : @moonreg.Reg[@moonreg.ReadWrite] = @moonreg.Reg::at(addr)
      let value = (raw & 0xFFFF_FFFFUL).to_uint()
      let res : Result[Unit, @moonreg.Refused] = Ok(
        reg.write(bench.val.bus, value),
      ) catch {
        e => Err(e)
      }
      match res {
        Ok(_) => {
          bench.val.status = "ok"
          bench.val.message = "Reg[ReadWrite]::at(\{hex_addr(addr)}).write(\{hex32(value)}) succeeded; the offset is inside the 64-byte window and 4-byte aligned."
          snapshot_json()
        }
        Err(e) => settle("refused", Show::to_string(e))
      }
    }
  }
}

///|
fn op_raw(op : String, offset_text : String, value_text : String) -> String {
  match (aligned_offset(offset_text), parse_hex(value_text)) {
    (Err(message), _) | (_, Err(message)) => settle("error", message)
    (Ok(offset), Ok(raw)) => {
      let bus = bench.val.bus
      let addr = BASE + offset
      if op == "write" {
        let value = (raw & 0xFFFF_FFFFUL).to_uint()
        let res : Result[Unit, @moonreg.Refused] = Ok(
          bus_write_u32(bus, addr, value),
        ) catch {
          e => Err(e)
        }
        match res {
          Ok(_) => {
            bench.val.status = "ok"
            bench.val.message = "Raw MmioBus::write_u32(\{hex_addr(addr)}, \{hex32(value)}); the trace records the transfer."
            snapshot_json()
          }
          Err(e) => settle("refused", Show::to_string(e))
        }
      } else {
        let res : Result[UInt32, @moonreg.Refused] = Ok(bus_read_u32(bus, addr)) catch {
          e => Err(e)
        }
        match res {
          Ok(value) => {
            bench.val.status = "ok"
            bench.val.message = "Raw MmioBus::read_u32(\{hex_addr(addr)}) -> \{hex32(value)}."
            snapshot_json()
          }
          Err(e) => settle("refused", Show::to_string(e))
        }
      }
    }
  }
}

///|
fn bitflags_json(a_text : String, b_text : String) -> String {
  match (parse_hex(a_text), parse_hex(b_text)) {
    (Err(message), _) | (_, Err(message)) =>
      obj([("ok", Json::boolean(false)), ("error", Json::string(message))]).stringify()
    (Ok(a_raw), Ok(b_raw)) => {
      let a = @moonreg.BitFlags::of((a_raw & 0xFFFF_FFFFUL).to_uint())
      let b = @moonreg.BitFlags::of((b_raw & 0xFFFF_FFFFUL).to_uint())
      let land = a & b
      let lor = a | b
      let lxor = a ^ b
      let a_bits : Array[Json] = []
      let b_bits : Array[Json] = []
      let and_bits : Array[Json] = []
      let or_bits : Array[Json] = []
      let xor_bits : Array[Json] = []
      for i = 0; i < 32; i = i + 1 {
        a_bits.push(Json::boolean(a[i]))
        b_bits.push(Json::boolean(b[i]))
        and_bits.push(Json::boolean(land[i]))
        or_bits.push(Json::boolean(lor[i]))
        xor_bits.push(Json::boolean(lxor[i]))
      }
      obj([
        ("ok", Json::boolean(true)),
        ("a", Json::string(hex32(a.bits))),
        ("b", Json::string(hex32(b.bits))),
        ("and", Json::string(hex32(land.bits))),
        ("or", Json::string(hex32(lor.bits))),
        ("xor", Json::string(hex32(lxor.bits))),
        ("has", Json::boolean(a.has(b.bits))),
        ("with_set", Json::string(hex32(a.with_set(b.bits).bits))),
        ("with_cleared", Json::string(hex32(a.with_cleared(b.bits).bits))),
        ("a_bits", Json::array(a_bits)),
        ("b_bits", Json::array(b_bits)),
        ("and_bits", Json::array(and_bits)),
        ("or_bits", Json::array(or_bits)),
        ("xor_bits", Json::array(xor_bits)),
      ]).stringify()
    }
  }
}

///|
/// Static description of the demo device derived from the parsed SVD, plus its PAC.
#export_name("demo_describe")
pub fn demo_describe() -> String {
  describe_json()
}

///|
/// Reset the simulated register window to power-on values and return the full state.
#export_name("demo_reset")
pub fn demo_reset() -> String {
  reset_state()
}

///|
/// Read one register through its phantom-typed handle and return the new snapshot.
#export_name("demo_read")
pub fn demo_read(name : String) -> String {
  op_read(name)
}

///|
/// Write one register (or a W1C clear mask) and return the new snapshot.
#export_name("demo_write")
pub fn demo_write(name : String, value : String) -> String {
  op_write(name, value)
}

///|
/// Toggle a single bit using BitFlags / W1C rules and return the new snapshot.
#export_name("demo_toggle")
pub fn demo_toggle(name : String, bit : Int32) -> String {
  op_toggle(name, bit)
}

///|
/// Insert a named field value with Field::insert and return the new snapshot.
#export_name("demo_field")
pub fn demo_field(name : String, field : String, value : Int32) -> String {
  op_field(name, field, value)
}

///|
/// Typed read at an arbitrary window offset: shows bounds and alignment refusals.
#export_name("demo_probe_read")
pub fn demo_probe_read(offset : String) -> String {
  op_probe_read(offset)
}

///|
/// Typed write at an arbitrary window offset: shows bounds and alignment refusals.
#export_name("demo_probe_write")
pub fn demo_probe_write(offset : String, value : String) -> String {
  op_probe_write(offset, value)
}

///|
/// Raw MmioBus probe that bypasses Reg, for observing SimBus RO/W1C hardware guards.
#export_name("demo_raw")
pub fn demo_raw(op : String, offset : String, value : String) -> String {
  op_raw(op, offset, value)
}

///|
/// Evaluate BitFlags operations on two 32-bit operands.
#export_name("demo_bitflags")
pub fn demo_bitflags(a : String, b : String) -> String {
  bitflags_json(a, b)
}

///|
/// The PAC source generated for the demo SVD by generate_pac.
#export_name("demo_pac")
pub fn demo_pac() -> String {
  @moonreg.generate_pac(bench.val.device)
}
