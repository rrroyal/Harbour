//
//  ComposeDocument+Coders.swift
//  Harbour
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import Yams

// MARK: - ComposeDocument+KeyValueEntry

extension ComposeDocument {
	/// Coder for `environment` and `labels` - either `["KEY=value"]` or `{KEY: value}`.
	///
	/// Entries without a value (`KEY` or `KEY:`) are unsupported, as they have a different meaning than an empty value.
	static var keyValueCoder: ListCoder<KeyValueEntry> {
		let sameKey: (KeyValueEntry, KeyValueEntry) -> Bool = { $0.key == $1.key }

		func string(for entry: KeyValueEntry) -> String {
			"\(normalizedIdentifier(entry.key))=\(normalizedValue(entry.value))"
		}

		let sequence = SequenceCoder<KeyValueEntry>(
			parse: { node in
				guard let string = node.scalarString, let separator = string.firstIndex(of: "=") else { return nil }
				return KeyValueEntry(
					key: String(string[..<separator]),
					value: String(string[string.index(after: separator)...])
				)
			},
			update: { _, _, new in .quoted(string(for: new)) },
			make: { .quoted(string(for: $0)) },
			matchers: [sameKey]
		)

		let mapping = MappingCoder<KeyValueEntry>(
			parse: { pair in
				guard let key = pair.key.scalarString, let value = pair.value.scalarString else { return nil }
				return KeyValueEntry(key: key, value: value)
			},
			update: { pair, parsed, new in
				let key: Node = parsed.key == new.key ? pair.key : .plain(normalizedIdentifier(new.key))
				return (key: key, value: .quoted(normalizedValue(new.value)))
			},
			make: { (key: .plain(normalizedIdentifier($0.key)), value: .quoted(normalizedValue($0.value))) },
			matchers: [sameKey]
		)

		return .init(sequence: sequence, mapping: mapping)
	}
}

// MARK: - ComposeDocument+Volume

extension ComposeDocument {
	/// Coder for service `volumes` - either the short (`source:target[:mode]`) or the long syntax (`{source, target, ...}`).
	///
	/// Volumes without a source (anonymous volumes, `tmpfs`) are unsupported.
	/// Access modes and additional long syntax options are preserved.
	static var volumeCoder: ListCoder<Service.Volume> {
		func components(of string: String) -> (source: String, target: String, mode: String?)? {
			let parts = string.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
			guard (2...3).contains(parts.count), !parts[0].isEmpty, !parts[1].isEmpty else { return nil }
			return (parts[0], parts[1], parts.count == 3 ? parts[2] : nil)
		}

		func string(for volume: Service.Volume, mode: String? = nil) -> String {
			let base = "\(normalizedValue(volume.source)):\(normalizedValue(volume.target))"
			return if let mode { "\(base):\(mode)" } else { base }
		}

		let sequence = SequenceCoder<Service.Volume>(
			parse: { node in
				switch node {
				case .scalar:
					guard let string = node.scalarString, let components = components(of: string) else { return nil }
					return .init(source: components.source, target: components.target)
				case .mapping(let mapping):
					guard let source = mapping.value(forKey: Key.source)?.scalarString, !source.isEmpty,
						  let target = mapping.value(forKey: Key.target)?.scalarString, !target.isEmpty else {
						return nil
					}
					return .init(source: source, target: target)
				default:
					return nil
				}
			},
			update: { node, _, new in
				switch node {
				case .mapping(var mapping):
					mapping.setValue(.quoted(normalizedValue(new.source)), forKey: Key.source)
					mapping.setValue(.quoted(normalizedValue(new.target)), forKey: Key.target)
					return .mapping(mapping)
				default:
					let mode = node.scalarString.flatMap(components(of:))?.mode
					return .quoted(string(for: new, mode: mode))
				}
			},
			make: { .quoted(string(for: $0)) },
			matchers: [
				{ $0.target == $1.target },
				{ $0.source == $1.source },
				// Pair the remaining edited volumes in order, so their access modes and options are kept
				{ _, _ in true }
			]
		)

		return .init(sequence: sequence, mapping: nil)
	}
}

// MARK: - ComposeDocument+PortEntry

