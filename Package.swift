// swift-tools-version:5.0
// The swift-tools-version declares the minimum version of Swift required to build this package.

import PackageDescription

let package = Package(
	name: "AndroidXML",
	products: [
		.library(
			name: "AndroidXML",
			targets: ["AndroidXML"]
		),
	],
	targets: [
		.target(
			name: "AndroidXML"
		),
		.testTarget(
			name: "AndroidXMLTests",
			dependencies: ["AndroidXML"]
		),
	],
)
