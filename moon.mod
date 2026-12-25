name = "moonbitstack/moonreg"

version = "0.2.2"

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
  "svd2rust",
  "tock-registers",
]

description = "Phantom-typed MMIO registers, bitfields, bounded regions, deterministic SimBus, SMT layout verification, and CMSIS-SVD PAC generator for MoonBit."

import {
  "moonbitstack/moonast@0.4.0",
  "moonbitstack/moonvar@0.4.0",
  "moonbitstack/moonxml@0.3.0",
  "moonbitstack/moonsmt@0.1.6",
  "moonbitstack/mooncli@0.2.1",
}

source = "src"
