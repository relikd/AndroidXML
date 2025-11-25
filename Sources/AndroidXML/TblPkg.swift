/**
 * A collection of resource data types within a package.
 * Followed by one or more `TblType` and `TblTypeSpec` structures
 * containing the entry values for each resource type.
 */
/// Header size: `ChunkHeader` (8B) + `280 Bytes`
public struct TblPackage {
	let header: ChunkHeader
	/// If this is a base package, its ID.
	/// Package IDs start at 1 (corresponding to the value of the package bits in a resource identifier).
	/// `0` means this is not a base package.
	public let id: UInt32
	/// Actual name of this package, `\0`-terminated.
	public let name: String // fixed max-length: 128 * UInt16
	/// Offset to a `StringPool` defining the resource type symbol table.
	/// If zero, this package is inheriting from another base package (overriding specific values in it).
	let typeStrings: UInt32
	/// Last index into typeStrings that is for public use by others.
	let lastPublicType: UInt32
	/// Offset to a `StringPool` defining the resource key symbol table.
	/// If zero, this package is inheriting from another base package (overriding specific values in it).
	let keyStrings: UInt32
	/// Last index into keyStrings that is for public use by others.
	let lastPublicKey: UInt32
	/// Unknown usage. `0` for all tested documents
	let typeIdOffset: UInt32
	
	init(_ chunk: ChunkHeader) {
		header = chunk
		var br = header.byteReader(at: .startOfHeader)
		id = br.read32()
		name = br.readStr16(len: 128)
		typeStrings = br.read32()
		lastPublicType = br.read32()
		keyStrings = br.read32()
		lastPublicKey = br.read32()
		typeIdOffset = br.read32()
	}
	
	// MARK: - Public methods
	
	/// Get package-local `StringPool` (via relative offset). You should cache the property somewhere or else it will be regenerated all the time.
	public func stringPool(for type: StringPoolType) -> StringPool? {
		let offset = type == .Types ? typeStrings : keyStrings
		return offset == 0 ? nil : try! StringPool(header.index(.startOfChunk) + Index(keyStrings), header._bytes)
	}
	public enum StringPoolType {
		case Types
		case Keys
	}
	
	/// Go over all type declarations
	///
	/// you have to manually init `TblType` in `types`. That is for efficiency.
	public func iterTypes(_ block: (_ spec: TblTypeSpec, _ types: [TblType]) throws -> Void) throws {
		var spec: TblTypeSpec? = nil
		var types: [TblType] = []
		// ignore StringPool because they are accessed directly (see above)
		try header.iterChildren(filter: { $0.type != .StringPool }) {
			if $1.type == .TblTypeSpec {
				if spec != nil {
					try block(spec!, types)
					types.removeAll()
				}
				spec = TblTypeSpec($1)
			} else if $1.type == .TblType {
				types.append(TblType($1))
			}
		}
		if spec != nil {
			try block(spec!, types)
		}
	}
	
	/// Lookup specific `TblType` from package. E.g., by using `TblTableRef.type`
	public func getType(_ typeId: UInt8) throws -> (TblTypeSpec, [TblType])? {
		var spec: TblTypeSpec? = nil
		var types: [TblType] = []
		try header.iterChildren {
			if spec == nil {
				if $1.type == .TblTypeSpec {
					let tmp = TblTypeSpec($1)
					if tmp.id == typeId {
						spec = tmp
					}
				} // else: ignore all other types
			} else if $1.type == .TblType {
				let tmp = TblType($1)
				assert(tmp.id == typeId, "TblType should have same id as parent TblTypeSpec")
				types.append(tmp)
			} else {
				$0 = true // abort further processing
			}
		}
		if spec == nil {
			return nil
		}
		return (spec!, types)
	}
}
