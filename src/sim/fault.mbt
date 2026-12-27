///|
/// Deterministic hardware fault injection policy for `SimBus`.
#derive(Eq, @debug.Debug)
pub(all) enum FaultPolicy {
  None
  TimeoutAfter(Int32)
  FlipBit(addr~ : UInt64, bit~ : Int32)
  UnmappedDecode(addr~ : UInt64)
}

///|
/// Install a deterministic fault injection policy on this bus and reset the
/// transfer counter.
pub fn SimBus::set_fault(self : SimBus, policy : FaultPolicy) -> Unit {
  self.fault = policy
  self.ops_seen = 0
}

///|
/// Clear any active fault injection policy.
pub fn SimBus::clear_faults(self : SimBus) -> Unit {
  self.fault = FaultPolicy::None
  self.ops_seen = 0
}

///|
fn SimBus::check_fault(
  self : SimBus,
  addr : UInt64,
) -> Unit raise @spec.Refused {
  self.ops_seen = self.ops_seen + 1
  match self.fault {
    None | FlipBit(..) => ()
    TimeoutAfter(limit) =>
      if self.ops_seen > limit {
        raise @spec.Refused::Timeout(addr~)
      }
    UnmappedDecode(addr=bad) =>
      if addr == bad {
        raise @spec.Refused::DecodeError(addr~)
      }
  }
}

///|
fn SimBus::maybe_flip(self : SimBus, addr : UInt64, value : UInt64) -> UInt64 {
  match self.fault {
    FlipBit(addr=target, bit~) =>
      if addr == target && bit >= 0 && bit < 64 {
        value ^ (1UL << bit)
      } else {
        value
      }
    _ => value
  }
}
