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
			recoveryData: try? JSONEncoder().encode(action),
			successRoute: action.successRoute,
			failureRoute: action.failureRoute
		)
	}

	static func perform(
		_ action: QueuedAction,
		client: PortainerClient,
		context: ActionQueue.ExecutionContext,
		appState: AppState?
	) async throws -> Data? {
		switch action {
		case .stack(let action):
			return try await performStackAction(action, client: client, context: context, appState: appState)
		}
	}

	static func performStackAction(
		_ action: QueuedAction.Stack,
		client: PortainerClient,
		context: ActionQueue.ExecutionContext,
		appState: AppState?
	) async throws -> Data? {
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
					fractionCompleted: 0.1 + (progress.fractionCompleted ?? 0) * 0.35,
					request: transfer
				))
			case .response:
				context.report(.init(
					phase: .receivingResponse,
					fractionCompleted: 0.5 + (progress.fractionCompleted ?? 0) * 0.4,
					response: transfer
				))
			}
		}

		let stack: PortainerKit.Stack
		switch action {
		case .manual(let manual):
			if let stackID = manual.stackID {
				let settings = StackUpdateSettings(
					env: manual.environment.map { .init(name: $0.key, value: $0.value) },
					prune: true,
					pullImage: manual.pullImage,
					stackFileContent: manual.stackFileContent
				)
				stack = try await client.updateStack(
					stackID: stackID,
					endpointID: manual.endpointID,
					settings: settings,
					progressHandler: progressHandler
				)
			} else {
				let settings = StackDeployment.DeploymentSettings.StandaloneString(
					env: manual.environment.map { .init(name: $0.key, value: $0.value) },
					name: manual.name.replacingOccurrences(of: " ", with: "-"),
					stackFileContent: manual.stackFileContent
				)
				stack = try await client.deployStack(
					endpointID: manual.endpointID,
					settings: settings,
					progressHandler: progressHandler
				)
			}
		case .creator(let creator):
			if let stackID = creator.stackID {
				let settings = StackUpdateSettings(
					env: creator.environment.map { .init(name: $0.key, value: $0.value) },
					prune: true,
					pullImage: creator.pullImage,
					stackFileContent: creator.stackFileContent
				)
				stack = try await client.updateStack(
					stackID: stackID,
					endpointID: creator.endpointID,
					settings: settings,
					progressHandler: progressHandler
				)
			} else {
				let settings = StackDeployment.DeploymentSettings.StandaloneString(
					env: creator.environment.map { .init(name: $0.key, value: $0.value) },
					name: creator.name.replacingOccurrences(of: " ", with: "-"),
					stackFileContent: creator.stackFileContent
				)
				stack = try await client.deployStack(
					endpointID: creator.endpointID,
					settings: settings,
					progressHandler: progressHandler
				)
			}
		}

		context.report(.init(phase: .decodingResponse, fractionCompleted: 0.92))
		context.report(.init(phase: .applyingResult, fractionCompleted: 0.97))
		appState?.applyCompletedStack(stack, serverURL: client.serverURL)
		return try JSONEncoder().encode(QueuedActionOutput.stack(stack))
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
