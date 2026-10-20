//
//  ContainerContextMenu.swift
//  Harbour
//
//  Created by royal on 27/12/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import IndicatorsKit
import PortainerKit
import SwiftUI

struct ContainerContextMenu: View {
	@Environment(PortainerStore.self) private var portainerStore
	@Environment(SceneDelegate.self) private var sceneDelegate
	var container: Container
	var onContainerAction: () -> Void

//	@ViewBuilder
//	private var attachButton: some View {
//		Button(action: attachAction) {
//			Label("ContainerContextMenu.Attach", systemImage: SFSymbol.terminal)
//		}
//	}

	var body: some View {
		Group {
			if !container._isStored {
				ForEach(ContainerAction.actionsForState(container.state), id: \.rawValue) { action in
					Button {
						sceneDelegate.executeContainerAction(action, on: container, onSuccess: onContainerAction)
					} label: {
						Label(action.title, systemImage: action.icon)
					}
					.keyboardShortcut(keyboardShortcut(for: action))
				}

				Divider()

				Button(role: .destructive) {
					Haptics.generateIfEnabled(.warning)
					sceneDelegate.containerToRemove = container
				} label: {
					Label("Generic.Remove", systemImage: SFSymbol.remove)
				}
				.keyboardShortcut(.delete, modifiers: .command)
				.tint(.red)
			}

			if let portainerDeeplinkURL = PortainerDeeplink(baseURL: portainerStore.serverURL)?.containerURL(containerID: container.id, endpointID: portainerStore.selectedEndpoint?.id) {
				Divider()

				ShareLink("Generic.SharePortainerURL", item: portainerDeeplinkURL)
					.keyboardShortcut("u", modifiers: .command)
			}

//			#if ENABLE_PREVIEW_FEATURES
//			Divider()
//
//			if containerState.isRunning {
//				attachButton
//			}
//			#endif
		}
		.labelStyle(.titleAndIcon)
	}
}

// MARK: - ContainerContextMenu+Actions

private extension ContainerContextMenu {
	func keyboardShortcut(for action: ContainerAction) -> KeyboardShortcut {
		switch action {
		case .start:	KeyboardShortcut("s", modifiers: .command)
		case .stop:		KeyboardShortcut("s", modifiers: [.command, .shift])
		case .restart:	KeyboardShortcut("r", modifiers: [.command, .shift])
		case .kill:		KeyboardShortcut("k", modifiers: .command)
		case .pause:	KeyboardShortcut("p", modifiers: .command)
		case .unpause:	KeyboardShortcut("p", modifiers: [.command, .shift])
		}
	}
}
