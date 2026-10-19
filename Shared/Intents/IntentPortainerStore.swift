//
//  IntentPortainerStore.swift
//  HarbourIntents
//
//  Created by royal on 03/10/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonOSLog
import Foundation
import KeychainKit
import OSLog
import PortainerKit

private let logger = Logger(.custom(IntentPortainerStore.self))

// MARK: - IntentPortainerStore

public actor IntentPortainerStore {
	public private(set) var portainer = PortainerClient(urlSessionConfiguration: .intents, serverTrustPolicy: .app)
	private let preferences = Preferences()

	public func setupIfNeeded() async throws {
		guard let url = preferences.selectedServer else {
			logger.warning("No selectedServer!")
			throw PortainerError.noServer
		}
		if portainer.serverURL == url { return }

		let token = try Keychain.shared.getString(for: url)
		portainer = portainer.configured(serverURL: url, token: token)
	}
}
