name = "moonbitstack/moonreg"

version = "0.3.0"

readme = "README.md"

repository = "https://github.com/moonbitstack/moonreg"

license = "Apache-2.0"

keywords = [
  "mmio",
  "register",
  "registers",
  "bitfield",
  "bitfields",
  "bitflags",
  "csr",
  "dma",
  "pod",
  "volatile",
  "memory-barrier",
  "fence",
  "svd",
  "cmsis-svd",
  "ip-xact",
  "ieee-1685",
  "pac",
  "peripheral",
  "embedded",
  "bare-metal",
  "firmware",
  "hardware",
  "soc",
  "riscv",
  "arm",
  "cortex-m",
  "aarch64",
  "loongarch",
  "phantom-types",
  "type-state",
  "bounded-region",
  "simbus",
  "fault-injection",
  "smt",
  "formal-verification",
  "svd2rust",
  "tock-registers",
  "bytemuck",
  "kvasir",
]

description = "Phantom-typed MMIO/CSR registers, bitfields, bounded regions, native volatile barriers, deterministic SimBus, zero-copy DMA rings, SMT layout verification, and CMSIS-SVD / IP-XACT PAC generator for MoonBit."

import {
  "moonbitstack/moonast@0.6.0",
  "moonbitstack/moonknob@0.5.0",
  "moonbitstack/moonvar@0.5.0",
  "moonbitstack/moonxml@0.3.0",
  "moonbitstack/moonsmt@0.1.7",
  "moonbitstack/mooncli@0.4.0",
}

source = "src"
