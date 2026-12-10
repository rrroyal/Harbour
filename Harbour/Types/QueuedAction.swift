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

	var kind: ActionQueue.Descriptor.Kind {
		switch self {
		case .stack(let action): action.stackID == nil ? .createStack : .updateStack
		case .containerOperation(let action): .containerOperation(action.operation)
		case .stackOperation(let action): .stackOperation(action.operation)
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

		var serverURL: URL?
		var containerID: Container.ID
		var name: String
		var operation: Operation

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

		var serverURL: URL?
		var stackID: PortainerKit.Stack.ID
		var endpointID: Endpoint.ID
		var name: String
		var operation: Operation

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
