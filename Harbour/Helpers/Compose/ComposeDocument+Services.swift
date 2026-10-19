//
//  ComposeDocument+Services.swift
//  Harbour
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import Yams

// MARK: - ComposeDocument+Parsing

extension ComposeDocument {
	static func parseNetworks(_ node: Node?) -> [Network] {
		guard case .mapping(let mapping) = node else { return [] }
		return mapping.compactMap(networkCoder().parse)
	}

	static func parseServices(_ node: Node?, declaredNetworks: [Network]) -> [Service] {
		guard case .mapping(let mapping) = node else { return [] }
		return mapping.compactMap(serviceCoder(declaredNetworks: declaredNetworks, renames: .init()).parse)
	}

	/// Parses a single service.
	///
	/// Services without an `image` (e.g. built from source) are unsupported.
	static func parseService(name: String, node: Node, declaredNetworks: [Network]) -> Service? {
		guard case .mapping(let ownMapping) = node else { return nil }
		let mapping = ownMapping.flattened

		guard let image = mapping.value(forKey: Key.image)?.scalarString, !image.isEmpty else { return nil }

		return Service(
			serviceName: name,
			containerName: mapping.value(forKey: Key.containerName)?.scalarString,
			image: image,
			environment: parseList(mapping.value(forKey: Key.environment), using: keyValueCoder),
			labels: parseList(mapping.value(forKey: Key.labels), using: keyValueCoder),
			volumes: parseList(mapping.value(forKey: Key.volumes), using: volumeCoder),
			ports: parseList(mapping.value(forKey: Key.ports), using: portCoder),
			networks: parseList(
				mapping.value(forKey: Key.networks),
				using: serviceNetworksCoder(declaredNetworks: declaredNetworks)
			),
			networkMode: mapping.value(forKey: Key.networkMode)?.scalarString.flatMap(Service.NetworkMode.init(rawValue:)),
			restartPolicy: mapping.value(forKey: Key.restart)?.scalarString.flatMap(parseRestartPolicy)
		)
	}

	/// Parses the restart policy - `on-failure[:max-retries]` is represented as ``Service/RestartPolicy/onFailure``.
	static func parseRestartPolicy(_ string: String) -> Service.RestartPolicy? {
		if string.hasPrefix("\(Service.RestartPolicy.onFailure.rawValue):") {
			return .onFailure
		}
		return Service.RestartPolicy(rawValue: string)
	}
}

// MARK: - ComposeDocument+Patching

extension ComposeDocument {
	func patchedServices(_ newServices: [Service], renames: Renames) -> Node {
		let coder = Self.serviceCoder(declaredNetworks: networks, renames: renames)

		guard case .mapping(let mapping) = root.value(forKey: Key.services) else {
			return Node(newServices.map(coder.make).map { ($0.key, $0.value) }, .implicit, .block)
		}

		let pairs = Self.patch(Array(mapping), with: newServices, using: coder)
		return .mapping(mapping.replacingPairs(Self.removingDuplicateKeys(pairs)))
	}

	func patchedNetworks(_ newNetworks: [Network], renames: Renames) -> Node? {
		let coder = Self.networkCoder(renamedNetworks: renames.networks)
		switch root.value(forKey: Key.networks) {
		case .some(.mapping(let mapping)):
			let pairs = Self.removingDuplicateKeys(Self.patch(Array(mapping), with: newNetworks, using: coder))
			return pairs.isEmpty ? nil : .mapping(mapping.replacingPairs(pairs))
		case .some(let node) where !node.isNullNode:
			// Unknown representation - keep it as-is
			return node
		default:
			guard !newNetworks.isEmpty else { return nil }
			return Node(newNetworks.map(coder.make).map { ($0.key, $0.value) }, .implicit, .block)
		}
	}

	/// Returns top-level `volumes` declaring every named volume used by the services - existing entries are kept as-is.
	func patchedVolumes(for newServices: [Service]) -> Node? {
		let node = root.value(forKey: Key.volumes)
		var mapping: Node.Mapping
		switch node {
		case .some(.mapping(let existing)):
			mapping = existing
		case .some(let node) where !node.isNullNode:
			// Unknown representation - keep it as-is
			return node
		default:
			mapping = Node.Mapping([], .implicit, .block)
		}

		let pathPrefixes = ["/", ".", "~", "$"]
		let names = newServices
			.flatMap(\.volumes)
			.map { Self.normalizedValue($0.source) }
			.filter { name in !name.isEmpty && !pathPrefixes.contains { name.hasPrefix($0) } }
		for name in names where mapping.value(forKey: name) == nil {
			mapping.setValue(.emptyMapping, forKey: name)
		}

		return mapping.isEmpty ? node : .mapping(mapping)
	}
}

