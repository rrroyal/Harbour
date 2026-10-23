//
//  CreateStackView.ManualSection+ViewModel.swift
//  Harbour
//
//  Created by royal on 14/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonOSLog
import Foundation
import OSLog
import PortainerKit

// MARK: - CreateStackView.ManualSection+ViewModel

extension CreateStackView.ManualSection {
	@Observable @MainActor
	final class ViewModel {
		private let portainerStore: PortainerStore

		private(set) var fetchStackFileTask: Task<Void, Swift.Error>?
		private(set) var fetchStackFileError: Swift.Error?

		let logger = Logger(.view(CreateStackView.ManualSection.self))

		var isFileImportSheetPresented = false
		var isTextEditorSheetPresented = false

		var isStackFileContentTargeted = false
		var isEnvironmentEntrySheetPresented = false
		var editedEnvironmentEntry: KeyValueEntry?

		var stackID: Stack.ID?
		var stackEndpointID: Endpoint.ID?
		var stackName = ""
		var stackFileContent: String?
		var stackEnvironment: [KeyValueEntry] = []
		var pullImage = false
		/// Server the editor was opened for.
		var serverURL: URL?

		/// Edited values the editor started with - used to detect unsaved changes.
		private var initialSnapshot = Snapshot(stackName: "", stackFileContent: nil, stackEnvironment: [])

		private var snapshot: Snapshot {
			.init(stackName: stackName, stackFileContent: stackFileContent, stackEnvironment: stackEnvironment)
		}

		var hasChanges: Bool {
			snapshot != initialSnapshot
		}

		init(portainerStore: PortainerStore) {
			self.portainerStore = portainerStore
			self.serverURL = portainerStore.serverURL
		}

		/// Configures the view model for editing an existing stack - its stack file needs to be fetched with ``fetchStackFile(for:)``.
		func configure(existingStack stack: Stack) {
			configure(
				stackID: stack.id,
				endpointID: stack.endpointID,
				name: stack.name,
				environment: stack.env?.map { .init(key: $0.name, value: $0.value) } ?? []
			)
		}

		/// Configures the stack the view model edits, without loading its stack file.
		func configure(stackID: Stack.ID?, endpointID: Endpoint.ID?, name: String, environment: [KeyValueEntry]) {
			self.stackID = stackID
			stackEndpointID = endpointID
			stackName = name
			stackEnvironment = environment
			initialSnapshot = snapshot
		}

		/// Restores the state from a queued action draft.
		func restore(from draft: QueuedAction.Stack.Manual) {
			serverURL = draft.serverURL
			stackFileContent = draft.stackFileContent
			pullImage = draft.pullImage
			configure(stackID: draft.stackID, endpointID: draft.endpointID, name: draft.name, environment: draft.environment)
		}

		var shouldCreateNewStack: Bool {
			stackID == nil
		}

		var canCreateStack: Bool {
			!stackName.isReallyEmpty &&
			!(stackFileContent?.isReallyEmpty ?? true) &&
			(stackEndpointID ?? portainerStore.selectedEndpoint?.id) != nil
		}

		var isFetchingStackFile: Bool {
			!(fetchStackFileTask?.isCancelled ?? true)
		}

		func actionDraft(pullImage: Bool) -> QueuedAction.Stack.Manual? {
			guard let stackFileContent, let endpointID = stackEndpointID ?? portainerStore.selectedEndpoint?.id else { return nil }
			return .init(
				serverURL: serverURL,
				stackID: stackID,
				endpointID: endpointID,
				name: stackName,
				stackFileContent: stackFileContent,
				environment: stackEnvironment,
				pullImage: pullImage
			)
		}

		@discardableResult
		func fetchStackFile(for stackID: Stack.ID) -> Task<Void, Swift.Error> {
			fetchStackFileTask?.cancel()
			let task = Task<Void, Swift.Error> {
				defer { self.fetchStackFileTask = nil }
				self.fetchStackFileError = nil

				do {
					let stackFileContent = try await portainerStore.fetchStackFile(stackID: stackID)
					self.stackFileContent = stackFileContent
					self.initialSnapshot.stackFileContent = stackFileContent
				} catch {
					self.fetchStackFileError = error
				}
			}
			self.fetchStackFileTask = task
			return task
		}

		@discardableResult
		func loadStackFile(at url: URL, securityScopedResource: Bool) throws -> String {
			do {
				let string = try Self.readStackFile(at: url, securityScopedResource: securityScopedResource)
				self.stackFileContent = string
				return string
			} catch {
				logger.error("Failed to load stack file: \(error)")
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
	}
}

// MARK: - CreateStackView.ManualSection.ViewModel+Snapshot

private extension CreateStackView.ManualSection.ViewModel {
	struct Snapshot: Equatable {
		var stackName: String
		var stackFileContent: String?
		var stackEnvironment: [KeyValueEntry]
	}
}

// MARK: - CreateStackView.ManualSection.ViewModel+Error

extension CreateStackView.ManualSection.ViewModel {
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
