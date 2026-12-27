///|
extern "C" fn c_fence(kind : Int32) -> Unit = "moonreg_fence"

///|
/// Hardware and compiler I/O memory ordering barrier kind.
#derive(Eq, @debug.Debug)
pub(all) enum FenceKind {
  Full
  Read
  Write
  Compiler
}

///|
/// Emit a hardware or compiler barrier matching `kind` for the current target
/// architecture (`aarch64`, `riscv`, `x86_64`, `loongarch64`).
pub fn fence(kind : FenceKind) -> Unit {
  let code = match kind {
    Full => 0
    Read => 1
    Write => 2
    Compiler => 3
  }
  c_fence(code)
}

///|
/// Full I/O read/write memory barrier (`dsb sy` / `fence iorw, iorw` / `mfence`).
pub fn io_mb() -> Unit {
  fence(Full)
}

///|
/// I/O read memory barrier (`dsb ld` / `fence ir, ir` / `lfence`).
pub fn io_rmb() -> Unit {
  fence(Read)
}

///|
/// I/O write memory barrier (`dsb st` / `fence ow, ow` / `sfence`).
pub fn io_wmb() -> Unit {
  fence(Write)
}

///|
/// Compiler-only reordering fence without emitting a CPU barrier instruction.
pub fn compiler_fence() -> Unit {
  fence(Compiler)
}
