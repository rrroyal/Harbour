//
//  AppState+StackActions.swift
//  Harbour
//

import Foundation
import PortainerKit

extension AppState {
	@discardableResult
	func submitStackAction(_ draft: StackActionDraft) async -> ActionQueue.Action.ID {
		await NotificationHelper.requestActionAuthorizationIfNeeded()
		let client = portainerStore.portainer
		let descriptor = ActionQueue.Descriptor(
			kind: draft.actionKind,
			title: draft.stackID == nil ? String(localized: "Indicators.Stack.Create") : String(localized: "Indicators.Stack.Update"),
			subtitle: draft.stackName,
			targetServerURL: client.serverURL,
			recoveryData: try? JSONEncoder().encode(draft),
			successAction: .openStack,
			failureAction: .retryOperation
		)

		return await actionQueue.submit(descriptor: descriptor) { [weak self] context in
			try await Self.performStackAction(draft, client: client, context: context, appState: self)
		}
	}

	@discardableResult
	func retryStackAction(actionID: ActionQueue.Action.ID, draft: StackActionDraft) async -> ActionQueue.Action.ID? {
		let client = portainerStore.portainer
		let descriptor = ActionQueue.Descriptor(
			kind: draft.actionKind,
			title: draft.stackID == nil ? String(localized: "Indicators.Stack.Create") : String(localized: "Indicators.Stack.Update"),
			subtitle: draft.stackName,
			targetServerURL: client.serverURL,
			recoveryData: try? JSONEncoder().encode(draft),
			successAction: .openStack,
			failureAction: .retryOperation
		)

		return await actionQueue.retry(actionID: actionID, descriptor: descriptor) { [weak self] context in
			try await Self.performStackAction(draft, client: client, context: context, appState: self)
		}
	}
}

private extension AppState {
	static func performStackAction(
		_ draft: StackActionDraft,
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

		let stack: Stack
		switch draft {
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

		context.report(.init(phase: .decodingResponse, fractionCompleted: 0.92))
		context.report(.init(phase: .applyingResult, fractionCompleted: 0.97))
		appState?.applyCompletedStack(stack, serverURL: client.serverURL)
		return try JSONEncoder().encode(stack)
	}

	func applyCompletedStack(_ stack: Stack, serverURL: URL?) {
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
