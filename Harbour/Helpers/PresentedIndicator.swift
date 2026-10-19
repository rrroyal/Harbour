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
	case copied(String?)
	case serverSwitched(URL)
	case containerActionExecute(containerName: String, containerAction: ContainerAction, state: State, action: Action? = nil)
	case containerRemove(containerName: String, state: State, action: Action? = nil)
	case stackStartOrStop(stackName: String, started: Bool, state: State, action: Action? = nil)
	case stackCreate(stackName: String, state: State, action: Action? = nil)
	case stackUpdate(stackName: String, state: State, action: Action? = nil)
	case stackRemove(stackName: String, state: State, action: Action? = nil)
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
	}
}

// MARK: - PresentedIndicator+Identifiable

extension PresentedIndicator: Identifiable {
	var id: String {
		switch self {
		case .error(let error):
			"Error.\(String(describing: error).hashValue)"
		case .copied(let content):
			"Copied.\(content?.hashValue ?? UUID().hashValue)"
		case .serverSwitched:
			"ServerSwitched"
		case .containerActionExecute(let containerName, _, _, _):
			"ContainerActionExecute.\(containerName)"
		case .containerRemove(let containerName, _, _):
			"ContainerRemove.\(containerName)"
		case .stackStartOrStop(let stackName, _, _, _):
			"StackStartOrStop.\(stackName)"
		case .stackCreate(let stackName, _, _):
			"StackCreate.\(stackName)"
		case .stackUpdate(let stackName, _, _):
			"StackUpdate.\(stackName)"
		case .stackRemove(let stackName, _, _):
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
		case .copied(let content):
			return .init(
				id: self.id,
				icon: .systemImage(SFSymbol.copy),
				title: String(localized: "Indicators.Copied"),
				subtitle: content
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
		case .containerActionExecute(let containerName, let containerAction, let state, let action):
			let (icon, title, subtitle, tintColor): (Indicator.Icon, String, String?, Color) = switch state {
			case .loading:
				(.progressIndicator, containerAction.indicatorLoadingTitle(containerName: containerName), nil, containerAction.color)
			case .success:
				(.systemImage(containerAction.icon), containerAction.indicatorSuccessTitle(containerName: containerName), nil, containerAction.color)
			case .failure(let error):
				(.systemImage(SFSymbol.error), containerAction.indicatorFailureTitle(containerName: containerName), error.localizedDescription, .red)
			}

			// let expandedText: String? = if case let .failure(error) = state {
			// 	error.localizedDescription.localizedCapitalized
			// } else { nil }

			let indicatorAction: Indicator.ActionType? = if let action {
				.execute(action)
			} else {
				.none
			}

			return .init(
				id: self.id,
				icon: icon,
				title: title,
				subtitle: subtitle,
				expandedText: nil,
				dismissType: state != .loading ? .automatic : .manual,
				style: .init(
					iconStyle: state != .loading ? .primary : .secondary,
					tintColor: state != .loading ? tintColor : .gray
				),
				action: indicatorAction
			)
		case .containerRemove(let containerName, let state, let action):
			let (icon, title, subtitle): (Indicator.Icon, String, String?) = switch state {
			case .loading:
				(.progressIndicator, String(localized: "Indicators.Container.Remove.Loading ContainerName:\(containerName)"), nil)
			case .success:
				(.systemImage(SFSymbol.remove), String(localized: "Indicators.Container.Remove.Success ContainerName:\(containerName)"), nil)
			case .failure(let error):
				(.systemImage(SFSymbol.error), String(localized: "Indicators.Container.Remove.Failure ContainerName:\(containerName)"), error.localizedDescription)
			}

			// let expandedText: String? = if case let .failure(error) = state {
			// 	error.localizedDescription.localizedCapitalized
			// } else { nil }

			let indicatorAction: Indicator.ActionType? = if let action {
				.execute(action)
			} else {
				.none
			}

			return .init(
				id: self.id,
				icon: icon,
				title: title,
				subtitle: subtitle,
				expandedText: nil,
				dismissType: state != .loading ? .automatic : .manual,
				style: .init(
					iconStyle: state != .loading ? .primary : .secondary,
					tintColor: state != .loading ? .red : .gray
				),
				action: indicatorAction
			)
		case .stackStartOrStop(let stackName, let started, let state, let action):
			let (icon, title, subtitle, tintColor): (Indicator.Icon, String, String?, Color) = switch state {
			case .loading:
				(
					.progressIndicator,
					started
						? String(localized: "Indicators.Stack.Start.Loading StackName:\(stackName)")
						: String(localized: "Indicators.Stack.Stop.Loading StackName:\(stackName)"),
					nil,
					(started ? Stack.Status.active.color : Stack.Status.inactive.color)
				)
			case .success:
				(
					.systemImage(started ? Stack.Status.active.icon : Stack.Status.inactive.icon),
					started
						? String(localized: "Indicators.Stack.Start.Success StackName:\(stackName)")
						: String(localized: "Indicators.Stack.Stop.Success StackName:\(stackName)"),
					nil,
					(started ? Stack.Status.active.color : Stack.Status.inactive.color)
				)
			case .failure(let error):
				(
					.systemImage(SFSymbol.error),
					started
						? String(localized: "Indicators.Stack.Start.Failure StackName:\(stackName)")
						: String(localized: "Indicators.Stack.Stop.Failure StackName:\(stackName)"),
					error.localizedDescription,
					.red
				)
			}

			// let expandedText: String? = if case let .failure(error) = state {
			// 	error.localizedDescription.localizedCapitalized
			// } else { nil }

			let indicatorAction: Indicator.ActionType? = if let action {
				.execute(action)
			} else {
				.none
			}

			return .init(
				id: self.id,
				icon: icon,
				title: title,
				subtitle: subtitle,
				expandedText: nil,
				dismissType: state != .loading ? .automatic : .manual,
				style: .init(
					iconStyle: state != .loading ? .primary : .secondary,
					tintColor: state != .loading ? tintColor : .gray
				),
				action: indicatorAction
			)
		case .stackCreate(let stackName, let state, let action):
			let (icon, title, subtitle, tintColor): (Indicator.Icon, String, String?, Color) = switch state {
			case .loading:
				(.progressIndicator, String(localized: "Indicators.Stack.Create.Loading StackName:\(stackName)"), nil, .blue)
			case .success:
				(.systemImage("sparkles"), String(localized: "Indicators.Stack.Create.Success StackName:\(stackName)"), nil, .blue)
			case .failure(let error):
				(.systemImage(SFSymbol.error), String(localized: "CreateStackView.Alert.CreateFailed \(stackName)"), error.localizedDescription, .red)
			}

			// let expandedText: String? = if case let .failure(error) = state {
			// 	error.localizedDescription.localizedCapitalized
			// } else { nil }

			let indicatorAction: Indicator.ActionType? = if let action {
				.execute(action)
			} else {
				.none
			}

			return .init(
				id: self.id,
				icon: icon,
				title: title,
				subtitle: subtitle,
				expandedText: nil,
				dismissType: state != .loading ? .automatic : .manual,
				style: .init(
					iconStyle: state != .loading ? .primary : .secondary,
					tintColor: state != .loading ? tintColor : .gray
				),
				action: indicatorAction
			)
		case .stackUpdate(let stackName, let state, let action):
			let (icon, title, subtitle, tintColor): (Indicator.Icon, String, String?, Color) = switch state {
			case .loading:
				(.progressIndicator, String(localized: "Indicators.Stack.Update.Loading StackName:\(stackName)"), nil, .blue)
			case .success:
				(.systemImage("sparkles"), String(localized: "Indicators.Stack.Update.Success StackName:\(stackName)"), nil, .blue)
			case .failure(let error):
				(.systemImage(SFSymbol.error), String(localized: "CreateStackView.Alert.UpdateFailed \(stackName)"), error.localizedDescription, .red)
			}

			// let expandedText: String? = if case let .failure(error) = state {
			// 	error.localizedDescription.localizedCapitalized
			// } else { nil }

			let indicatorAction: Indicator.ActionType? = if let action {
				.execute(action)
			} else {
				.none
			}

			return .init(
				id: self.id,
				icon: icon,
				title: title,
				subtitle: subtitle,
				expandedText: nil,
				dismissType: state != .loading ? .automatic : .manual,
				style: .init(
					iconStyle: state != .loading ? .primary : .secondary,
					tintColor: state != .loading ? tintColor : .gray
				),
				action: indicatorAction
			)
		case .stackRemove(let stackName, let state, let action):
			let (icon, title, subtitle): (Indicator.Icon, String, String?) = switch state {
			case .loading:
				(.progressIndicator, String(localized: "Indicators.Stack.Remove.Loading StackName:\(stackName)"), nil)
			case .success:
				(.systemImage(SFSymbol.remove), String(localized: "Indicators.Stack.Remove.Success StackName:\(stackName)"), nil)
			case .failure(let error):
				(.systemImage(SFSymbol.error), String(localized: "Indicators.Stack.Remove.Failure StackName:\(stackName)"), error.localizedDescription)
			}

			// let expandedText: String? = if case let .failure(error) = state {
			// 	error.localizedDescription.localizedCapitalized
			// } else { nil }

			let indicatorAction: Indicator.ActionType? = if let action {
				.execute(action)
			} else {
				.none
			}

			return .init(
				id: self.id,
				icon: icon,
				title: title,
				subtitle: subtitle,
				expandedText: nil,
				dismissType: state != .loading ? .automatic : .manual,
				style: .init(
					iconStyle: state != .loading ? .primary : .secondary,
					tintColor: state != .loading ? .red : .gray
				),
					action: indicatorAction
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
