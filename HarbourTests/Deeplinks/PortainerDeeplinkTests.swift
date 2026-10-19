//
//  PortainerDeeplinkTests.swift
//  HarbourTests
//
//  Created by royal on 19/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import Foundation
@testable import Harbour
import Testing

// MARK: - PortainerDeeplinkTests

@Suite("PortainerDeeplink")
struct PortainerDeeplinkTests {
	@Test("Keeps the server base path", arguments: [
		("https://host", "https://host/#!/1/docker/containers/abc"),
		("https://host/portainer", "https://host/portainer/#!/1/docker/containers/abc"),
		("https://host/portainer/", "https://host/portainer/#!/1/docker/containers/abc")
	])
	func keepsBasePath(baseURL: String, expected: String) throws {
		let deeplink = try #require(PortainerDeeplink(baseURL: URL(string: baseURL)))
		#expect(deeplink.containerURL(containerID: "abc", endpointID: 1)?.absoluteString == expected)
	}
}
