//
//  CreateStackView+ViewModel.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonOSLog
import Foundation
import OSLog
import PortainerKit

// MARK: - CreateStackView+ViewModel

extension CreateStackView {
	/// State of a stack edited in ``CreateStackView`` - shared by the creator and the manual stack file editor.
	@Observable @MainActor
	final class ViewModel {
		private let portainerStore: PortainerStore
		private let logger = Logger(.view(CreateStackView.self))

		var mode: Mode

		private(set) var fetchStackFileTask: Task<Void, Never>?
		/// Error fetching the stack file of the edited stack.
		var fetchStackFileError: Swift.Error?
		/// Error parsing the stack file for the creator.
		var parseStackFileError: Swift.Error?

		var stackID: Stack.ID?
		var stackName = ""
		var stackEnvironment: [KeyValueEntry] = []
		var stackEndpointID: Endpoint.ID?
		var pullImage = false
		/// Server the editor was opened for.
		var serverURL: URL?

		// MARK: Manual

		/// Stack file edited manually.
		var stackFileContent: String?

		var isFileImportSheetPresented = false
		var isTextEditorSheetPresented = false
		var isStackFileContentTargeted = false

		// MARK: Creator

		var services: [Service] = []
		var networks: [Network] = []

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

		var serviceEditorMode: AddOrEdit<Service>?
		var networkEditorMode: AddOrEdit<Network>?
		var environmentEditorMode: AddOrEdit<KeyValueEntry>?

		// MARK: Changes

		/// Edited values the editor started with - used to detect unsaved changes.
		private var initialSnapshot = Snapshot(stackName: "", stackEnvironment: [], stackFileContent: nil, services: [], networks: [])

		private var snapshot: Snapshot {
			.init(
				stackName: stackName,
				stackEnvironment: stackEnvironment,
				stackFileContent: stackFileContent,
				services: services,
				networks: networks
			)
		}

		var hasChanges: Bool {
			snapshot != initialSnapshot
		}

		init(portainerStore: PortainerStore, mode: Mode = .creator) {
			self.portainerStore = portainerStore
			self.serverURL = portainerStore.serverURL
			self.mode = mode
		}

		var shouldCreateNewStack: Bool {
			stackID == nil
		}

		/// Whether the creator's services and networks have been loaded - always `true` for new stacks.
		var isStackFileLoaded: Bool {
			shouldCreateNewStack || baseStackFileContent != nil
		}

		var isFetchingStackFile: Bool {
			fetchStackFileTask != nil
		}

		var canCreateStack: Bool {
			guard !stackName.isReallyEmpty, (stackEndpointID ?? portainerStore.selectedEndpoint?.id) != nil else { return false }

			switch mode {
			case .creator:
				// Don't allow overwriting existing stacks before their stack file is loaded
				return isStackFileLoaded &&
					!services.isEmpty &&
					services.allSatisfy { !$0.serviceName.isReallyEmpty && !$0.image.isReallyEmpty }
			case .manual:
				return !(stackFileContent?.isReallyEmpty ?? true)
			}
		}
	}
}

// MARK: - CreateStackView.ViewModel+Configuration

extension CreateStackView.ViewModel {
	/// Configures the view model for editing an existing stack - its stack file needs to be fetched with ``fetchStackFile(replacingStackFileContent:)``.
	func configure(existingStack stack: Stack) {
		stackID = stack.id
		stackEndpointID = stack.endpointID
		stackName = stack.name
		stackEnvironment = stack.env?.map { .init(key: $0.name, value: $0.value) } ?? []
		initialSnapshot = snapshot
	}

	/// Restores the state from a queued action draft.
	func restore(from draft: QueuedAction.Stack) {
		switch draft {
		case .creator(let draft):
			mode = .creator
			serverURL = draft.serverURL
			stackID = draft.stackID
			stackEndpointID = draft.endpointID
			stackName = draft.name
			stackEnvironment = draft.environment
			pullImage = draft.pullImage
			stackFileContent = draft.stackFileContent
			services = draft.services
			networks = draft.networks
			// The generated stack file contains everything the creator doesn't support - use it as a base
			baseStackFileContent = draft.stackFileContent
			renames = .init()
			setBaseDocument(try? ComposeDocument(yaml: draft.stackFileContent))
		case .manual(let draft):
			mode = .manual
			serverURL = draft.serverURL
			stackID = draft.stackID
			stackEndpointID = draft.endpointID
			stackName = draft.name
			stackEnvironment = draft.environment
			pullImage = draft.pullImage
			stackFileContent = draft.stackFileContent
			loadServices(from: draft.stackFileContent)
		}
		initialSnapshot = snapshot
	}
}

