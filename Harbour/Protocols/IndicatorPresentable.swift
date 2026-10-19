//
//  IndicatorPresentable.swift
//  Harbour
//
//  Created by royal on 11/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Foundation
import IndicatorsKit

// MARK: - IndicatorPresentable

@MainActor
protocol IndicatorPresentable: AnyObject {
	var indicators: Indicators { get }

	func presentIndicator(_ presentedIndicator: PresentedIndicator, action: (@Sendable () -> Void)?)
}

// MARK: - IndicatorPresentable+Default

extension IndicatorPresentable {
	func presentIndicator(_ presentedIndicator: PresentedIndicator, action: (@Sendable () -> Void)? = nil) {
		var indicator = presentedIndicator.indicator
		if let action {
			indicator.action = .execute(action)
		}
		indicators.display(indicator)
	}
}

// MARK: - PresentIndicatorAction

/// Holds a reference to its target instead of a closure, so that SwiftUI can compare it and skip needless updates.
struct PresentIndicatorAction: Equatable {
	weak var target: (any IndicatorPresentable)?

	@MainActor
	func callAsFunction(_ indicator: PresentedIndicator, action: (@Sendable () -> Void)? = nil) {
		guard let target else {
			assertionFailure("`presentIndicator` has been called, but none is attached! Indicator: \(indicator)")
			return
		}
		target.presentIndicator(indicator, action: action)
	}

	static func == (lhs: Self, rhs: Self) -> Bool {
		lhs.target === rhs.target
	}
}
