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
		return mapping.compactMap(networkCoder.parse)
	}

	static func parseServices(_ node: Node?, declaredNetworks: [Network]) -> [Service] {
		guard case .mapping(let mapping) = node else { return [] }
		let coder = serviceCoder(declaredNetworks: declaredNetworks, renamedServices: [:])
		return mapping.compactMap(coder.parse)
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
	func patchedServices(_ newServices: [Service], renamedServices: [String: String]) -> Node {
		let coder = Self.serviceCoder(declaredNetworks: networks, renamedServices: renamedServices)

		guard case .mapping(let mapping) = root.value(forKey: Key.services) else {
			return Node(newServices.map(coder.make).map { ($0.key, $0.value) }, .implicit, .block)
		}

		let pairs = Self.patch(Array(mapping), with: newServices, using: coder)
		return .mapping(mapping.replacingPairs(pairs))
	}

	func patchedNetworks(_ newNetworks: [Network]) -> Node? {
		switch root.value(forKey: Key.networks) {
		case .some(.mapping(let mapping)):
			let pairs = Self.patch(Array(mapping), with: newNetworks, using: Self.networkCoder)
			return pairs.isEmpty ? nil : .mapping(mapping.replacingPairs(pairs))
		case .some(let node) where !node.isNullNode:
			// Unknown representation - keep it as-is
			return node
		default:
			guard !newNetworks.isEmpty else { return nil }
			return Node(newNetworks.map(Self.networkCoder.make).map { ($0.key, $0.value) }, .implicit, .block)
		}
	}
}

// MARK: - ComposeDocument+ServiceCoder

extension ComposeDocument {
	/// Coder for top-level `services`.
	///
	/// - Parameters:
	///   - declaredNetworks: Networks declared in the original document.
	///   - renamedServices: Renamed services, keyed by their new name, with their original name as values.
	static func serviceCoder(declaredNetworks: [Network], renamedServices: [String: String]) -> MappingCoder<Service> {
		let renamedOriginalNames = Set(renamedServices.values)

		func originalName(of service: Service) -> String? {
			if let originalName = renamedServices[service.serviceName] {
				return originalName
			}
			if renamedOriginalNames.contains(service.serviceName) {
				// New service, reusing the name of a renamed one
				return nil
			}
			return service.serviceName
		}

		return MappingCoder<Service>(
			parse: { pair in
				guard let name = pair.key.scalarString else { return nil }
				return parseService(name: name, node: pair.value, declaredNetworks: declaredNetworks)
			},
			update: { pair, parsed, new in
				let key: Node = parsed.serviceName == new.serviceName ? pair.key : .plain(normalizedIdentifier(new.serviceName))
				let value = patchService(pair.value, parsed: parsed, new: new, declaredNetworks: declaredNetworks)
				return (key: key, value: value)
			},
			make: { service in
				let value = patchService(
					Node([(Node, Node)](), .implicit, .block),
					parsed: nil,
					new: service,
					declaredNetworks: declaredNetworks
				)
				return (key: .plain(normalizedIdentifier(service.serviceName)), value: value)
			},
			matchers: [{ originalName(of: $0) == $1.serviceName }],
			matchesEqualModels: false
		)
	}

	/// Applies changes between `parsed` and `new` to the service node, leaving everything else untouched.
	static func patchService(_ node: Node, parsed: Service?, new: Service, declaredNetworks: [Network]) -> Node {
		guard case .mapping(var mapping) = node else { return node }
		let flattened = mapping.flattened

		func setScalar<Value: Equatable>(
			_ parsedValue: Value?,
			_ newValue: Value?,
			forKey key: String,
			string: (Value) -> String
		) {
			guard parsedValue != newValue else { return }
			mapping.setValue(newValue.map { .quoted(string($0)) }, forKey: key)
		}

		func setList<Model>(
			_ parsedModels: [Model],
			_ newModels: [Model],
			forKey key: String,
			using coder: ListCoder<Model>
		) {
			guard parsedModels != newModels else { return }
			let patched = patchList(flattened.value(forKey: key), with: newModels, using: coder)
			if patched == nil, mapping.value(forKey: key) == nil, flattened.value(forKey: key) != nil {
				// The value comes from a merged mapping - override it
				mapping.setValue(.emptySequence, forKey: key)
			} else {
				mapping.setValue(patched, forKey: key)
			}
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
			using: serviceNetworksCoder(declaredNetworks: declaredNetworks)
		)

		return .mapping(mapping)
	}
}
