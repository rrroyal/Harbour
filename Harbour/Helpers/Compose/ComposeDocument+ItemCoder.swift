//
//  ComposeDocument+ItemCoder.swift
//  Harbour
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import Yams

// MARK: - ComposeDocument+ItemCoder

extension ComposeDocument {
	/// Describes how an element of a YAML collection maps to a model.
	///
	/// Elements that can't be parsed are considered unsupported, and are always preserved as-is.
	struct ItemCoder<Element, Model: Equatable> {
		/// Parses the element into a model, or returns `nil` if the element can't be represented.
		let parse: (Element) -> Model?
		/// Updates the original element with a changed model, preserving anything the model doesn't represent.
		let update: (_ element: Element, _ parsed: Model, _ new: Model) -> Element
		/// Creates a new element for the model.
		let make: (Model) -> Element
		/// Predicates identifying the same item, used (in order) to pair original elements with changed models.
		let matchers: [(_ new: Model, _ parsed: Model) -> Bool]
		/// Whether to pair equal models before using ``matchers``.
		var matchesEqualModels = true
	}

	typealias Pair = (key: Node, value: Node)
	typealias SequenceCoder<Model: Equatable> = ItemCoder<Node, Model>
	typealias MappingCoder<Model: Equatable> = ItemCoder<Pair, Model>

	/// Collection that can be stored either as a sequence or as a mapping (e.g. `environment`, `labels`).
	struct ListCoder<Model: Equatable> {
		let sequence: SequenceCoder<Model>?
		let mapping: MappingCoder<Model>?
	}
}

// MARK: - ComposeDocument+Patching

extension ComposeDocument {
	/// Returns elements updated to reflect the provided models.
	///
	/// - Unsupported elements are kept in their original position.
	/// - Supported elements paired with a model are kept in their original position, and updated if the model has changed.
	/// - Supported elements that weren't paired with any model are removed.
	/// - Models that weren't paired with any element are appended.
	static func patch<Element, Model>(
		_ elements: [Element],
		with models: [Model],
		using coder: ItemCoder<Element, Model>
	) -> [Element] {
		let parsed = elements.map(coder.parse)

		var assignments = [Int?](repeating: nil, count: elements.count)
		var assignedModels = Set<Int>()

		var matchers = coder.matchers
		if coder.matchesEqualModels {
			matchers.insert({ $0 == $1 }, at: 0)
		}

		for matcher in matchers {
			for (elementIndex, parsedModel) in parsed.enumerated() where assignments[elementIndex] == nil {
				guard let parsedModel else { continue }
				let modelIndex = models.indices.first { !assignedModels.contains($0) && matcher(models[$0], parsedModel) }
				if let modelIndex {
					assignments[elementIndex] = modelIndex
					assignedModels.insert(modelIndex)
				}
			}
		}

		var result: [Element] = []
		result.reserveCapacity(max(elements.count, models.count))

		for (elementIndex, element) in elements.enumerated() {
			guard let parsedModel = parsed[elementIndex] else {
				result.append(element)
				continue
			}
			guard let modelIndex = assignments[elementIndex] else {
				continue
			}

			let model = models[modelIndex]
			result.append(model == parsedModel ? element : coder.update(element, parsedModel, model))
		}

		for modelIndex in models.indices where !assignedModels.contains(modelIndex) {
			result.append(coder.make(models[modelIndex]))
		}

		return result
	}

	/// Returns models parsed from the provided list node.
	static func parseList<Model>(_ node: Node?, using coder: ListCoder<Model>) -> [Model] {
		switch node {
		case .sequence(let sequence):
			guard let sequenceCoder = coder.sequence else { return [] }
			return sequence.compactMap(sequenceCoder.parse)
		case .mapping(let mapping):
			guard let mappingCoder = coder.mapping else { return [] }
			return mapping.compactMap(mappingCoder.parse)
		default:
			return []
		}
	}

	/// Returns the list node updated to reflect the provided models, or `nil` if the resulting list is empty.
	///
	/// New lists are created as sequences if possible.
	static func patchList<Model>(_ node: Node?, with models: [Model], using coder: ListCoder<Model>) -> Node? {
		switch node {
		case .sequence(let sequence):
			guard let sequenceCoder = coder.sequence else { return node }
			let nodes = patch(Array(sequence), with: models, using: sequenceCoder)
			return nodes.isEmpty ? nil : .sequence(sequence.replacingNodes(nodes))
		case .mapping(let mapping):
			guard let mappingCoder = coder.mapping else { return node }
			let pairs = removingDuplicateKeys(patch(Array(mapping), with: models, using: mappingCoder))
			return pairs.isEmpty ? nil : .mapping(mapping.replacingPairs(pairs))
		case .none:
			return makeList(models, using: coder)
		case .some(let node) where node.isNullNode:
			return makeList(models, using: coder)
		case .some(let node):
			// Unknown representation - keep it as-is
			return node
		}
	}

	private static func makeList<Model>(_ models: [Model], using coder: ListCoder<Model>) -> Node? {
		guard !models.isEmpty else { return nil }
		if let sequenceCoder = coder.sequence {
			return Node(models.map(sequenceCoder.make), .implicit, .block)
		}
		if let mappingCoder = coder.mapping {
			return Node(models.map(mappingCoder.make).map { ($0.key, $0.value) }, .implicit, .block)
		}
		return nil
	}

	/// Keeps only the last pair for each key, so the mapping never has duplicate keys -
	/// e.g. a new environment variable replaces a hidden one without a value. Editors reject other duplicate names.
	static func removingDuplicateKeys(_ pairs: [Pair]) -> [Pair] {
		var seenKeys = Set<String>()
		let unique = pairs.reversed().filter { pair in
			guard let key = pair.key.scalarString else { return true }
			return seenKeys.insert(key).inserted
		}
		return unique.reversed()
	}
}

// MARK: - ComposeDocument+Normalization

extension ComposeDocument {
	/// Trims whitespace and replaces spaces with dashes - used for identifiers (service names, images, keys).
	static func normalizedIdentifier(_ string: String) -> String {
		string
			.trimmingCharacters(in: .whitespacesAndNewlines)
			.replacingOccurrences(of: " ", with: "-")
	}

	/// Trims whitespace - used for values.
	static func normalizedValue(_ string: String) -> String {
		string.trimmingCharacters(in: .whitespacesAndNewlines)
	}
}
