//
//  ComposeDocument.swift
//  Harbour
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import Yams

// MARK: - ComposeDocument

/// A Docker Compose document, backed by a YAML node tree.
///
/// Only a subset of the Compose specification is exposed as ``services`` and ``networks``.
/// When serializing, the original node tree is patched - everything the app doesn't support is kept,
/// but the whole document is rewritten: comments and anchors are removed, aliases are replaced with copies
/// of the anchored values, and flow collections (`[a, b]`) become block collections. See ``losesFormatting``.
struct ComposeDocument {
	typealias Service = CreateStackView.CreatorSection.ViewModel.Service
	typealias Network = CreateStackView.CreatorSection.ViewModel.Network

	/// The original YAML string this document was created from.
	let originalYAML: String?

	/// Root mapping of the document.
	private(set) var root: Node.Mapping

	/// Top-level networks that can be represented by ``Network``.
	let networks: [Network]

	/// Services that can be represented by ``Service``.
	let services: [Service]

	/// Names of all services in the document, including ones that can't be represented by ``Service``.
	let serviceNames: Set<String>

	/// Names of all top-level networks in the document, including ones that can't be represented by ``Network``.
	let networkNames: Set<String>

	/// Creates an empty document.
	init() {
		self.originalYAML = nil
		self.root = Node.Mapping([])
		self.networks = []
		self.services = []
		self.serviceNames = []
		self.networkNames = []
	}

	/// Creates a document by parsing the provided YAML string.
	init(yaml: String) throws {
		let root: Node.Mapping
		do {
			switch try Yams.compose(yaml: yaml) {
			case .some(.mapping(let mapping)):
				root = mapping
			case .none:
				root = Node.Mapping([])
			case .some(let node) where node.isNullNode:
				root = Node.Mapping([])
			case .some:
				throw Error.invalidDocument
			}
		} catch let error as Error {
			throw error
		} catch {
			throw Error.invalidYAML(error)
		}

		if let servicesNode = root.value(forKey: Key.services), !servicesNode.isNullNode, servicesNode.mapping == nil {
			throw Error.invalidServices
		}

		let networks = Self.parseNetworks(root.value(forKey: Key.networks))

		self.originalYAML = yaml
		self.root = root
		self.networks = networks
		self.services = Self.parseServices(root.value(forKey: Key.services), declaredNetworks: networks)
		self.serviceNames = Self.keys(of: root.value(forKey: Key.services))
		self.networkNames = Self.keys(of: root.value(forKey: Key.networks))
	}

	private static func keys(of node: Node?) -> Set<String> {
		guard case .mapping(let mapping) = node else { return [] }
		return Set(mapping.compactMap(\.key.scalarString))
	}
}

// MARK: - ComposeDocument+Formatting

extension ComposeDocument {
	/// Whether the original YAML likely has comments, anchors or aliases, which are lost when the document is changed.
	///
	/// shortcut: a line-based heuristic that doesn't parse quoted strings, so values like `"a #b"` or `"*x"` also count,
	/// which only causes an unnecessary warning - use the parser's events if that gets annoying.
	var losesFormatting: Bool {
		originalYAML?.split(whereSeparator: \.isNewline).contains { line in
			line.drop { $0 == " " || $0 == "\t" }.hasPrefix("#") ||
			line.contains(" #") ||
			line.contains(/(?:^|[\s:\[{,])[&*][A-Za-z0-9_]/)
		} ?? false
	}
}

// MARK: - ComposeDocument+Serialization

extension ComposeDocument {
	/// Returns the YAML representation of this document, with the provided services and networks applied.
	///
	/// - Parameters:
	///   - services: Services to apply.
	///   - networks: Top-level networks to apply.
	///   - renames: Services and networks renamed since this document was parsed.
	func yaml(
		services newServices: [Service],
		networks newNetworks: [Network],
		renames: Renames = .init()
	) throws -> String {
		if let originalYAML, newServices == services, newNetworks == networks, renames.isEmpty {
			return originalYAML
		}

		var root = root
		root.setValue(
			patchedServices(newServices, renames: renames),
			forKey: Key.services
		)
		root.setValue(
			patchedNetworks(newNetworks, renames: renames),
			forKey: Key.networks
		)
		root.setValue(patchedVolumes(for: newServices), forKey: Key.volumes)

		return try Yams.serialize(
			node: .mapping(root),
			indent: 2,
			width: -1,
			allowUnicode: true
		)
	}
}

// MARK: - ComposeDocument+Renames

extension ComposeDocument {
	/// Services and networks renamed since a document was parsed, keyed by their new name, with their original name as values.
	struct Renames: Equatable {
		var services: [String: String] = [:]
		var networks: [String: String] = [:]

		var isEmpty: Bool {
			services.isEmpty && networks.isEmpty
		}

		/// Records renaming an item from `oldName` to `newName`, collapsing chained renames.
		static func track(_ renames: inout [String: String], from oldName: String, to newName: String) {
			guard oldName != newName else { return }
			let originalName = renames.removeValue(forKey: oldName) ?? oldName
			if originalName != newName {
				renames[newName] = originalName
			}
		}
	}

	/// Returns the name an item had in the original document, or `nil` if it's a new item reusing the name of a renamed one.
	static func originalName(of name: String, renames: [String: String]) -> String? {
		if let originalName = renames[name] {
			return originalName
		}
		return renames.values.contains(name) ? nil : name
	}
}

// MARK: - ComposeDocument+Error

extension ComposeDocument {
	enum Error: LocalizedError {
		case invalidYAML(Swift.Error)
		case invalidDocument
		case invalidServices

		var errorDescription: String? {
			switch self {
			case .invalidYAML(let error):
				String(localized: "ComposeDocument.Error.InvalidYAML \(String(describing: error))")
			case .invalidDocument:
				String(localized: "ComposeDocument.Error.InvalidDocument")
			case .invalidServices:
				String(localized: "ComposeDocument.Error.InvalidServices")
			}
		}
	}
}

// MARK: - ComposeDocument+Key

extension ComposeDocument {
	enum Key {
		static let services = "services"
		static let networks = "networks"

		static let image = "image"
		static let containerName = "container_name"
		static let networkMode = "network_mode"
		static let restart = "restart"
		static let environment = "environment"
		static let labels = "labels"
		static let volumes = "volumes"
		static let ports = "ports"

		static let external = "external"

		static let source = "source"
		static let target = "target"
		static let published = "published"
		static let `protocol` = "protocol"
	}
}