// MARK: - CreateStackView.ViewModel+StackFile

extension CreateStackView.ViewModel {
	/// Fetches the stack file of the edited stack, and loads the creator's services and networks from it (if they weren't loaded yet).
	///
	/// - Parameter replacingStackFileContent: Whether to replace the manually edited stack file, if there's one.
	@discardableResult
	func fetchStackFile(replacingStackFileContent: Bool = false) -> Task<Void, Never>? {
		guard let stackID else { return nil }

		fetchStackFileTask?.cancel()
		let task = Task<Void, Never> {
			defer { self.fetchStackFileTask = nil }
			fetchStackFileError = nil

			do {
				let fetchedStackFileContent = try await portainerStore.fetchStackFile(stackID: stackID)
				try Task.checkCancellation()

				if replacingStackFileContent || stackFileContent == nil {
					stackFileContent = fetchedStackFileContent
					initialSnapshot.stackFileContent = fetchedStackFileContent
				}
				if baseStackFileContent == nil {
					loadServices(from: fetchedStackFileContent)
				}
			} catch is CancellationError {
				return
			} catch {
				fetchStackFileError = error
			}
		}
		fetchStackFileTask = task
		return task
	}

	/// Loads the creator's services and networks from the stack file, using it as a base for the generated stack file.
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

	/// Loads the creator's services and networks, keeping the error for the creator if the stack file can't be parsed.
	private func loadServices(from stackFileContent: String) {
		parseStackFileError = nil
		do {
			try loadStackFile(stackFileContent)
		} catch {
			parseStackFileError = error
		}
	}

	/// Imports the stack file at `url` for editing it manually.
	@discardableResult
	func importStackFile(at url: URL, securityScopedResource: Bool) throws -> String {
		do {
			let string = try Self.readStackFile(at: url, securityScopedResource: securityScopedResource)
			self.stackFileContent = string
			return string
		} catch {
			logger.error("Failed to import stack file: \(error.localizedDescription, privacy: .public)")
			throw error
		}
	}

	/// Reads the stack file - call it while the URL is still valid (e.g. inside the item provider's callback).
	nonisolated static func readStackFile(at url: URL, securityScopedResource: Bool) throws -> String {
		if securityScopedResource {
			guard url.startAccessingSecurityScopedResource() else {
				throw Error.unableToAccessFile
			}
		}
		defer {
			if securityScopedResource {
				url.stopAccessingSecurityScopedResource()
			}
		}

		let data = try Data(contentsOf: url)
		guard let string = String(data: data, encoding: .utf8) else {
			throw Error.unableToReadFile
		}
		return string
	}
}

// MARK: - CreateStackView.ViewModel+Creator

extension CreateStackView.ViewModel {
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

	/// Whether any service uses the network.
	func isNetworkUsed(_ network: Network) -> Bool {
		services.contains { $0.networks.contains { $0.id == network.id } }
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
}

// MARK: - CreateStackView.ViewModel+Submission

extension CreateStackView.ViewModel {
	/// Returns the queued action draft for the current mode.
	func actionDraft(pullImage: Bool) throws -> QueuedAction.Stack? {
		guard let endpointID = stackEndpointID ?? portainerStore.selectedEndpoint?.id else { return nil }

		switch mode {
		case .creator:
			return .creator(.init(
				serverURL: serverURL,
				stackID: stackID,
				endpointID: endpointID,
				name: stackName,
				environment: stackEnvironment,
				services: services,
				networks: networks,
				stackFileContent: try generateStackFileContent(),
				pullImage: pullImage
			))
		case .manual:
			guard let stackFileContent else { return nil }
			return .manual(.init(
				serverURL: serverURL,
				stackID: stackID,
				endpointID: endpointID,
				name: stackName,
				stackFileContent: stackFileContent,
				environment: stackEnvironment,
				pullImage: pullImage
			))
		}
	}
}

// MARK: - CreateStackView.ViewModel+Snapshot

private extension CreateStackView.ViewModel {
	struct Snapshot: Equatable {
		var stackName: String
		var stackEnvironment: [KeyValueEntry]
		var stackFileContent: String?
		var services: [Service]
		var networks: [Network]
	}
}

// MARK: - CreateStackView.ViewModel+Error

extension CreateStackView.ViewModel {
	enum Error: LocalizedError {
		case unableToAccessFile
		case unableToReadFile

		var errorDescription: String? {
			switch self {
			case .unableToAccessFile:
				String(localized: "CreateStackView.ViewModel.Error.UnableToAccessFile")
			case .unableToReadFile:
				String(localized: "CreateStackView.ViewModel.Error.UnableToReadFile")
			}
		}
	}
}
