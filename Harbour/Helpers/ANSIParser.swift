//
//  ANSIParser.swift
//  Harbour
//
//  Created by royal on 27/01/2023.
//  Copyright © 2023 shameful. All rights reserved.
//
//	https://github.com/portainer/portainer/blob/8bb5129be039c3e606fb1dcc5b31e5f5022b5a7e/app/docker/helpers/logHelper/formatLogs.ts
//

import Foundation
import OSLog

// MARK: - ANSIParser

enum ANSIParser {
	private static let logger = Logger(.custom(ANSIParser.self))

	static func trim(_ string: String) -> String {
		#if DEBUG
		let startDate = Date.now
		logger.debug("Started trimming text with length: \(string.count)...")
		#endif

		/// https://github.com/portainer/portainer/blob/8bb5129be039c3e606fb1dcc5b31e5f5022b5a7e/app/docker/helpers/logHelper/formatLogs.ts#L131
		let escapeRegex = /[\u001b\u009b][\[()#;?]*(?:[0-9]{1,4}(?:;[0-9]{0,4})*)?[0-9A-ORZcf-nqry=><]/

		let final = string
			.replacing(escapeRegex, with: "")

		#if DEBUG
		logger.debug("Finished trimming text after \(Date.now.timeIntervalSince(startDate))s.")
		#endif

		return final
	}
}
