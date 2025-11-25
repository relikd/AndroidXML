/**
 * Header for a resource table.
 * 
 * Its data contains a series of additional chunks:
 *   * A `StringPool` containing all table values.
 *     This string pool contains all of the string values in the entire resource table
 *     (not the names of entries or type identifiers however).
 *   * One or more `TblPackage` chunks.
 *
 * Specific entries within a resource table can be uniquely identified
 * with a single integer as defined by the `TblTableRef` structure.
 */
/// Header size: `ChunkHeader` (8B) + `4 Bytes`
public struct Tbl_Parser {
	let header: ChunkHeader
	
	/// The number of `TblPackage` structures.
	public let packageCount: UInt32
	/// Global `StringPool` for `StringPoolRef` lookup.
	/// Each `TblPackage` may have addicional `StringPool` for lookup.
	public let stringPool: StringPool
	
	init(_ bytes: RawBytes) throws {
		header = try ChunkHeader(0, bytes, expect: .Table)
		packageCount = bytes.int32(header.index(.startOfHeader))
		// StringPool must follow first chunk
		stringPool = try StringPool(header.index(.startOfData), bytes)
	}
	
	// MARK: - Public methods
	
	/// List all packages
	public func getPackages() throws -> [TblPackage] {
		try header.children(filter: { $0.type == .TblPackage }).map { TblPackage($0) }
	}
	
	/// Get a specific package. E.g., by using `TblTableRef.package`
	public func getPackage(_ pkgId: UInt8) throws -> TblPackage? {
		var rv: TblPackage? = nil
		try header.iterChildren { abort, chunk in
			guard chunk.type == .TblPackage else { return }
			let pkg = TblPackage(chunk)
			if pkg.id == pkgId {
				abort = true
				rv = pkg
			}
		}
		return rv
	}
	
	/// Access specific resource using a full `TblTableRef` reference
	public func getResource(_ ref: TblTableRef) throws -> Resource? {
		guard let pkg = try getPackage(ref.package) else {
			return nil
		}
		guard let (spec, types) = try pkg.getType(ref.type) else {
			return nil
		}
		let entries = try types.compactMap {
			if let val = try $0.getValue(ref.entry) {
				return Resource.EntrySkin(
					config: $0.config, entry: val)
			}
			return nil
		}
		let specFlags = spec.getEntry(Int(ref.entry))
		return Resource(package: pkg, specFlags: specFlags, entries: entries)
	}
	
	/// Structured access to all layers (skins) of a table resource
	public struct Resource {
		public let package: TblPackage
		public let specFlags: TblTypeSpecFlags
		public let entries: [EntrySkin]
		
		public struct EntrySkin {
			public let config: TblTypeConfig
			public let entry: TblEntry
		}
	}
}

