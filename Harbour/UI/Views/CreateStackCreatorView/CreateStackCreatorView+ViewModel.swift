//
//  CreateStackCreatorView+ViewModel.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
import OSLog
import PortainerKit

// MARK: - CreateStackCreatorView+ViewModel

extension CreateStackCreatorView {
	@Observable @MainActor
	final class ViewModel {
		private let portainerStore: PortainerStore

		private(set) var createStackError: Swift.Error?

		private(set) var fetchStackFileTask: Task<Void, Never>?
		private(set) var fetchStackFileError: Swift.Error?

		var stackID: Stack.ID?
		var stackName = ""
		var stackEnvironment: [KeyValueEntry] = []

		var services: [Service] = []
		var networks: [Network] = []
		var actionID: ActionQueue.Action.ID?
		var stackEndpointID: Endpoint.ID?
		var pullImage = false
		var isSubmitting = false

		/// Stack file that ``services`` and ``networks`` were loaded from.
		///
		/// Used as a base when generating the stack file, so that anything unsupported by the creator is preserved.
		private(set) var baseStackFileContent: String?

		/// Renamed services, keyed by their new name, with their name in ``baseStackFileContent`` as values.
		@ObservationIgnored
		private var renamedServices: [Service.ID: Service.ID] = [:]

		init(portainerStore: PortainerStore) {
			self.portainerStore = portainerStore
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

		var isLoading: Bool {
			isSubmitting
		}

		var serviceEditorMode: AddOrEdit<Service>?
		var networkEditorMode: AddOrEdit<Network>?
		var environmentEditorMode: AddOrEdit<KeyValueEntry>?

		/// Saves the service, replacing the service with `originalID` if provided.
		func saveService(_ service: Service, replacing originalID: Service.ID? = nil) {
			if let originalID, let index = services.firstIndex(where: { $0.id == originalID }) {
				services[index] = service

				if originalID != service.id {
					let baseName = renamedServices.removeValue(forKey: originalID) ?? originalID
					if baseName != service.id {
						renamedServices[service.id] = baseName
					}
				}
			} else if let index = services.firstIndex(where: { $0.id == service.id }) {
				services[index] = service
			} else {
				services.append(service)
			}
		}

		func removeService(_ service: Service) {
			if let index = services.firstIndex(where: { $0.id == service.id }) {
				services.remove(at: index)
			}
			renamedServices.removeValue(forKey: service.id)
		}

		func saveNetwork(_ network: Network) {
			if let index = networks.firstIndex(where: { $0.id == network.id }) {
				networks[index] = network
			} else {
				networks.append(network)
			}
		}

		func removeNetwork(_ network: Network) {
			if let index = networks.firstIndex(where: { $0.id == network.id }) {
				networks.remove(at: index)
			}
		}

		func editEnvironmentEntry(old oldEntry: KeyValueEntry?, new newEntry: KeyValueEntry?) {
			if let oldEntry, let newEntry {
				if let oldIndex = stackEnvironment.firstIndex(of: oldEntry) {
					stackEnvironment[oldIndex] = newEntry
				} else {
					stackEnvironment.append(newEntry)
				}
			} else if let oldEntry, newEntry == nil {
				if let oldIndex = stackEnvironment.firstIndex(of: oldEntry) {
					stackEnvironment.remove(at: oldIndex)
				}
			} else if oldEntry == nil, let newEntry {
				stackEnvironment.append(newEntry)
			}
		}

		/// Configures the view model for editing an existing stack - its stack file needs to be fetched with ``fetchStackFile()``.
		func configure(existingStack stack: Stack) {
			stackID = stack.id
			stackEndpointID = stack.endpointID
			stackName = stack.name
			stackEnvironment = stack.env?.map { .init(key: $0.name, value: $0.value) } ?? []
		}

		/// Restores the state from a queued action draft.
		func restore(from draft: QueuedAction.Stack.Creator, actionID: ActionQueue.Action.ID?) {
			self.actionID = actionID
			stackID = draft.stackID
			stackEndpointID = draft.endpointID
			stackName = draft.name
			stackEnvironment = draft.environment
			services = draft.services
			networks = draft.networks
			pullImage = draft.pullImage
			// The generated stack file contains everything the creator doesn't support - use it as a base
			baseStackFileContent = draft.stackFileContent
			renamedServices = [:]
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
			renamedServices = [:]
		}

		/// Generates the stack file, applying changes to ``baseStackFileContent`` (if available).
		func generateStackFileContent() throws -> String {
			let document = try baseStackFileContent.map { try ComposeDocument(yaml: $0) } ?? ComposeDocument()
			return try document.yaml(
				services: services,
				networks: networks,
				renamedServices: renamedServices
			)
		}

		func actionDraft(pullImage: Bool) throws -> QueuedAction.Stack.Creator? {
			guard let endpointID = stackEndpointID ?? portainerStore.selectedEndpoint?.id else { return nil }
			return .init(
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

		func handleCreateStackError(_ error: Swift.Error) {
			Task {
				createStackError = error
				try? await Task.sleep(for: .seconds(Constants.errorDismissTimeout))
				createStackError = nil
			}
		}
	}
}
