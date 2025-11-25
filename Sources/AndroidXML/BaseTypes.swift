/// Index offset over all data (subscript access on `Data`)
public typealias Index = Int

struct AXMLError: Error {
	let description: String
	
	init(_ description: String) {
		self.description = description
	}
}

#if canImport(Foundation)
import Foundation

extension AXMLError: LocalizedError {
	var errorDescription: String? { description }
}
#endif


// MARK: - ChunkType

/// These are standard types that are shared between multiple specific resource types.
enum ChunkType: UInt16 {
	case Null       = 0x0000
	case StringPool = 0x0001
	case Table      = 0x0002
	case XmlTree    = 0x0003
	
	// Chunk types of XML
	case XmlStartNamespace = 0x0100
	case XmlEndNamespace   = 0x0101
	case XmlStartElement   = 0x0102
	case XmlEndElement     = 0x0103
	case XmlCDATA          = 0x0104
	/// This contains a `UInt32` array mapping strings in the string pool back to resource identifiers.
	/// It is optional.
	case XmlResourceMap    = 0x0180
	
	// Chunk types of TABLE
	case TblPackage           = 0x0200
	case TblType              = 0x0201
	case TblTypeSpec          = 0x0202
	case TblLibrary           = 0x0203
	case TblOverlayable       = 0x0204
	case TblOverlayablePolicy = 0x0205
	case TblStagedAlias       = 0x0206
}
