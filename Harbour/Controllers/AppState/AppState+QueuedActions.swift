//
//  AppState+QueuedActions.swift
//  Harbour
//

import Foundation
import PortainerKit

extension AppState {
	enum QueuedActionError: LocalizedError {
		case serverChanged
		case retryUnavailable

		var errorDescription: String? {
			switch self {
			case .serverChanged: String(localized: "ActionQueue.Error.ServerChanged")
			case .retryUnavailable: String(localized: "ActionQueue.Error.RetryUnavailable")
			}
		}
	}

	@discardableResult
	func submitAction(_ action: QueuedAction) async throws -> ActionQueue.Action.ID {
		let client = try client(for: action)
		await NotificationHelper.requestActionAuthorizationIfNeeded()
		let descriptor = descriptor(for: action, client: client)
		return await actionQueue.submit(descriptor: descriptor) { [weak self] context in
			try await Self.perform(action, client: client, context: context, appState: self)
		}
	}

	@discardableResult
	func retryAction(
		id actionID: ActionQueue.Action.ID,
		with action: QueuedAction
	) async throws -> ActionQueue.Action.ID {
		let client = try client(for: action)
		let descriptor = descriptor(for: action, client: client)
		let retriedActionID = await actionQueue.retry(actionID: actionID, descriptor: descriptor) { [weak self] context in
			try await Self.perform(action, client: client, context: context, appState: self)
		}
		// Already retried (e.g. from another window), or dropped from history
		guard let retriedActionID else { throw QueuedActionError.retryUnavailable }
		return retriedActionID
	}
}

private extension AppState {
	/// Returns the client of the server the action was prepared for - IDs in it would point at unrelated items on another server.
	func client(for action: QueuedAction) throws -> PortainerClient {
		guard portainerStore.serverURL == action.serverURL else { throw QueuedActionError.serverChanged }
		return portainerStore.portainer
	}
	func descriptor(for action: QueuedAction, client: PortainerClient) -> ActionQueue.Descriptor {
		.init(
			kind: action.kind,
			title: action.title,
			subtitle: action.subtitle,
			targetServerURL: client.serverURL,
			action: action,
			successRoute: action.successRoute,
			failureRoute: action.failureRoute
		)
	}

	static func perform(
		_ action: QueuedAction,
		client: PortainerClient,
		context: ActionQueue.ExecutionContext,
		appState: AppState?
	) async throws -> QueuedActionOutput? {
		switch action {
		case .stack(let action):
			return try await performStackAction(action, client: client, context: context, appState: appState)
		case .containerOperation(let action):
			return try await performContainerOperation(action, client: client, context: context, appState: appState)
		case .stackOperation(let action):
			return try await performStackOperation(action, client: client, context: context, appState: appState)
		}
	}

	/// Returns the store, as long as it still talks to the server the action was submitted for.
	static func store(for client: PortainerClient, appState: AppState?) throws -> PortainerStore {
		guard let portainerStore = appState?.portainerStore else { throw CancellationError() }
		guard portainerStore.serverURL == client.serverURL else { throw QueuedActionError.serverChanged }
		return portainerStore
	}

	static func performContainerOperation(
		_ action: QueuedAction.ContainerOperation,
		client: PortainerClient,
		context: ActionQueue.ExecutionContext,
		appState: AppState?
	) async throws -> QueuedActionOutput? {
		let portainerStore = try store(for: client, appState: appState)

		switch action.operation {
		case .execute(let containerAction):
			try await portainerStore.execute(containerAction, on: action.containerID)
			portainerStore.refreshContainers(ids: [action.containerID])
		case .remove:
			try await portainerStore.removeContainer(containerID: action.containerID, force: true)
		}
		return .containerOperation(action)
	}

	static func performStackOperation(
		_ action: QueuedAction.StackOperation,
		client: PortainerClient,
		context: ActionQueue.ExecutionContext,
		appState: AppState?
	) async throws -> QueuedActionOutput? {
		let portainerStore = try store(for: client, appState: appState)

		switch action.operation {
		case .start, .stop:
			try await portainerStore.setStackState(stackID: action.stackID, started: action.operation == .start, endpointID: action.endpointID)
			portainerStore.refreshContainers()
		case .remove:
			try await portainerStore.removeStack(stackID: action.stackID, endpointID: action.endpointID)
			portainerStore.refreshStacks()
		}
		return .stackOperation(action)
	}

	static func performStackAction(
		_ action: QueuedAction.Stack,
		client: PortainerClient,
		context: ActionQueue.ExecutionContext,
		appState: AppState?
	) async throws -> QueuedActionOutput? {
		context.report(.init(phase: .preparing, fractionCompleted: 0.05))

		let progressHandler: TransferProgressHandler = { progress in
			let transfer = ActionQueue.Transfer(
				completedByteCount: progress.completedByteCount,
				expectedByteCount: progress.expectedByteCount,
				fractionCompleted: progress.fractionCompleted
			)
			switch progress.direction {
			case .request:
				context.report(.init(
					phase: .sendingRequest,
					fractionCompleted: 0.1 + (progress.fractionCompleted ?? 0) * 0.2,
					request: transfer
				))
				if progress.fractionCompleted == 1 {
					context.report(.init(phase: .waitingForResponse, fractionCompleted: 0.3))
				}
			case .response:
				context.report(.init(
					phase: .receivingResponse,
					fractionCompleted: 0.6 + (progress.fractionCompleted ?? 0) * 0.3,
					response: transfer
				))
			}
		}

		let (endpointID, environment, stackFileContent, pullImage) = switch action {
		case .manual(let draft): (draft.endpointID, draft.environment, draft.stackFileContent, draft.pullImage)
		case .creator(let draft): (draft.endpointID, draft.environment, draft.stackFileContent, draft.pullImage)
		}
		let env: [PortainerKit.Stack.EnvironmentEntry] = environment.map { .init(name: $0.key, value: $0.value) }

		let stack: PortainerKit.Stack
		if let stackID = action.stackID {
			let settings = StackUpdateSettings(
				env: env,
				prune: true,
				pullImage: pullImage,
				stackFileContent: stackFileContent
			)
			stack = try await client.updateStack(
				stackID: stackID,
				endpointID: endpointID,
				settings: settings,
				progressHandler: progressHandler
			)
		} else {
			let settings = StackDeployment.DeploymentSettings.StandaloneString(
				env: env,
				name: action.name.replacingOccurrences(of: " ", with: "-"),
				stackFileContent: stackFileContent
			)
			stack = try await client.deployStack(
				endpointID: endpointID,
				settings: settings,
				progressHandler: progressHandler
			)
		}

		context.report(.init(phase: .decodingResponse, fractionCompleted: 0.92))
		context.report(.init(phase: .applyingResult, fractionCompleted: 0.97))
		appState?.applyCompletedStack(stack, serverURL: client.serverURL)
		return .stack(stack)
	}

	func applyCompletedStack(_ stack: PortainerKit.Stack, serverURL: URL?) {
		guard portainerStore.serverURL == serverURL else { return }
		if let index = portainerStore.stacks.firstIndex(where: { $0.id == stack.id }) {
			portainerStore.stacks[index] = stack
		} else {
			portainerStore.stacks.append(stack)
		}
		portainerStore.setStacks(portainerStore.stacks)
		portainerStore.refreshStacks()
		portainerStore.refreshContainers()
	}
}
