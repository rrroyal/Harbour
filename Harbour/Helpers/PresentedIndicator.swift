//
//  PresentedIndicator.swift
//  Harbour
//
//  Created by royal on 11/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Foundation
import IndicatorsKit
import PortainerKit
import SwiftUI

// MARK: - PresentedIndicator

enum PresentedIndicator {
	typealias Action = @MainActor @Sendable () -> Void

	case error(Error)
	case copied
	case serverSwitched(URL)
	case queuedAction(snapshot: ActionQueue.Snapshot, action: Action? = nil)
}

// MARK: - PresentedIndicator+Identifiable

extension PresentedIndicator: Identifiable {
	var id: String {
		switch self {
		case .error(let error):
			"Error.\(String(describing: error).hashValue)"
		case .copied:
			"Copied.\(UUID().hashValue)"
		case .serverSwitched:
			"ServerSwitched"
		case .queuedAction(let snapshot, _):
			"ActionQueue.\(snapshot.id.uuidString)"
		}
	}
}

// MARK: - PresentedIndicator+Indicator

extension PresentedIndicator {
	var indicator: Indicator {
		switch self {
		case .error(let error):
			return .init(error: error)
		case .copied:
			return .init(
				id: self.id,
				icon: .systemImage(SFSymbol.copy),
				title: String(localized: "Indicators.Copied")
			)
		case .serverSwitched(let serverURL):
			let serverURLString = if let scheme = serverURL.scheme {
				serverURL.absoluteString.replacing("\(scheme)://", with: "")
			} else {
				serverURL.absoluteString
			}
			return .init(
				id: self.id,
				title: String(localized: "Indicators.ServerSwitched"),
				subtitle: serverURLString
			)
		case .queuedAction(let snapshot, let action):
			let icon: Indicator.Icon
			let title: String
			let subtitle: String?
			let tintColor: Color
			let dismissType: Indicator.DismissType
			switch snapshot.state {
			case .queued, .running:
				icon = .progressIndicator
				title = snapshot.descriptor.runningTitle ?? snapshot.descriptor.title
				subtitle = snapshot.descriptor.runningTitle == nil ? snapshot.descriptor.subtitle : nil
				tintColor = .gray
				dismissType = .manual
			case .success:
				icon = .systemImage(SFSymbol.checkmark)
				title = snapshot.descriptor.successTitle
				subtitle = nil
				tintColor = .green
				dismissType = .automatic
			case .failure(let failure), .interrupted(let failure):
				icon = .systemImage(SFSymbol.error)
				title = snapshot.descriptor.failureTitle
				subtitle = failure.description
				tintColor = .red
				dismissType = .manual
			}

			return .init(
				id: self.id,
				icon: icon,
				title: title,
				subtitle: subtitle,
				dismissType: dismissType,
				style: .init(iconStyle: .primary, tintColor: tintColor),
				// IndicatorsKit takes a nonisolated closure
				action: action.map { action in .execute { Task { @MainActor in action() } } }
			)
		}
	}
}

// MARK: - ContainerAction+IndicatorTitles

extension ContainerAction {
	func indicatorLoadingTitle(containerName: String) -> String {
		switch self {
		case .start:	String(localized: "Indicators.Container.Start.Loading ContainerName:\(containerName)")
		case .stop:		String(localized: "Indicators.Container.Stop.Loading ContainerName:\(containerName)")
		case .restart:	String(localized: "Indicators.Container.Restart.Loading ContainerName:\(containerName)")
		case .kill:		String(localized: "Indicators.Container.Kill.Loading ContainerName:\(containerName)")
		case .pause:	String(localized: "Indicators.Container.Pause.Loading ContainerName:\(containerName)")
		case .unpause:	String(localized: "Indicators.Container.Unpause.Loading ContainerName:\(containerName)")
		}
	}

	func indicatorSuccessTitle(containerName: String) -> String {
		switch self {
		case .start:	String(localized: "Indicators.Container.Start.Success ContainerName:\(containerName)")
		case .stop:		String(localized: "Indicators.Container.Stop.Success ContainerName:\(containerName)")
		case .restart:	String(localized: "Indicators.Container.Restart.Success ContainerName:\(containerName)")
		case .kill:		String(localized: "Indicators.Container.Kill.Success ContainerName:\(containerName)")
		case .pause:	String(localized: "Indicators.Container.Pause.Success ContainerName:\(containerName)")
		case .unpause:	String(localized: "Indicators.Container.Unpause.Success ContainerName:\(containerName)")
		}
	}

	func indicatorFailureTitle(containerName: String) -> String {
		switch self {
		case .start:	String(localized: "Indicators.Container.Start.Failure ContainerName:\(containerName)")
		case .stop:		String(localized: "Indicators.Container.Stop.Failure ContainerName:\(containerName)")
		case .restart:	String(localized: "Indicators.Container.Restart.Failure ContainerName:\(containerName)")
		case .kill:		String(localized: "Indicators.Container.Kill.Failure ContainerName:\(containerName)")
		case .pause:	String(localized: "Indicators.Container.Pause.Failure ContainerName:\(containerName)")
		case .unpause:	String(localized: "Indicators.Container.Unpause.Failure ContainerName:\(containerName)")
		}
	}
}
