//
//  CreateStackView.CreatorSection+ViewModel.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import PortainerKit

// MARK: - CreateStackView.CreatorSection+ViewModel

extension CreateStackView.CreatorSection {
	@Observable @MainActor
	final class ViewModel {
		private let portainerStore: PortainerStore

		private(set) var fetchStackFileTask: Task<Void, Never>?
		var fetchStackFileError: Swift.Error?

		var stackID: Stack.ID?
		var stackName = ""
		var stackEnvironment: [KeyValueEntry] = []

		var services: [Service] = []
		var networks: [Network] = []
		var stackEndpointID: Endpoint.ID?
		var pullImage = false
		/// Server the editor was opened for.
		var serverURL: URL?

		/// Stack file that ``services`` and ``networks`` were loaded from.
		///
		/// Used as a base when generating the stack file, so that anything unsupported by the creator is preserved.
		private(set) var baseStackFileContent: String?

		/// Services and networks renamed since ``baseStackFileContent`` was loaded.
		@ObservationIgnored
		private var renames = ComposeDocument.Renames()

		/// Names of services and networks in ``baseStackFileContent`` that the creator can't represent.
		@ObservationIgnored
		private var hiddenServiceNames: Set<String> = []
		@ObservationIgnored
		private var hiddenNetworkNames: Set<String> = []

		/// Whether ``baseStackFileContent`` has comments or anchors, which are lost when it's changed.
		@ObservationIgnored
		private var baseLosesFormatting = false

		/// Pull image option of a submission waiting for confirming that comments and anchors will be lost.
		var formattingLossConfirmationPullImage: Bool?
		var isFormattingLossConfirmed = false

		/// Edited values the creator started with - used to detect unsaved changes.
		private var initialSnapshot = Snapshot(stackName: "", stackEnvironment: [], services: [], networks: [])

		private var snapshot: Snapshot {
			.init(stackName: stackName, stackEnvironment: stackEnvironment, services: services, networks: networks)
		}

		var hasChanges: Bool {
			snapshot != initialSnapshot
		}

		init(portainerStore: PortainerStore) {
			self.portainerStore = portainerStore
			self.serverURL = portainerStore.serverURL
		}

		var shouldCreateNewStack: Bool {
			stackID == nil
		}

		/// Whether the stack file of the edited stack has been loaded - always `true` for new stacks.
		var isStackFileLoaded: Bool {
			shouldCreateNewStack || baseStackFileContent != nil
		}

		var isFetchingStackFile: Bool {
			fetchStackFileTask != nil
		}

		var canCreateStack: Bool {
			// Don't allow overwriting existing stacks before their stack file is loaded
			isStackFileLoaded &&
			!stackName.isReallyEmpty &&
			!services.isEmpty &&
			services.allSatisfy { !$0.serviceName.isReallyEmpty && !$0.image.isReallyEmpty } &&
			(stackEndpointID ?? portainerStore.selectedEndpoint?.id) != nil
		}

		var serviceEditorMode: AddOrEdit<Service>?
		var networkEditorMode: AddOrEdit<Network>?
		var environmentEditorMode: AddOrEdit<KeyValueEntry>?

		/// Whether the name is used by another service, including ones hidden in the creator.
		func isServiceNameTaken(_ name: String, excluding originalID: Service.ID?) -> Bool {
			let name = ComposeDocument.normalizedIdentifier(name)
			return hiddenServiceNames.contains(name) || services.contains { $0.id != originalID && $0.serviceName == name }
		}

		/// Whether the name is used by another network, including ones hidden in the creator.
		func isNetworkNameTaken(_ name: String, excluding originalID: Network.ID?) -> Bool {
			let name = ComposeDocument.normalizedIdentifier(name)
			return hiddenNetworkNames.contains(name) || networks.contains { $0.id != originalID && $0.name == name }
		}

		/// Saves the service, replacing the service with `originalID` (or its own ID) if it exists.
		func saveService(_ service: Service, replacing originalID: Service.ID? = nil) {
			let originalID = originalID ?? service.id
			if let index = services.firstIndex(where: { $0.id == originalID }) {
				services[index] = service
				ComposeDocument.Renames.track(&renames.services, from: originalID, to: service.id)
			} else {
				services.append(service)
			}
		}

		func removeService(_ service: Service) {
			if let index = services.firstIndex(where: { $0.id == service.id }) {
				services.remove(at: index)
			}
			renames.services.removeValue(forKey: service.id)
		}

		/// Saves the network, replacing the network with `originalID` (or its own ID) if it exists - in services too.
		func saveNetwork(_ network: Network, replacing originalID: Network.ID? = nil) {
			let originalID = originalID ?? network.id
			guard let index = networks.firstIndex(where: { $0.id == originalID }) else {
				networks.append(network)
				return
			}

			networks[index] = network
			ComposeDocument.Renames.track(&renames.networks, from: originalID, to: network.id)
			for serviceIndex in services.indices {
				if let networkIndex = services[serviceIndex].networks.firstIndex(where: { $0.id == originalID }) {
					services[serviceIndex].networks[networkIndex] = network
				}
			}
		}

