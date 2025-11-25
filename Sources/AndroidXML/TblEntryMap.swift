/**
 * Extended form of a `TblEntry` for map entries, defining a parent map resource from which to inherit values.
 */
/// Header size: `8 Bytes`
public struct TblEntryMap {
	/// Resource identifier of the parent mapping, or `0` if there is none.
	/// This is always treated as a `TYPE_DYNAMIC_REFERENCE`.
	public let parent: TblTableRef // UInt32
	/// Number of name/value pairs that follow for `Flags.Complex`.
	public let count: UInt32
	
	/// Entries immediatelly following this structure
	public let entries: [TblEntryMapItem]
	
	init(_ br: inout RawBytes.Reader) throws {
		parent = TblTableRef(br.read32())
		count = br.read32()
		entries = try (0..<count).map { _ in try TblEntryMapItem(&br) }
	}
}

/**
 * A single name/value mapping that is part of a complex resource
 * entry.
 */
/// Header size: `12 Bytes`
public struct TblEntryMapItem {
	/// The resource identifier defining this mapping's name.
	/// For attribute resources, `name` can be one of the following special resource types to supply
	/// meta-data about the attribute; for all other resource types it must be an attribute resource.
	public let name: TblTableRef // UInt32
	/// This mapping's value.
	public let value: ResValue // 8 Bytes
	
	init(_ br: inout RawBytes.Reader) throws {
		name = TblTableRef(br.read32())
		value = try ResValue(&br)
	}
	
	// TODO: How to treat dynamic `01010000` and `01030000` references?
	// TODO: These aren't used anywhere (yet). Probably needed for complex-map-type?
	
	/// Special values for `name` when defining attribute resources.
	public enum Attr: UInt32 {
		/// This entry holds the attribute's type code.
		case type = 0x01000000
		/// For integral attributes, this is the minimum value it can hold.
		case Min = 0x01000001
		/// For integral attributes, this is the maximum value it can hold.
		case Max = 0x01000002
		/// Localization of this resource is can be encouraged or required with an `aapt` flag if this is set
		case L10n = 0x01000003
		/// for plural support, see `android.content.res.PluralRules#attrForQuantity(int)`
		case Other = 0x01000004
		case Zero = 0x01000005
		case One = 0x01000006
		case Two = 0x01000007
		case Few = 0x01000008
		case Many = 0x01000009
	}
	
	/// Bit mask of allowed types, for use with `AttrName.type`.
	public enum AttrType: UInt32 {
		/// No type has been defined for this attribute, use generic type handling.
		/// The low 16 bits are for types that can be handled generically;
		/// the upper 16 require additional information in the bag so can not be handled generically for `AttrType.any`.
		case any = 0x0000FFFF
		/// Attribute holds a references to another resource.
		case Reference = 1
		/// Attribute holds a generic string.
		case String = 2
		/// Attribute holds an integer value. `AttrName.Min` and `AttrName.Max`
		/// can optionally specify a constrained range of possible integer values.
		case Integer = 4
		/// Attribute holds a boolean integer.
		case Boolean = 8
		/// Attribute holds a color value.
		case Color = 16
		/// Attribute holds a floating point value.
		case Float = 32
		/// Attribute holds a dimension value, such as "20px".
		case Dimension = 64
		/// Attribute holds a fraction value, such as "20%".
		case Fraction = 128
		/// Attribute holds an enumeration.
		/// The enumeration values are supplied as additional entries in the map.
		case Enum = 0x10000
		/// Attribute holds a bitmaks of flags.
		/// The flag bit values are supplied as additional entries in the map.
		case Flags = 0x20000
	}
	
	/// Enum of localization modes, for use with `AttrName.L10n`.
	public enum AttrL10n: UInt8 {
		case NotRequired = 0
		case Suggested   = 1
	}
}
