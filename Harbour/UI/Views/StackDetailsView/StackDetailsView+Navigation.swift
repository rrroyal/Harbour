//
//  StackDetailsView+Navigation.swift
//  Harbour
//
//  Created by royal on 03/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Foundation
import Navigation
import PortainerKit
import SwiftUI

extension StackDetailsView: Deeplinkable {
	typealias DeeplinkDestination = Deeplink.StackDetailsDestination

	struct NavigationItem: NavigableItem, Identifiable, Codable {
		let stackID: String
		let stackName: String?

		var id: String {
			stackID
		}

		init(stackID: String, stackName: String? = nil) {
			self.stackID = stackID
			self.stackName = stackName
		}

		init(from deeplink: DeeplinkDestination) {
			self.stackID = deeplink.stackID
			self.stackName = deeplink.stackName
		}
	}

	enum Subdestination: String, Hashable {
		/// Subdestination for ``StackDetailsView.StackEnvironmentView``.
		case environment
	}

	var deeplinkDestination: DeeplinkDestination {
		.init(
			stackID: navigationItem.stackID,
			stackName: navigationItem.stackName
		)
	}

	static func navigationItem(for deeplink: DeeplinkDestination) -> NavigationItem {
		NavigationItem(from: deeplink)
	}

	static func subdestinations(for deeplink: DeeplinkDestination) -> [Subdestination] {
		deeplink.subdestination?.compactMap { Subdestination(rawValue: $0.lowercased()) } ?? []
	}
}
