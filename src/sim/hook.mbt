///|
/// Register a dynamic read hook for the 32-bit word at `offset`. The callback
/// receives the stored value and returns the value observed by the bus.
pub fn SimBus::on_read(
  self : SimBus,
  offset : UInt64,
  cb : (UInt32) -> UInt32,
) -> Unit {
  self.read_hooks[self.region.base + offset] = cb
}

///|
/// Register a dynamic write hook for the 32-bit word at `offset`, invoked
/// after writable memory is updated (modeling TX FIFO push or command triggers).
pub fn SimBus::on_write(
  self : SimBus,
  offset : UInt64,
  cb : (UInt32) -> Unit,
) -> Unit {
  self.write_hooks[self.region.base + offset] = cb
}

///|
/// Attach a watchpoint callback fired whenever any transfer touches `offset`.
pub fn SimBus::watch(
  self : SimBus,
  offset : UInt64,
  cb : (BusTraceEntry) -> Unit,
) -> Unit {
  let addr = self.region.base + offset
  match self.watch_cbs.get(addr) {
    Some(list) => list.push(cb)
    None => self.watch_cbs[addr] = [cb]
  }
}

///|
/// Total number of watchpoint triggers observed since bus creation.
pub fn SimBus::watchpoints_hit(self : SimBus) -> Int32 {
  self.watch_hits
}

///|
fn SimBus::notify_watch(self : SimBus, entry : BusTraceEntry) -> Unit {
  match self.watch_cbs.get(entry.addr) {
    None => ()
    Some(list) =>
      for cb in list {
        self.watch_hits = self.watch_hits + 1
        cb(entry)
      }
  }
}
