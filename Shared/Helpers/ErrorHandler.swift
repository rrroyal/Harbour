//
//  ErrorHandler.swift
//  Harbour
//
//  Created by royal on 07/06/2023.
//  Copyright © 2023 shameful. All rights reserved.
//

import Foundation
import OSLog

// MARK: - ErrorHandling

@MainActor
protocol ErrorHandling: AnyObject {
	func handleError(_ error: Error, showIndicator: Bool)
}

// MARK: - ErrorHandler

/// Holds a reference to its target instead of a closure, so that SwiftUI can compare it and skip needless updates.
struct ErrorHandler: Equatable {
	weak var target: (any ErrorHandling)?

	@MainActor
	func callAsFunction(_ error: Error, showIndicator: Bool = true) {
		guard let target else {
			os_log(.error, log: .default, "Error: \(error.localizedDescription, privacy: .public)")
			return
		}
		target.handleError(error, showIndicator: showIndicator)
	}

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.target === rhs.target
	}
}
