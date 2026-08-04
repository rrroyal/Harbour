//
//  StackActionDraft.swift
//  Harbour
//

import Foundation
import PortainerKit

enum StackActionDraft: Codable, Sendable {
	case manual(Manual)
	case creator(Creator)

	struct Manual: Codable, Sendable {
		var stackID: Stack.ID?
		var endpointID: Endpoint.ID
		var name: String
		var stackFileContent: String
		var environment: [KeyValueEntry]
		var pullImage: Bool
	}

	struct Creator: Codable, Sendable {
		var endpointID: Endpoint.ID
		var name: String
		var environment: [KeyValueEntry]
		var services: [CreateStackCreatorView.ViewModel.Service]
		var networks: [CreateStackCreatorView.ViewModel.Network]
		var stackFileContent: String
	}

	var stackName: String {
		switch self {
		case .manual(let draft): draft.name
		case .creator(let draft): draft.name
		}
	}

	var stackID: Stack.ID? {
		if case .manual(let draft) = self {
			return draft.stackID
		}
		return nil
	}

	var endpointID: Endpoint.ID {
		switch self {
		case .manual(let draft): draft.endpointID
		case .creator(let draft): draft.endpointID
		}
	}
}

extension StackActionDraft {
	static let createKind = "stack.create"
	static let updateKind = "stack.update"

	var actionKind: String {
		stackID == nil ? Self.createKind : Self.updateKind
	}
}
