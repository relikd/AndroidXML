/**
 * A specification of the resources defined by a particular type.
 *
 * There should be one of these chunks for each resource type.
 *
 * This structure is followed by an array of integers providing the set of
 * configuration change flags (`TblTypeSpecFlags`) that have multiple
 * resources for that configuration.
 * In addition, the high bit is set if that resource has been made public.
 */
/// Header size: `8 Bytes`
public struct TblTypeSpec {
	let header: ChunkHeader
	
	/// The type identifier this chunk is holding.
	/// Type IDs start at 1 (corresponding to the value of the type bits in a resource identifier).
	/// `0` is invalid.
	public let id: UInt8
	/// Must be `0`.
	let res0: UInt8
	/// Used to be reserved, if `>0` specifies the number of `TblType` entries for this spec.
	let typesCount: UInt16
	/// Number of `UInt32` entry configuration masks that follow.
	public let entryCount: UInt32
	
	// then:
	// TblTypeSpecFlags entries: (entryCount * UInt32)
	
	init(_ chunk: ChunkHeader) {
		header = chunk
		var br = header.byteReader(at: .startOfHeader)
		id = br.read8()
		res0 = br.read8()
		typesCount = br.read16()
		entryCount = br.read32()
	}
	
	// MARK: - Public methods
	
	/// Return list of configurations masks
	public func entries() -> [TblTypeSpecFlags] {
		let offset = header.index(.startOfData)
		return (0..<Index(entryCount)).map {
			TblTypeSpecFlags(rawValue: header._bytes.int32(offset + $0 * 4))
		}
	}
	
	/// Configurations mask at Index
	public func getEntry(_ index: Int) -> TblTypeSpecFlags {
		precondition(index < entryCount, "Index out of bounds for TypeSpec entry[\(index) > \(entryCount)]")
		let offset = header.index(.startOfData) + index * 4
		return TblTypeSpecFlags(rawValue: header._bytes.int32(offset))
	}
}

/// Flags indicating a set of config values.
/// These flag constants must match the corresponding ones
/// in `android.content.pm.ActivityInfo` and `attrs_manifest.xml`.
public struct TblTypeSpecFlags: OptionSet, Sendable {
	public let rawValue: UInt32
	
	public init(rawValue: UInt32) {
		self.rawValue = rawValue
	}
	
	public static let Mcc = Self(rawValue: 0x0001)
	public static let Mnc = Self(rawValue: 0x0002)
	public static let Locale = Self(rawValue: 0x0004)
	public static let Touchscreen = Self(rawValue: 0x0008)
	public static let Keyboard = Self(rawValue: 0x0010)
	public static let KeyboardHidden = Self(rawValue: 0x0020)
	public static let Navigation = Self(rawValue: 0x0040)
	public static let Orientation = Self(rawValue: 0x0080)
	public static let Density = Self(rawValue: 0x0100)
	public static let ScreenSize = Self(rawValue: 0x0200)
	public static let Version = Self(rawValue: 0x0400)
	public static let ScreenLayout = Self(rawValue: 0x0800)
	public static let UiMode = Self(rawValue: 0x1000)
	public static let SmallestScreenSize = Self(rawValue: 0x2000)
	public static let Layoutdir = Self(rawValue: 0x4000)
	public static let ScreenRound = Self(rawValue: 0x8000)
	public static let ColorMode = Self(rawValue: 0x10000)
	public static let GrammaticalGender = Self(rawValue: 0x20000)
	
	/// Additional flag indicating an entry is public.
	public static let SpecPublic = Self(rawValue: 0x40000000)
	/// Additional flag indicating the resource id for this resource may change in a future build.
	/// If this flag is set, the `.specPublic` flag is also set since the resource must be public
	/// to be exposed as an API to other applications.
	public static let SpecStagedApi = Self(rawValue: 0x20000000)
}