		/// Removes the network - from services too, as they can't use undeclared networks.
		func removeNetwork(_ network: Network) {
			networks.removeAll { $0.id == network.id }
			for serviceIndex in services.indices {
				services[serviceIndex].removeNetwork(network)
			}
			renames.networks.removeValue(forKey: network.id)
		}

		/// Configures the view model for editing an existing stack - its stack file needs to be fetched with ``fetchStackFile()``.
		func configure(existingStack stack: Stack) {
			configure(
				stackID: stack.id,
				endpointID: stack.endpointID,
				name: stack.name,
				environment: stack.env?.map { .init(key: $0.name, value: $0.value) } ?? []
			)
		}

		/// Configures the stack the view model edits, without loading its services and networks.
		func configure(stackID: Stack.ID?, endpointID: Endpoint.ID?, name: String, environment: [KeyValueEntry]) {
			self.stackID = stackID
			stackEndpointID = endpointID
			stackName = name
			stackEnvironment = environment
			initialSnapshot = snapshot
		}

		/// Restores the state from a queued action draft.
		func restore(from draft: QueuedAction.Stack.Creator) {
			serverURL = draft.serverURL
			stackID = draft.stackID
			stackEndpointID = draft.endpointID
			stackName = draft.name
			stackEnvironment = draft.environment
			services = draft.services
			networks = draft.networks
			pullImage = draft.pullImage
			// The generated stack file contains everything the creator doesn't support - use it as a base
			baseStackFileContent = draft.stackFileContent
			renames = .init()
			setBaseDocument(try? ComposeDocument(yaml: draft.stackFileContent))
			initialSnapshot = snapshot
		}

		/// Fetches the stack file of the edited stack, and loads its services and networks.
		@discardableResult
		func fetchStackFile() -> Task<Void, Never>? {
			guard let stackID else { return nil }

			fetchStackFileTask?.cancel()
			let task = Task<Void, Never> {
				defer { self.fetchStackFileTask = nil }
				fetchStackFileError = nil

				do {
					let stackFileContent = try await portainerStore.fetchStackFile(stackID: stackID)
					try Task.checkCancellation()
					try loadStackFile(stackFileContent)
				} catch is CancellationError {
					return
				} catch {
					fetchStackFileError = error
				}
			}
			fetchStackFileTask = task
			return task
		}

		/// Loads services and networks from the stack file, using it as a base for the generated stack file.
		func loadStackFile(_ stackFileContent: String) throws {
			let document = try ComposeDocument(yaml: stackFileContent)
			baseStackFileContent = stackFileContent
			services = document.services
			networks = document.networks
			renames = .init()
			setBaseDocument(document)
			initialSnapshot.services = services
			initialSnapshot.networks = networks
		}

		private func setBaseDocument(_ document: ComposeDocument?) {
			hiddenServiceNames = document.map { $0.serviceNames.subtracting($0.services.map(\.serviceName)) } ?? []
			hiddenNetworkNames = document.map { $0.networkNames.subtracting($0.networks.map(\.name)) } ?? []
			baseLosesFormatting = document?.losesFormatting ?? false
		}

		/// Whether saving `stackFileContent` loses comments or anchors of ``baseStackFileContent``.
		func losesFormatting(saving stackFileContent: String) -> Bool {
			baseLosesFormatting && stackFileContent != baseStackFileContent
		}

		/// Generates the stack file, applying changes to ``baseStackFileContent`` (if available).
		func generateStackFileContent() throws -> String {
			let document = try baseStackFileContent.map { try ComposeDocument(yaml: $0) } ?? ComposeDocument()
			return try document.yaml(
				services: services,
				networks: networks,
				renames: renames
			)
		}

		func actionDraft(pullImage: Bool) throws -> QueuedAction.Stack.Creator? {
			guard let endpointID = stackEndpointID ?? portainerStore.selectedEndpoint?.id else { return nil }
			return .init(
				serverURL: serverURL,
				stackID: stackID,
				endpointID: endpointID,
				name: stackName,
				environment: stackEnvironment,
				services: services,
				networks: networks,
				stackFileContent: try generateStackFileContent(),
				pullImage: pullImage
			)
		}
	}
}

// MARK: - CreateStackView.CreatorSection.ViewModel+Snapshot

private extension CreateStackView.CreatorSection.ViewModel {
	struct Snapshot: Equatable {
		var stackName: String
		var stackEnvironment: [KeyValueEntry]
		var services: [Service]
		var networks: [Network]
	}
}
