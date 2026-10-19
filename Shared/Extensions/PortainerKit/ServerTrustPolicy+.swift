//
//  ServerTrustPolicy+.swift
//  Harbour
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import CommonOSLog
import Foundation
import KeychainKit
import OSLog
import PortainerKit

private let logger = Logger(.custom(ServerTrustPolicy.self))

// MARK: - ServerTrustPolicy+app

extension ServerTrustPolicy {
	/// Accepts certificates pinned by the user (trust-on-first-use), as Portainer uses a self-signed certificate by default.
	static let app = ServerTrustPolicy { host, port, fingerprint in
		let key = pinKey(host: host, port: port)
		if let pinned = pinnedFingerprints[key] {
			return pinned == fingerprint
		}

		// Previous versions accepted any certificate - pin the one already in use for servers the user is signed in to.
		let savedURLs = (try? Keychain.shared.getSavedURLs()) ?? []
		guard savedURLs.contains(where: { pinKey(for: $0) == key }) else { return false }

		logger.notice("Pinning certificate for saved server \"\(key, privacy: .sensitive(mask: .hash))\": \(fingerprint, privacy: .public)")
		pinnedFingerprints[key] = fingerprint
		return true
	}
}

// MARK: - ServerTrustPolicy+Pins

extension ServerTrustPolicy {
	private static let pinnedFingerprintsKey = "PinnedCertificateFingerprints"

	/// SHA-256 certificate fingerprints keyed by "host:port".
	private static var pinnedFingerprints: [String: String] {
		get { Preferences.userDefaults?.dictionary(forKey: pinnedFingerprintsKey) as? [String: String] ?? [:] }
		set { Preferences.userDefaults?.set(newValue, forKey: pinnedFingerprintsKey) }
	}

	private static func pinKey(host: String, port: Int) -> String {
		"\(host):\(port)".lowercased()
	}

	private static func pinKey(for url: URL) -> String? {
		guard let host = url.host() else { return nil }
		let port = url.port ?? (url.scheme?.lowercased() == "http" ? 80 : 443)
		return pinKey(host: host, port: port)
	}

	/// Trusts the certificate with `fingerprint` for the server at `url`.
	static func pinCertificate(_ fingerprint: String, for url: URL) {
		guard let key = pinKey(for: url) else { return }
		pinnedFingerprints[key] = fingerprint
	}

	/// Removes the pinned certificate for the server at `url`.
	static func removePinnedCertificate(for url: URL) {
		guard let key = pinKey(for: url) else { return }
		pinnedFingerprints[key] = nil
	}
}
