///|
pub using @spec {
  read_fifo_slice,
  verify_fields_smt,
  verify_layout_smt,
  write_fifo_slice,
  trait CanRead,
  trait CanW1C,
  trait CanW1S,
  trait CanWrite,
  trait CsrBus,
  trait MmioBus,
  trait RegWord,
  type BitFlags,
  type BoundedRegion,
  type CsrOpKind,
  type CsrReg,
  type CsrTraceEntry,
  type DmaRing,
  type Field,
  type FieldValue,
  type ReadOnly,
  type ReadToClear,
  type ReadWrite,
  type Refused,
  type Reg,
  type RegArray,
  type SimCsrBus,
  type Write1ToClear,
  type Write1ToSet,
  type WriteOnly,
}

///|
pub using @sim {
  type BusOpKind,
  type BusTraceEntry,
  type FaultPolicy,
  type SimBus,
}

///|
pub using @svd {
  apply_transforms,
  format_bit_ruler,
  generate_pac,
  parse_ipxact,
  parse_svd,
  sim_from_device,
  svdgen_cli_spec,
  type PacConfig,
  type RegTransform,
  type SvdDevice,
  type SvdEnumValue,
  type SvdField,
  type SvdInterrupt,
  type SvdPeripheral,
  type SvdRegister,
}
