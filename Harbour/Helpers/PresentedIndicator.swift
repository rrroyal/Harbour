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
	typealias Action = @Sendable () -> Void

	case error(Error)
	case copied
	case serverSwitched(URL)
	case containerActionExecute(containerName: String, containerAction: ContainerAction, state: State)
	case containerRemove(containerName: String, state: State)
	case stackStartOrStop(stackName: String, started: Bool, state: State)
	case stackRemove(stackName: String, state: State)
	case queuedAction(snapshot: ActionQueue.Snapshot, action: Action? = nil)
}

// MARK: - PresentedIndicator+State

extension PresentedIndicator {
	enum State: Equatable {
		static func == (lhs: PresentedIndicator.State, rhs: PresentedIndicator.State) -> Bool {
			switch (lhs, rhs) {
			case (.loading, .loading): true
			case (.success, .success): true
			case (.failure(let error1), .failure(let error2)): error1 == error2
			default: false
			}
		}

		case loading
		case success
		case failure(Error)

		var errorDescription: String? {
			if case .failure(let error) = self { error.localizedDescription } else { nil }
		}
	}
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
		case .containerActionExecute(let containerName, _, _):
			"ContainerActionExecute.\(containerName)"
		case .containerRemove(let containerName, _):
			"ContainerRemove.\(containerName)"
		case .stackStartOrStop(let stackName, _, _):
			"StackStartOrStop.\(stackName)"
		case .stackRemove(let stackName, _):
			"StackRemove.\(stackName)"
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
		case .containerActionExecute(let containerName, let containerAction, let state):
			let (icon, title, tintColor) = switch state {
			case .loading:
				(Indicator.Icon.progressIndicator, containerAction.indicatorLoadingTitle(containerName: containerName), containerAction.color)
			case .success:
				(Indicator.Icon.systemImage(containerAction.icon), containerAction.indicatorSuccessTitle(containerName: containerName), containerAction.color)
			case .failure:
				(Indicator.Icon.systemImage(SFSymbol.error), containerAction.indicatorFailureTitle(containerName: containerName), Color.red)
			}
			return actionIndicator(icon: icon, title: title, tintColor: tintColor, state: state)
		case .containerRemove(let containerName, let state):
			let (icon, title) = switch state {
			case .loading:
				(Indicator.Icon.progressIndicator, String(localized: "Indicators.Container.Remove.Loading ContainerName:\(containerName)"))
			case .success:
				(Indicator.Icon.systemImage(SFSymbol.remove), String(localized: "Indicators.Container.Remove.Success ContainerName:\(containerName)"))
			case .failure:
				(Indicator.Icon.systemImage(SFSymbol.error), String(localized: "Indicators.Container.Remove.Failure ContainerName:\(containerName)"))
			}
			return actionIndicator(icon: icon, title: title, tintColor: .red, state: state)
		case .stackStartOrStop(let stackName, let started, let state):
			let (icon, title, tintColor) = switch state {
			case .loading:
				(
					Indicator.Icon.progressIndicator,
					started
						? String(localized: "Indicators.Stack.Start.Loading StackName:\(stackName)")
						: String(localized: "Indicators.Stack.Stop.Loading StackName:\(stackName)"),
					(started ? Stack.Status.active.color : Stack.Status.inactive.color)
				)
			case .success:
				(
					Indicator.Icon.systemImage(started ? Stack.Status.active.icon : Stack.Status.inactive.icon),
					started
						? String(localized: "Indicators.Stack.Start.Success StackName:\(stackName)")
						: String(localized: "Indicators.Stack.Stop.Success StackName:\(stackName)"),
					(started ? Stack.Status.active.color : Stack.Status.inactive.color)
				)
			case .failure:
				(
					Indicator.Icon.systemImage(SFSymbol.error),
					started
						? String(localized: "Indicators.Stack.Start.Failure StackName:\(stackName)")
						: String(localized: "Indicators.Stack.Stop.Failure StackName:\(stackName)"),
					Color.red
				)
			}
			return actionIndicator(icon: icon, title: title, tintColor: tintColor, state: state)
		case .stackRemove(let stackName, let state):
			let (icon, title) = switch state {
			case .loading:
				(Indicator.Icon.progressIndicator, String(localized: "Indicators.Stack.Remove.Loading StackName:\(stackName)"))
			case .success:
				(Indicator.Icon.systemImage(SFSymbol.remove), String(localized: "Indicators.Stack.Remove.Success StackName:\(stackName)"))
			case .failure:
				(Indicator.Icon.systemImage(SFSymbol.error), String(localized: "Indicators.Stack.Remove.Failure StackName:\(stackName)"))
			}
			return actionIndicator(icon: icon, title: title, tintColor: .red, state: state)
		case .queuedAction(let snapshot, let action):
			let icon: Indicator.Icon
			let title: String
			let subtitle: String?
			let tintColor: Color
			let dismissType: Indicator.DismissType
			switch snapshot.state {
			case .queued, .running:
				icon = .progressIndicator
				title = snapshot.descriptor.title
				subtitle = snapshot.descriptor.subtitle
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
				action: action.map(Indicator.ActionType.execute)
			)
		}
	}

	private func actionIndicator(icon: Indicator.Icon, title: String, tintColor: Color, state: State) -> Indicator {
		.init(
			id: self.id,
			icon: icon,
			title: title,
			subtitle: state.errorDescription,
			dismissType: state != .loading ? .automatic : .manual,
			style: .init(
				iconStyle: state != .loading ? .primary : .secondary,
				tintColor: state != .loading ? tintColor : .gray
			)
		)
	}
}

// MARK: - ContainerAction+IndicatorTitles

private extension ContainerAction {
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
