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
	/// Shared, as every `URLSession` (and its delegate) lives until invalidated.
	private static let basePortainer = PortainerClient(urlSessionConfiguration: .intents, serverTrustPolicy: .app)

	public private(set) var portainer = IntentPortainerStore.basePortainer
	private let preferences = Preferences()

	public func setupIfNeeded() async throws {
		guard let url = preferences.selectedServer else {
			logger.warning("No selectedServer!")
			throw PortainerError.noServer
		}

		let token = try Keychain.shared.getString(for: url)
		portainer = Self.basePortainer.configured(serverURL: url, token: token)
	}
}
