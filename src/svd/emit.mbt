///|
fn pac_access_type(reg : SvdRegister) -> String {
  match reg.modified_write {
    "oneToClear" => "Write1ToClear"
    "oneToSet" => "Write1ToSet"
    _ =>
      match reg.access {
        "read-only" => "ReadOnly"
        "write-only" => "WriteOnly"
        "readToClear" => "ReadToClear"
        _ => "ReadWrite"
      }
  }
}

///|
fn pac_word_type(size_bits : Int32) -> String {
  match size_bits {
    8 => "Byte"
    16 => "UInt16"
    64 => "UInt64"
    _ => "UInt32"
  }
}

///|
/// Generate MoonBit Peripheral Access Crate source from an `SvdDevice`: a
/// `pub let` base address per peripheral, ASCII bit-ruler docs, typed
/// `Reg[Access, T]` and `RegArray[Access, T]` constructors, `Field` bindings,
/// enumerated value constants, reset values, and interrupt numbers.
pub fn generate_pac(dev : SvdDevice, config? : PacConfig) -> String {
  let cfg = config.unwrap_or(PacConfig::default())
  let sb = StringBuilder()
  sb.write_string("// Generated PAC for \{dev.name} by moonreg\n\n")
  for p in dev.peripherals {
    sb.write_string(
      "///|\npub let \{p.name}_BASE : UInt64 = \{p.base_address}UL\n\n",
    )
    if cfg.emit_interrupts {
      for irq in p.interrupts {
        sb.write_string(
          "///|\npub let \{p.name}_IRQ_\{irq.name} : Int32 = \{irq.value}\n\n",
        )
      }
    }
    for r in p.registers {
      let ty = pac_access_type(r)
      let wt = pac_word_type(r.size)
      let addr = p.base_address + r.offset
      sb.write_string("///|\n")
      if cfg.emit_bit_ruler && r.fields.length() > 0 {
        sb.write_string(format_bit_ruler(r))
        sb.write_string("\n")
      }
      if r.dim > 1 {
        let span = r.offset + r.dim.to_uint64() * r.dim_increment
        sb.write_string(
          "pub fn \{p.name}_\{r.name}() -> @spec.RegArray[@spec.\{ty}, \{wt}] raise @spec.Refused {\n  let region = @spec.BoundedRegion::new(\{p.base_address}UL, \{span}UL)\n  @spec.RegArray::new(region, \{r.offset}UL, \{r.dim_increment}UL, \{r.dim})\n}\n\n",
        )
      } else {
        sb.write_string(
          "pub fn \{p.name}_\{r.name}() -> @spec.Reg[@spec.\{ty}, \{wt}] {\n  @spec.Reg::at(\{addr}UL)\n}\n\n",
        )
      }
      if cfg.emit_reset_consts && r.reset_value != 0U {
        sb.write_string(
          "///|\npub let \{p.name}_\{r.name}_RESET : UInt32 = \{r.reset_value}U\n\n",
        )
      }
      for f in r.fields {
        sb.write_string(
          "///|\npub let \{p.name}_\{r.name}_\{f.name} : @spec.Field = @spec.Field::new(\{f.bit_offset}, \{f.bit_width})\n\n",
        )
        if cfg.emit_enums {
          for ev in f.enums {
            sb.write_string(
              "///|\npub let \{p.name}_\{r.name}_\{f.name}_\{ev.name} : UInt32 = \{ev.value}U\n\n",
            )
          }
        }
      }
    }
  }
  sb.to_string()
}

///|
/// Initialize a `SimBus` directly from an `SvdDevice` peripheral's reset values
/// and access semantics (`ro`, `w1c`, `w1s`, `rc`).
pub fn sim_from_device(
  dev : SvdDevice,
  peripheral_name : String,
) -> @sim.SimBus raise @spec.Refused {
  for p in dev.peripherals {
    if p.name == peripheral_name {
      let mut max_end : UInt64 = 4UL
      let entries : Array[(UInt64, UInt32, String)] = []
      for r in p.registers {
        let bw = ((if r.size <= 0 { 32 } else { r.size }) / 8).to_uint64()
        let end = r.offset + bw
        if end > max_end {
          max_end = end
        }
        let sem = if r.modified_write == "oneToClear" {
          "w1c"
        } else if r.modified_write == "oneToSet" {
          "w1s"
        } else if r.access == "read-only" {
          "ro"
        } else if r.access == "readToClear" {
          "rc"
        } else {
          "rw"
        }
        entries.push((r.offset, r.reset_value, sem))
      }
      return @sim.SimBus::from_device(p.base_address, max_end, entries[:])
    }
  }
  raise @spec.Refused::SvdParse("peripheral not found: \{peripheral_name}")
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
