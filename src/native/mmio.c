#include <stdint.h>

#if defined(_MSC_VER)
#include <intrin.h>
#endif

uint8_t moonreg_mmio_read_u8(uint64_t addr) {
  return *(volatile uint8_t *)(uintptr_t)addr;
}

uint16_t moonreg_mmio_read_u16(uint64_t addr) {
  return *(volatile uint16_t *)(uintptr_t)addr;
}

uint32_t moonreg_mmio_read_u32(uint64_t addr) {
  return *(volatile uint32_t *)(uintptr_t)addr;
}

uint64_t moonreg_mmio_read_u64(uint64_t addr) {
  return *(volatile uint64_t *)(uintptr_t)addr;
}

void moonreg_mmio_write_u8(uint64_t addr, uint8_t val) {
  *(volatile uint8_t *)(uintptr_t)addr = val;
}

void moonreg_mmio_write_u16(uint64_t addr, uint16_t val) {
  *(volatile uint16_t *)(uintptr_t)addr = val;
}

void moonreg_mmio_write_u32(uint64_t addr, uint32_t val) {
  *(volatile uint32_t *)(uintptr_t)addr = val;
}

void moonreg_mmio_write_u64(uint64_t addr, uint64_t val) {
  *(volatile uint64_t *)(uintptr_t)addr = val;
}

void moonreg_fence(int32_t kind) {
  /* kind: 0 = Full, 1 = Read, 2 = Write, 3 = Compiler */
#if defined(_MSC_VER)
  if (kind == 3) {
    _ReadWriteBarrier();
  } else if (kind == 1) {
#if defined(_M_X64)
    _mm_lfence();
#elif defined(_M_ARM64)
    __dsb(_ARM64_BARRIER_LD);
#else
    _ReadBarrier();
#endif
  } else if (kind == 2) {
#if defined(_M_X64)
    _mm_sfence();
#elif defined(_M_ARM64)
    __dsb(_ARM64_BARRIER_ST);
#else
    _WriteBarrier();
#endif
  } else {
#if defined(_M_X64)
    _mm_mfence();
#elif defined(_M_ARM64)
    __dsb(_ARM64_BARRIER_SY);
#else
    MemoryBarrier();
#endif
  }
#else
  if (kind == 3) {
    __asm__ __volatile__("" ::: "memory");
    return;
  }
#if defined(__aarch64__)
  if (kind == 1) {
    __asm__ __volatile__("dsb ld" ::: "memory");
  } else if (kind == 2) {
    __asm__ __volatile__("dsb st" ::: "memory");
  } else {
    __asm__ __volatile__("dsb sy" ::: "memory");
  }
#elif defined(__riscv)
  if (kind == 1) {
    __asm__ __volatile__("fence ir, ir" ::: "memory");
  } else if (kind == 2) {
    __asm__ __volatile__("fence ow, ow" ::: "memory");
  } else {
    __asm__ __volatile__("fence iorw, iorw" ::: "memory");
  }
#elif defined(__loongarch64)
  __asm__ __volatile__("dbar 0" ::: "memory");
#elif defined(__x86_64__)
  if (kind == 1) {
    __asm__ __volatile__("lfence" ::: "memory");
  } else if (kind == 2) {
    __asm__ __volatile__("sfence" ::: "memory");
  } else {
    __asm__ __volatile__("mfence" ::: "memory");
  }
#else
  __atomic_thread_fence(__ATOMIC_SEQ_CST);
#endif
#endif
}

static uint64_t moonreg_scratch[4] = {0, 0, 0, 0};

uint64_t moonreg_test_scratch_addr(void) {
  return (uint64_t)(uintptr_t)&moonreg_scratch[0];
}
