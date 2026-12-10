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
			let tintColor: Color
			let dismissType: Indicator.DismissType
			switch snapshot.state {
			case .queued, .running:
				icon = .progressIndicator
				tintColor = .gray
				dismissType = .manual
			case .success:
				icon = .systemImage(SFSymbol.checkmark)
				tintColor = .green
				dismissType = .automatic
			case .failure, .interrupted:
				icon = .systemImage(SFSymbol.error)
				tintColor = .red
				dismissType = .manual
			}

			return .init(
				id: self.id,
				icon: icon,
				// Name of the container or stack
				title: snapshot.descriptor.subtitle ?? snapshot.descriptor.title,
				subtitle: snapshot.descriptor.kind.indicatorStatus(for: snapshot.state),
				dismissType: dismissType,
				style: .init(iconStyle: .primary, tintColor: tintColor),
				// IndicatorsKit takes a nonisolated closure
				action: action.map { action in .execute { Task { @MainActor in action() } } }
			)
		}
	}
}

// MARK: - ActionQueue.Descriptor.Kind+IndicatorStatus

extension ActionQueue.Descriptor.Kind {
	/// Status presented below the name of the container or stack, e.g. `Stopped`.
	func indicatorStatus(for state: ActionQueue.State) -> String {
		let statuses: (running: String, success: String, failure: String) = switch self {
		case .createStack:
			(String(localized: "Indicators.Action.Create.Running"), String(localized: "Indicators.Action.Create.Success"), String(localized: "Indicators.Action.Create.Failure"))
		case .updateStack:
			(String(localized: "Indicators.Action.Update.Running"), String(localized: "Indicators.Action.Update.Success"), String(localized: "Indicators.Action.Update.Failure"))
		case .containerOperation(.execute(.start)), .stackOperation(.start):
			(String(localized: "Indicators.Action.Start.Running"), String(localized: "Indicators.Action.Start.Success"), String(localized: "Indicators.Action.Start.Failure"))
		case .containerOperation(.execute(.stop)), .stackOperation(.stop):
			(String(localized: "Indicators.Action.Stop.Running"), String(localized: "Indicators.Action.Stop.Success"), String(localized: "Indicators.Action.Stop.Failure"))
		case .containerOperation(.execute(.restart)):
			(String(localized: "Indicators.Action.Restart.Running"), String(localized: "Indicators.Action.Restart.Success"), String(localized: "Indicators.Action.Restart.Failure"))
		case .containerOperation(.execute(.kill)):
			(String(localized: "Indicators.Action.Kill.Running"), String(localized: "Indicators.Action.Kill.Success"), String(localized: "Indicators.Action.Kill.Failure"))
		case .containerOperation(.execute(.pause)):
			(String(localized: "Indicators.Action.Pause.Running"), String(localized: "Indicators.Action.Pause.Success"), String(localized: "Indicators.Action.Pause.Failure"))
		case .containerOperation(.execute(.unpause)):
			(String(localized: "Indicators.Action.Unpause.Running"), String(localized: "Indicators.Action.Unpause.Success"), String(localized: "Indicators.Action.Unpause.Failure"))
		case .containerOperation(.remove), .stackOperation(.remove):
			(String(localized: "Indicators.Action.Remove.Running"), String(localized: "Indicators.Action.Remove.Success"), String(localized: "Indicators.Action.Remove.Failure"))
		}

		return switch state {
		case .queued, .running:
			statuses.running
		case .success:
			statuses.success
		case .failure(let failure), .interrupted(let failure):
			String(localized: "Indicators.Action.Failure Status:\(statuses.failure) Reason:\(failure.description)")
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
}
