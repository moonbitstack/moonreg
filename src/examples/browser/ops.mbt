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
      let reg : @moonreg.Reg[@moonreg.ReadWrite, UInt32] = @moonreg.Reg::at(
        addr,
      )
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
      let reg : @moonreg.Reg[@moonreg.ReadWrite, UInt32] = @moonreg.Reg::at(
        addr,
      )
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
