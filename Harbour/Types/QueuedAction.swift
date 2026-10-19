//
//  QueuedAction.swift
//  Harbour
//

import Foundation
import PortainerKit

/// A recoverable app action submitted to ``ActionQueue``.
enum QueuedAction: Codable, Sendable {
	case stack(Stack)

	var kind: String {
		switch self {
		case .stack(let action): action.kind
		}
	}

	var title: String {
		switch self {
		case .stack(let action): action.title
		}
	}

	var subtitle: String? {
		switch self {
		case .stack(let action): action.name
		}
	}

	var serverURL: URL? {
		switch self {
		case .stack(let action): action.serverURL
		}
	}

	var successRoute: ActionQueue.Descriptor.Route {
		switch self {
		case .stack: .stackDetails
		}
	}

	var failureRoute: ActionQueue.Descriptor.Route {
		.editor
	}
}

extension QueuedAction {
	enum Stack: Codable, Sendable {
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

		struct Manual: Codable, Sendable {
			/// Server the editor was opened for - the endpoint and stack IDs only make sense there.
			var serverURL: URL?
			var stackID: PortainerKit.Stack.ID?
			var endpointID: Endpoint.ID
			var name: String
			var stackFileContent: String
			var environment: [KeyValueEntry]
			var pullImage: Bool
		}

		struct Creator: Codable, Sendable {
			/// Server the editor was opened for - the endpoint and stack IDs only make sense there.
			var serverURL: URL?
			var stackID: PortainerKit.Stack.ID?
			var endpointID: Endpoint.ID
			var name: String
			var environment: [KeyValueEntry]
			var services: [CreateStackCreatorView.ViewModel.Service]
			var networks: [CreateStackCreatorView.ViewModel.Network]
			var stackFileContent: String
			var pullImage: Bool = false
		}
	}
}

extension QueuedAction.Stack.Creator {
	init(from decoder: any Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		self.serverURL = try container.decodeIfPresent(URL.self, forKey: .serverURL)
		self.stackID = try container.decodeIfPresent(PortainerKit.Stack.ID.self, forKey: .stackID)
		self.endpointID = try container.decode(Endpoint.ID.self, forKey: .endpointID)
		self.name = try container.decode(String.self, forKey: .name)
		self.environment = try container.decode([KeyValueEntry].self, forKey: .environment)
		self.services = try container.decode([CreateStackCreatorView.ViewModel.Service].self, forKey: .services)
		self.networks = try container.decode([CreateStackCreatorView.ViewModel.Network].self, forKey: .networks)
		self.stackFileContent = try container.decode(String.self, forKey: .stackFileContent)
		self.pullImage = try container.decodeIfPresent(Bool.self, forKey: .pullImage) ?? false
	}
}

/// A typed result returned by a queued app action.
enum QueuedActionOutput: Codable, Sendable {
	case stack(PortainerKit.Stack)
}