// MARK: - ComposeDocument+ServiceCoder

extension ComposeDocument {
	/// Coder for top-level `services`.
	///
	/// - Parameters:
	///   - declaredNetworks: Networks declared in the original document.
	///   - renames: Services and networks renamed since the original document.
	static func serviceCoder(declaredNetworks: [Network], renames: Renames) -> MappingCoder<Service> {
		MappingCoder<Service>(
			parse: { pair in
				guard let name = pair.key.scalarString else { return nil }
				return parseService(name: name, node: pair.value, declaredNetworks: declaredNetworks)
			},
			update: { pair, parsed, new in
				let key: Node = parsed.serviceName == new.serviceName ? pair.key : .plain(normalizedIdentifier(new.serviceName))
				let value = patchService(pair.value, parsed: parsed, new: new, declaredNetworks: declaredNetworks, renames: renames)
				return (key: key, value: value)
			},
			make: { service in
				let value = patchService(
					Node([(Node, Node)](), .implicit, .block),
					parsed: nil,
					new: service,
					declaredNetworks: declaredNetworks,
					renames: renames
				)
				return (key: .plain(normalizedIdentifier(service.serviceName)), value: value)
			},
			matchers: [{ originalName(of: $0.serviceName, renames: renames.services) == $1.serviceName }],
			matchesEqualModels: false
		)
	}

	/// Applies changes between `parsed` and `new` to the service node, leaving everything else untouched.
	static func patchService(
		_ node: Node,
		parsed: Service?,
		new: Service,
		declaredNetworks: [Network],
		renames: Renames
	) -> Node {
		guard case .mapping(var mapping) = node else { return node }
		let flattened = mapping.flattened

		/// Sets the value - if it's removed, but also present in a merged mapping (`<<`), overrides it with `removedValue`.
		func setValue(_ value: Node?, forKey key: String, removedValue: Node) {
			mapping.setValue(value, forKey: key)
			if value == nil, mapping.flattened.value(forKey: key) != nil {
				mapping.setValue(removedValue, forKey: key)
			}
		}

		func setScalar<Value: Equatable>(
			_ parsedValue: Value?,
			_ newValue: Value?,
			forKey key: String,
			string: (Value) -> String
		) {
			guard parsedValue != newValue else { return }
			setValue(newValue.map { .quoted(string($0)) }, forKey: key, removedValue: .plain("null"))
		}

		func setList<Model>(
			_ parsedModels: [Model],
			_ newModels: [Model],
			forKey key: String,
			using coder: ListCoder<Model>
		) {
			guard parsedModels != newModels else { return }
			let patched = patchList(flattened.value(forKey: key), with: newModels, using: coder)
			setValue(patched, forKey: key, removedValue: .emptySequence)
		}

		let newContainerName = new.containerName.flatMap { normalizedValue($0).isEmpty ? nil : $0 }

		setScalar(parsed?.image, new.image, forKey: Key.image, string: normalizedIdentifier)
		setScalar(parsed?.containerName, newContainerName, forKey: Key.containerName, string: normalizedValue)
		setScalar(parsed?.networkMode, new.networkMode, forKey: Key.networkMode, string: \.rawValue)
		setScalar(parsed?.restartPolicy, new.restartPolicy, forKey: Key.restart, string: \.rawValue)

		setList(parsed?.environment ?? [], new.environment, forKey: Key.environment, using: keyValueCoder)
		setList(parsed?.labels ?? [], new.labels, forKey: Key.labels, using: keyValueCoder)
		setList(parsed?.volumes ?? [], new.volumes, forKey: Key.volumes, using: volumeCoder)
		setList(parsed?.ports ?? [], new.ports, forKey: Key.ports, using: portCoder)
		setList(
			parsed?.networks ?? [],
			new.networks,
			forKey: Key.networks,
			using: serviceNetworksCoder(declaredNetworks: declaredNetworks, renamedNetworks: renames.networks)
		)

		return .mapping(mapping)
	}
}
