//
//  QueuedAction.swift
//  Harbour
//

import Foundation
import PortainerKit

/// A recoverable app action submitted to ``ActionQueue``.
enum QueuedAction: Equatable, Sendable {
	case stack(Stack)
	case containerOperation(ContainerOperation)
	case stackOperation(StackOperation)

	var kind: String {
		switch self {
		case .stack(let action): action.kind
		case .containerOperation(let action): action.kind
		case .stackOperation(let action): action.kind
		}
	}

	var title: String {
		switch self {
		case .stack(let action): action.title
		case .containerOperation(let action): action.title
		case .stackOperation(let action): action.title
		}
	}

	var subtitle: String? {
		switch self {
		case .stack(let action): action.name
		case .containerOperation(let action): action.name
		case .stackOperation(let action): action.name
		}
	}

	var serverURL: URL? {
		switch self {
		case .stack(let action): action.serverURL
		case .containerOperation(let action): action.serverURL
		case .stackOperation(let action): action.serverURL
		}
	}

	var successRoute: ActionQueue.Descriptor.Route {
		switch self {
		case .stack: .stackDetails
		case .containerOperation, .stackOperation: .none
		}
	}

	var failureRoute: ActionQueue.Descriptor.Route {
		switch self {
		case .stack: .editor
		case .containerOperation, .stackOperation: .none
		}
	}

	/// Deploying a stack may pull images for minutes - other actions finish in seconds.
	var isLongRunning: Bool {
		switch self {
		case .stack: true
		case .containerOperation, .stackOperation: false
		}
	}
}

extension QueuedAction {
	enum Stack: Equatable, Sendable {
		case manual(Manual)
		case creator(Creator)

		static let createKind = "stack.create"
		static let updateKind = "stack.update"

		var name: String {
			switch self {
			case .manual(let action): action.name
			case .creator(let action): action.name
			}
		}

		var stackID: PortainerKit.Stack.ID? {
			switch self {
			case .manual(let action): action.stackID
			case .creator(let action): action.stackID
			}
		}

		var kind: String {
			stackID == nil ? Self.createKind : Self.updateKind
		}

		var title: String {
			stackID == nil ? String(localized: "Indicators.Stack.Create") : String(localized: "Indicators.Stack.Update")
		}

		var serverURL: URL? {
			switch self {
			case .manual(let action): action.serverURL
			case .creator(let action): action.serverURL
			}
		}

		struct Manual: Equatable, Sendable {
			/// Server the editor was opened for - the endpoint and stack IDs only make sense there.
			var serverURL: URL?
			var stackID: PortainerKit.Stack.ID?
			var endpointID: Endpoint.ID
			var name: String
			var stackFileContent: String
			var environment: [KeyValueEntry]
			var pullImage: Bool
		}

		struct Creator: Equatable, Sendable {
			/// Server the editor was opened for - the endpoint and stack IDs only make sense there.
			var serverURL: URL?
			var stackID: PortainerKit.Stack.ID?
			var endpointID: Endpoint.ID
			var name: String
			var environment: [KeyValueEntry]
			var services: [CreateStackView.ViewModel.Service]
			var networks: [CreateStackView.ViewModel.Network]
			var stackFileContent: String
			var pullImage: Bool = false
		}
	}

	/// Executes an action on, or removes, a container.
	struct ContainerOperation: Equatable, Sendable {
		enum Operation: Equatable, Sendable {
			case execute(ContainerAction)
			case remove
		}

		static let kindPrefix = "container."
		static let removeKind = "container.remove"

		var serverURL: URL?
		var containerID: Container.ID
		var name: String
		var operation: Operation

		var kind: String {
			switch operation {
			case .execute(let action): Self.kindPrefix + action.rawValue
			case .remove: Self.removeKind
			}
		}

		var title: String {
			switch operation {
			case .execute(let action): action.title
			case .remove: String(localized: "Generic.Remove")
			}
		}
	}

	/// Starts, stops or removes a stack.
	struct StackOperation: Equatable, Sendable {
		enum Operation: Equatable, Sendable {
			case start
			case stop
			case remove
		}

