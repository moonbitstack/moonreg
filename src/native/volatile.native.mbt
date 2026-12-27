///|
extern "C" fn c_read_u8(addr : UInt64) -> Byte = "moonreg_mmio_read_u8"

///|
extern "C" fn c_read_u16(addr : UInt64) -> UInt16 = "moonreg_mmio_read_u16"

///|
extern "C" fn c_read_u32(addr : UInt64) -> UInt32 = "moonreg_mmio_read_u32"

///|
extern "C" fn c_read_u64(addr : UInt64) -> UInt64 = "moonreg_mmio_read_u64"

///|
extern "C" fn c_write_u8(addr : UInt64, val : Byte) -> Unit = "moonreg_mmio_write_u8"

///|
extern "C" fn c_write_u16(addr : UInt64, val : UInt16) -> Unit = "moonreg_mmio_write_u16"

///|
extern "C" fn c_write_u32(addr : UInt64, val : UInt32) -> Unit = "moonreg_mmio_write_u32"

///|
extern "C" fn c_write_u64(addr : UInt64, val : UInt64) -> Unit = "moonreg_mmio_write_u64"

///|
extern "C" fn c_test_scratch_addr() -> UInt64 = "moonreg_test_scratch_addr"

///|
/// Native bare-metal MMIO bus backed by C `volatile` loads and stores inside a
/// spatially checked `BoundedRegion`.
pub struct NativeVolatileBus {
  region : @spec.BoundedRegion
}

///|
/// Create a volatile MMIO bus covering `size` bytes starting at `base`.
pub fn NativeVolatileBus::new(
  base : UInt64,
  size : UInt64,
) -> NativeVolatileBus {
  { region: @spec.BoundedRegion::new(base, size), }
}

///|
/// Return the base address of a 32-byte aligned scratch buffer for native tests.
pub fn scratch_bus() -> NativeVolatileBus {
  NativeVolatileBus::new(c_test_scratch_addr(), 32UL)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn read_u8(self, addr) {
  let _ = self.region.check_offset(addr - self.region.base, 1)
  c_read_u8(addr)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn read_u16(self, addr) {
  let _ = self.region.check_offset(addr - self.region.base, 2)
  c_read_u16(addr)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn read_u32(self, addr) {
  let _ = self.region.check_offset(addr - self.region.base, 4)
  c_read_u32(addr)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn read_u64(self, addr) {
  let _ = self.region.check_offset(addr - self.region.base, 8)
  c_read_u64(addr)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn write_u8(self, addr, val) {
  let _ = self.region.check_offset(addr - self.region.base, 1)
  c_write_u8(addr, val)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn write_u16(self, addr, val) {
  let _ = self.region.check_offset(addr - self.region.base, 2)
  c_write_u16(addr, val)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn write_u32(self, addr, val) {
  let _ = self.region.check_offset(addr - self.region.base, 4)
  c_write_u32(addr, val)
}

///|
pub impl @spec.MmioBus for NativeVolatileBus with fn write_u64(self, addr, val) {
  let _ = self.region.check_offset(addr - self.region.base, 8)
  c_write_u64(addr, val)
}
