/**
 * Individual attributes of an `XmlStartElement`
 */
/// Size: `12 Bytes` + `ResValue` (8B)
public struct XmlAttribute {
	/// Namespace of this attribute.
	public let ns: StringPoolRef // UInt32
	/// Name of this attribute.
	public let name: StringPoolRef // UInt32
	/// The original raw string value of this attribute.
	/// Should be the same as `typedValue.data` (will be `0xFFFFFFFF` if unset).
	public let rawValue: StringPoolRef // UInt32
	/// Processed typed value of this attribute.
	public let typedValue: ResValue // 8 Bytes
	
	init(_ br: inout RawBytes.Reader) throws {
		ns = br.read32()
		name = br.read32()
		rawValue = br.read32()
		typedValue = try ResValue(&br)
	}
}