		static let startKind = "stack.start"
		static let stopKind = "stack.stop"
		static let removeKind = "stack.remove"

		var serverURL: URL?
		var stackID: PortainerKit.Stack.ID
		var endpointID: Endpoint.ID
		var name: String
		var operation: Operation

		var kind: String {
			switch operation {
			case .start: Self.startKind
			case .stop: Self.stopKind
			case .remove: Self.removeKind
			}
		}

		var title: String {
			switch operation {
			case .start: String(localized: "StackContextMenu.Start")
			case .stop: String(localized: "StackContextMenu.Stop")
			case .remove: String(localized: "Generic.Remove")
			}
		}
	}
}

/// A typed result returned by a queued app action.
enum QueuedActionOutput: Equatable, Sendable {
	case stack(PortainerKit.Stack)
	case containerOperation(QueuedAction.ContainerOperation)
	case stackOperation(QueuedAction.StackOperation)
}

// MARK: - ActionQueue.Descriptor+Titles

extension ActionQueue.Descriptor {
	/// Title presented while the action runs - `nil` presents `title` and `subtitle` instead.
	var runningTitle: String? {
		let name = subtitle ?? title
		if let containerAction {
			return containerAction.indicatorLoadingTitle(containerName: name)
		}
		return switch kind {
		case QueuedAction.ContainerOperation.removeKind: String(localized: "Indicators.Container.Remove.Loading ContainerName:\(name)")
		case QueuedAction.StackOperation.startKind: String(localized: "Indicators.Stack.Start.Loading StackName:\(name)")
		case QueuedAction.StackOperation.stopKind: String(localized: "Indicators.Stack.Stop.Loading StackName:\(name)")
		case QueuedAction.StackOperation.removeKind: String(localized: "Indicators.Stack.Remove.Loading StackName:\(name)")
		default: nil
		}
	}

	var successTitle: String {
		let name = subtitle ?? title
		if let containerAction {
			return containerAction.indicatorSuccessTitle(containerName: name)
		}
		return switch kind {
		case QueuedAction.Stack.createKind: String(localized: "Indicators.Stack.Create.Success StackName:\(name)")
		case QueuedAction.Stack.updateKind: String(localized: "Indicators.Stack.Update.Success StackName:\(name)")
		case QueuedAction.ContainerOperation.removeKind: String(localized: "Indicators.Container.Remove.Success ContainerName:\(name)")
		case QueuedAction.StackOperation.startKind: String(localized: "Indicators.Stack.Start.Success StackName:\(name)")
		case QueuedAction.StackOperation.stopKind: String(localized: "Indicators.Stack.Stop.Success StackName:\(name)")
		case QueuedAction.StackOperation.removeKind: String(localized: "Indicators.Stack.Remove.Success StackName:\(name)")
		default: title
		}
	}

	var failureTitle: String {
		let name = subtitle ?? title
		if let containerAction {
			return containerAction.indicatorFailureTitle(containerName: name)
		}
		return switch kind {
		case QueuedAction.Stack.createKind: String(localized: "CreateStackView.Alert.CreateFailed \(name)")
		case QueuedAction.Stack.updateKind: String(localized: "CreateStackView.Alert.UpdateFailed \(name)")
		case QueuedAction.ContainerOperation.removeKind: String(localized: "Indicators.Container.Remove.Failure ContainerName:\(name)")
		case QueuedAction.StackOperation.startKind: String(localized: "Indicators.Stack.Start.Failure StackName:\(name)")
		case QueuedAction.StackOperation.stopKind: String(localized: "Indicators.Stack.Stop.Failure StackName:\(name)")
		case QueuedAction.StackOperation.removeKind: String(localized: "Indicators.Stack.Remove.Failure StackName:\(name)")
		default: title
		}
	}

	/// Container action executed by a `QueuedAction.ContainerOperation` - recovered from `kind`, as `action` is dropped on success.
	private var containerAction: ContainerAction? {
		guard kind.hasPrefix(QueuedAction.ContainerOperation.kindPrefix) else { return nil }
		return ContainerAction(rawValue: String(kind.dropFirst(QueuedAction.ContainerOperation.kindPrefix.count)))
	}
}
