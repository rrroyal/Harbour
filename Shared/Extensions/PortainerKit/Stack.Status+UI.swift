//
//  Stack.Status+UI.swift
//  Harbour
//
//  Created by royal on 07/06/2023.
//  Copyright © 2023 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

// MARK: - Stack.Status+label

extension Stack.Status {
	var title: String {
		switch self {
		case .active: String(localized: "PortainerKit.Stack.Status.Active")
		case .inactive: String(localized: "PortainerKit.Stack.Status.Inactive")
		case .deploying: String(localized: "PortainerKit.Stack.Status.Deploying")
		case .error: String(localized: "PortainerKit.Stack.Status.Error")
		}
	}
}

extension Stack.Status? {
	var title: String {
		self?.title ?? String(localized: "Generic.Unknown")
	}
}

// MARK: - Stack.Status+icon

extension Stack.Status {
	var icon: String {
		switch self {
		case .active: "power"
		case .inactive: "stop"
		case .deploying: "progress.indicator"
		case .error: "exclamationmark.triangle"
		}
	}

	var isLoading: Bool {
		switch self {
		case .deploying: true
		case .active, .inactive, .error: false
		}
	}
}

// MARK: - Stack.Status+color

extension Stack.Status {
	var color: Color {
		#if canImport(UIKit)
		switch self {
		case .active: Color.green
		case .inactive: Color(uiColor: .systemGray)
		case .deploying: Color.blue
		case .error: Color.red
		}
		#elseif canImport(AppKit)
		switch self {
		case .active: Color.green
		case .inactive: Color(nsColor: .systemGray)
		case .deploying: Color.blue
		case .error: Color.red
		}
		#endif
	}
}

extension Stack.Status? {
	var color: Color {
		self?.color ?? Color.gray.opacity(0.3)
	}
}
