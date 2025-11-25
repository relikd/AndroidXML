#if canImport(Foundation)
import Foundation
#endif

// see:
// https://android.googlesource.com/platform/frameworks/base/+/master/libs/androidfw/include/androidfw/ResourceTypes.h
// https://android.googlesource.com/platform/frameworks/base/+/refs/heads/main/libs/androidfw/ResourceTypes.cpp
// or:
// https://github.com/aosp-mirror/platform_frameworks_base/blob/master/libs/androidfw/include/androidfw/ResourceTypes.h
// https://github.com/aosp-mirror/platform_frameworks_base/blob/master/libs/androidfw/ResourceTypes.cpp

public struct AndroidXML {
	private let _bytes: RawBytes
	/// Document type. Either `.XmlTree` or `.Table
	public let type: DocumentType
	public enum DocumentType {
		case XmlTree
		case Table
	}
	
	#if canImport(Foundation)
	/// Convenience init for `init(_: URL)` using `URL(fileURLWithPath: path)`
	public init(path: String) throws {
		try self.init(url: URL(fileURLWithPath: path))
	}
	/// Convenience init for `init(_: RawBytes)` using `Data(contentsOf: url)`
	public init(url: URL) throws {
		try self.init(data: RawBytes(try Data(contentsOf: url)))
	}
	#endif
	
	/// Throws exception if `bytes` does not start with `.XmlTree` or `.Table` header.
	public init(data: RawBytes) throws {
		// TODO: check if other headers are possible
		let firstChunk = try? ChunkHeader(0, data)
		switch firstChunk?.type {
		case .XmlTree: type = .XmlTree
		case .Table: type = .Table
		default:
			throw AXMLError("Unsupported binary XML format. Document must start with .XmlTree or .Table header.")
		}
		guard firstChunk!.chunkSize == data.count else {
			throw AXMLError("Data length != XML-defined data length")
		}
		_bytes = data
	}
	
	// MARK: - Public methods
	
	/// `parseXml()` is only valid for `.XmlTree` documents
	public func parseXml() -> Xml_Parser {
		precondition(type == .XmlTree, "parseXml() is only valid for .XmlTree documents")
		return try! Xml_Parser(_bytes)
	}
	
	/// `parseTable()` is only valid for `.Table` documents
	public func parseTable() -> Tbl_Parser {
		precondition(type == .Table, "parseTable() is only valid for .Table documents")
		return try! Tbl_Parser(_bytes)
	}
}
