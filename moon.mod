name = "moonbitstack/moonreg"

version = "0.1.2"

readme = "README.md"

repository = "https://github.com/moonbitstack/moonreg"

license = "Apache-2.0"

keywords = [
  "mmio",
  "registers",
  "bitflags",
  "svd",
  "pac",
  "embedded",
  "bare-metal",
  "smt",
  "moonbit",
]

description = "Phantom-typed MMIO registers, bitfields, bounded regions, deterministic SimBus, SMT layout verification, and CMSIS-SVD PAC generator for MoonBit."

import {
  "moonbitstack/moonast@0.3.3",
  "moonbitstack/moonvar@0.3.5",
  "moonbitstack/moonxml@0.2.2",
  "moonbitstack/moonsmt@0.1.1",
  "moonbitstack/mooncli@0.1.0",
}

source = "src"
