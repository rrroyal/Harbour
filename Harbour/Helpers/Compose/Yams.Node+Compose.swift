//
//  Yams.Node+Compose.swift
//  Harbour
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import Yams

// MARK: - Node+Compose

extension Node {
	/// Creates a double-quoted string scalar, so the value is never re-interpreted as a different type (e.g. `no`, `8080:80`).
	static func quoted(_ string: String) -> Node {
		Node(string, Tag(.str), .doubleQuoted)
	}

	/// Creates a plain scalar.
	static func plain(_ string: String) -> Node {
		Node(string, .implicit, .plain)
	}

	/// Creates an empty flow mapping (`{}`).
	static var emptyMapping: Node {
		Node([(Node, Node)](), .implicit, .flow)
	}

	/// Creates an empty flow sequence (`[]`).
	static var emptySequence: Node {
		Node([Node](), .implicit, .flow)
	}

	/// Whether this node is a `null` scalar (`~`, `null` or an empty plain value).
	var isNullNode: Bool {
		null != nil
	}

	/// Whether this node is a merge key (`<<`).
	var isMergeKey: Bool {
		guard case .scalar(let scalar) = self else { return false }
		return scalar.style == .plain && scalar.string == "<<"
	}

	/// String value of this node, if it's a non-null scalar.
	var scalarString: String? {
		guard case .scalar(let scalar) = self, !isNullNode else { return nil }
		return scalar.string
	}

	/// Style of this node, if it's a scalar.
	var scalarStyle: Node.Scalar.Style? {
		guard case .scalar(let scalar) = self else { return nil }
		return scalar.style
	}
}

// MARK: - Node.Mapping+Compose

extension Node.Mapping {
	/// Returns the value for the provided key, comparing keys by their string value.
	func value(forKey key: String) -> Node? {
		Array(self).last { $0.key.scalarString == key }?.value
	}

	/// Sets (or removes, if `nil`) the value for the provided key, keeping its position in the mapping.
	mutating func setValue(_ value: Node?, forKey key: String) {
		let index = Array(self).lastIndex { $0.key.scalarString == key }
		switch (index, value) {
		case (.some(let index), .some(let value)):
			self[index] = (key: self[index].key, value: value)
		case (.some(let index), .none):
			var pairs = Array(self)
			pairs.remove(at: index)
			self = Node.Mapping(pairs.map { ($0.key, $0.value) }, tag, style, mark, anchor)
		case (.none, .some(let value)):
			var pairs = Array(self)
			pairs.append((key: .plain(key), value: value))
			self = Node.Mapping(pairs.map { ($0.key, $0.value) }, tag, style, mark, anchor)
		case (.none, .none):
			break
		}
	}

	/// Returns a new mapping with the provided pairs, keeping the style of this mapping.
	func replacingPairs(_ pairs: [(key: Node, value: Node)]) -> Node.Mapping {
		Node.Mapping(pairs.map { ($0.key, $0.value) }, tag, style, mark, anchor)
	}

	/// Returns the mapping with merge keys (`<<`) resolved - values from the mapping itself take precedence over the merged ones.
	///
	/// Used only for reading values - the resulting mapping shouldn't be serialized.
	var flattened: Node.Mapping {
		var merged: [(key: Node, value: Node)] = []
		var own: [(key: Node, value: Node)] = []

		for pair in self {
			guard pair.key.isMergeKey else {
				own.append(pair)
				continue
			}

			switch pair.value {
			case .mapping(let mapping):
				merged.append(contentsOf: mapping.flattened)
			case .sequence(let sequence):
				// Earlier mappings take precedence, and `value(forKey:)` returns the last matching value
				for case .mapping(let mapping) in sequence.reversed() {
					merged.append(contentsOf: mapping.flattened)
				}
			default:
				break
			}
		}

		return replacingPairs(merged + own)
	}
}

// MARK: - Node.Sequence+Compose

extension Node.Sequence {
	/// Returns a new sequence with the provided nodes, keeping the style of this sequence.
	func replacingNodes(_ nodes: [Node]) -> Node.Sequence {
		Node.Sequence(nodes, tag, style, mark, anchor)
	}
}
