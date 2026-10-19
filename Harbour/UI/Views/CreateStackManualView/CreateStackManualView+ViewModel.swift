//
//  CreateStackManualView+ViewModel.swift
//  Harbour
//
//  Created by royal on 14/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonOSLog
import Foundation
import OSLog
import PortainerKit

// MARK: - CreateStackManualView+ViewModel

extension CreateStackManualView {
	@Observable @MainActor
	final class ViewModel {
		private let portainerStore: PortainerStore

		private(set) var createStackTask: Task<Stack, Swift.Error>?
		private(set) var createStackError: Swift.Error?

		private(set) var fetchStackFileTask: Task<Void, Swift.Error>?
		private(set) var fetchStackFileError: Swift.Error?

		let logger = Logger(.view(CreateStackManualView.self))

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
		var actionID: ActionQueue.Action.ID?
		var pullImage = false
		var isSubmitting = false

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
		}

		/// Treats the current values as the ones the editor started with.
		func resetChanges() {
			initialSnapshot = snapshot
		}

		var shouldCreateNewStack: Bool {
			stackID == nil
		}

		var canCreateStack: Bool {
			!stackName.isReallyEmpty &&
			!(stackFileContent?.isReallyEmpty ?? true) &&
			(stackEndpointID ?? portainerStore.selectedEndpoint?.id) != nil
		}

		var isLoading: Bool {
			isSubmitting || !(createStackTask?.isCancelled ?? true)
		}

		var isFetchingStackFile: Bool {
			!(fetchStackFileTask?.isCancelled ?? true)
		}

		func createOrUpdateStack(pullImage: Bool) -> Task<Stack, Swift.Error> {
			createStackTask?.cancel()
			let task = Task<Stack, Swift.Error> {
				defer { self.createStackTask = nil }

				createStackError = nil

				do {
					guard let stackFileContent else {
						throw Error.invalidDeploymentSettings
					}

					if let stackID {
						let stackSettings = StackUpdateSettings(
							env: stackEnvironment.map { .init(name: $0.key, value: $0.value) },
							prune: true,
							pullImage: pullImage,
							stackFileContent: stackFileContent
						)
						let updatedStack = try await portainerStore.updateStack(
							stackID: stackID,
							settings: stackSettings,
							endpointID: stackEndpointID
						)
						return updatedStack
					} else {
						let stackSettings = StackDeployment.DeploymentSettings.StandaloneString(
							env: stackEnvironment.map { .init(name: $0.key, value: $0.value) },
							fromAppTemplate: nil,
							name: stackName.replacingOccurrences(of: " ", with: "-"),
							stackFileContent: stackFileContent
						)
						let createdStack = try await portainerStore.createStack(stackSettings: stackSettings)
						return createdStack
					}
				} catch {
					Task {
						createStackError = error
						try? await Task.sleep(for: .seconds(Constants.errorDismissTimeout))
						createStackError = nil
					}

					throw error
				}
			}

			self.createStackTask = task
			return task
		}

		func actionDraft(pullImage: Bool) -> QueuedAction.Stack.Manual? {
			guard let stackFileContent, let endpointID = stackEndpointID ?? portainerStore.selectedEndpoint?.id else { return nil }
			return .init(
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

// MARK: - CreateStackManualView.ViewModel+Snapshot

private extension CreateStackManualView.ViewModel {
	struct Snapshot: Equatable {
		var stackName: String
		var stackFileContent: String?
		var stackEnvironment: [KeyValueEntry]
	}
}

// MARK: - CreateStackManualView.ViewModel+Error

extension CreateStackManualView.ViewModel {
	enum Error: LocalizedError {
		case unableToAccessFile
		case unableToReadFile

		case invalidDeploymentSettings

		var errorDescription: String? {
			switch self {
			case .unableToAccessFile:
				String(localized: "CreateStackView.ViewModel.Error.UnableToAccessFile")
			case .unableToReadFile:
				String(localized: "CreateStackView.ViewModel.Error.UnableToReadFile")
			case .invalidDeploymentSettings:
				String(localized: "CreateStackView.ViewModel.Error.InvalidDeploymentSettings")
			}
		}
	}
}