extension ComposeDocument {
	/// Coder for service `ports` - either the short (`[host_ip:]host:container[/protocol]`) or the long syntax (`{target, published, ...}`).
	///
	/// Ports without a published port, port ranges and interpolated values are unsupported.
	/// Host IPs and additional long syntax options are preserved.
	static var portCoder: ListCoder<Service.PortEntry> {
		typealias PortEntry = Service.PortEntry

		func components(of string: String) -> (hostIP: String, port: PortEntry)? {
			var spec = Substring(string)
			var proto: PortEntry.Proto = .tcp

			if let slash = spec.lastIndex(of: "/") {
				guard let parsedProto = PortEntry.Proto(rawValue: spec[spec.index(after: slash)...].lowercased()) else { return nil }
				proto = parsedProto
				spec = spec[..<slash]
			}

			var hostIP = ""
			if spec.hasPrefix("["), let bracket = spec.range(of: "]:") {
				// IPv6 - `[::1]:8080:80`
				hostIP = String(spec[..<bracket.upperBound])
				spec = spec[bracket.upperBound...]
			}

			var parts = spec.split(separator: ":", omittingEmptySubsequences: false)
			guard parts.count >= 2 else { return nil }

			let containerPort = parts.removeLast()
			let hostPort = parts.removeLast()
			if !parts.isEmpty {
				guard hostIP.isEmpty else { return nil }
				hostIP = parts.joined(separator: ":") + ":"
			}

			guard let hostPort = UInt16(hostPort), let containerPort = UInt16(containerPort) else { return nil }
			return (hostIP, PortEntry(hostPort: hostPort, containerPort: containerPort, proto: proto))
		}

		func string(for port: PortEntry, hostIP: String = "") -> String {
			let protoSuffix = port.proto == .tcp ? "" : "/\(port.proto.rawValue)"
			return "\(hostIP)\(port.hostPort):\(port.containerPort)\(protoSuffix)"
		}

		let sequence = SequenceCoder<PortEntry>(
			parse: { node in
				switch node {
				case .scalar:
					return node.scalarString.flatMap(components(of:))?.port
				case .mapping(let mapping):
					guard let target = mapping.value(forKey: Key.target)?.scalarString.flatMap(UInt16.init),
						  let published = mapping.value(forKey: Key.published)?.scalarString.flatMap(UInt16.init) else {
						return nil
					}
					let proto: PortEntry.Proto
					if let protoString = mapping.value(forKey: Key.protocol)?.scalarString {
						guard let parsedProto = PortEntry.Proto(rawValue: protoString.lowercased()) else { return nil }
						proto = parsedProto
					} else {
						proto = .tcp
					}
					return PortEntry(hostPort: published, containerPort: target, proto: proto)
				default:
					return nil
				}
			},
			update: { node, parsed, new in
				switch node {
				case .mapping(var mapping):
					mapping.setValue(.plain(String(new.containerPort)), forKey: Key.target)
					mapping.setValue(.quoted(String(new.hostPort)), forKey: Key.published)
					if new.proto != parsed.proto {
						mapping.setValue(.plain(new.proto.rawValue), forKey: Key.protocol)
					}
					return .mapping(mapping)
				default:
					let hostIP = node.scalarString.flatMap(components(of:))?.hostIP ?? ""
					return .quoted(string(for: new, hostIP: hostIP))
				}
			},
			make: { .quoted(string(for: $0)) },
			matchers: [
				{ $0.containerPort == $1.containerPort && $0.proto == $1.proto },
				{ $0.hostPort == $1.hostPort && $0.proto == $1.proto },
				// Pair the remaining edited ports in order, so their host IPs and options are kept
				{ _, _ in true }
			]
		)

		return .init(sequence: sequence, mapping: nil)
	}
}

// MARK: - ComposeDocument+ServiceNetworks

extension ComposeDocument {
	/// Coder for service `networks` - either `[name]` or `{name: {...}}`.
	///
	/// Networks that aren't declared in the top-level `networks` (e.g. `default`) are unsupported.
	/// Per-service network options (aliases, addresses etc.) are preserved.
	static func serviceNetworksCoder(declaredNetworks: [Network], renamedNetworks: [String: String] = [:]) -> ListCoder<Network> {
		let sameName: (Network, Network) -> Bool = { originalName(of: $0.name, renames: renamedNetworks) == $1.name }

		func declaredNetwork(named name: String?) -> Network? {
			guard let name else { return nil }
			return declaredNetworks.first { $0.name == name }
		}

		let sequence = SequenceCoder<Network>(
			parse: { declaredNetwork(named: $0.scalarString) },
			update: { _, _, new in .plain(normalizedIdentifier(new.name)) },
			make: { .plain(normalizedIdentifier($0.name)) },
			matchers: [sameName],
			matchesEqualModels: false
		)

		let mapping = MappingCoder<Network>(
			parse: { declaredNetwork(named: $0.key.scalarString) },
			update: { pair, parsed, new in
				let key: Node = parsed.name == new.name ? pair.key : .plain(normalizedIdentifier(new.name))
				return (key: key, value: pair.value)
			},
			make: { (key: .plain(normalizedIdentifier($0.name)), value: .emptyMapping) },
			matchers: [sameName],
			matchesEqualModels: false
		)

		return .init(sequence: sequence, mapping: mapping)
	}
}

// MARK: - ComposeDocument+Networks

extension ComposeDocument {
	/// Coder for top-level `networks` - `{name: {external: true, ...}}`.
	///
	/// Network options other than `external` (driver, IPAM etc.) are preserved.
	static func networkCoder(renamedNetworks: [String: String] = [:]) -> MappingCoder<Network> {
		func isExternal(_ node: Node?) -> Bool {
			switch node {
			case .some(.mapping):
				// Legacy syntax - `external: { name: ... }`
				true
			case .some(let node):
				node.bool ?? false
			case .none:
				false
			}
		}

		func externalValue(for network: Network) -> Node {
			network.external ? Node([(Node.plain(Key.external), Node.plain("true"))], .implicit, .block) : .emptyMapping
		}

		return MappingCoder<Network>(
			parse: { pair in
				guard let name = pair.key.scalarString else { return nil }
				switch pair.value {
				case .mapping(let mapping):
					return Network(name: name, external: isExternal(mapping.flattened.value(forKey: Key.external)))
				case let value where value.isNullNode:
					return Network(name: name, external: false)
				default:
					return nil
				}
			},
			update: { pair, parsed, new in
				let key: Node = parsed.name == new.name ? pair.key : .plain(normalizedIdentifier(new.name))
				guard parsed.external != new.external else {
					return (key: key, value: pair.value)
				}

				guard case .mapping(var mapping) = pair.value else {
					return (key: key, value: externalValue(for: new))
				}

				mapping.setValue(new.external ? .plain("true") : nil, forKey: Key.external)
				if mapping.isEmpty {
					return (key: key, value: .emptyMapping)
				}
				return (key: key, value: .mapping(mapping))
			},
			make: { (key: .plain(normalizedIdentifier($0.name)), value: externalValue(for: $0)) },
			matchers: [{ originalName(of: $0.name, renames: renamedNetworks) == $1.name }],
			matchesEqualModels: false
		)
	}
}
