///|
pub using @spec {
  verify_layout_smt,
  trait CanRead,
  trait CanW1C,
  trait CanWrite,
  trait MmioBus,
  type BitFlags,
  type BoundedRegion,
  type Field,
  type ReadOnly,
  type ReadWrite,
  type Refused,
  type Reg,
  type Write1ToClear,
  type WriteOnly,
}

///|
pub using @sim {type BusOpKind, type BusTraceEntry, type SimBus}

///|
pub using @svd {
  generate_pac,
  parse_svd,
  svdgen_cli_spec,
  type SvdDevice,
  type SvdField,
  type SvdPeripheral,
  type SvdRegister,
}
