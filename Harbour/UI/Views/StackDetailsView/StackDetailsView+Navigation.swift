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

	enum Subdestination: Hashable {
		case environment([Stack.EnvironmentEntry]?)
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

	static func appendSubdestinations(of deeplink: DeeplinkDestination, to navigationPath: inout NavigationPath) {
		// `StackDetailsView` has no deeplinkable subdestinations.
	}
}
