//
//  ContainerContextMenu.swift
//  Harbour
//
//  Created by royal on 27/12/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

// MARK: - ContainerContextMenu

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
			ForEach(Item.sections(for: container, portainerStore: portainerStore), id: \.self) { section in
				Section {
					ForEach(section, id: \.self, content: menuItem)
				}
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

	@ViewBuilder
	private func menuItem(_ item: Item) -> some View {
		let label = Label(item.title, systemImage: item.icon)

		switch item {
		case .action(let action):
			Button {
				sceneDelegate.executeContainerAction(action, on: container, onSuccess: onContainerAction)
			} label: {
				label
			}
			.keyboardShortcut(item.keyboardShortcut)
		case .remove:
			Button(role: .destructive) {
				sceneDelegate.confirmRemovingContainer(container)
			} label: {
				label
			}
			.keyboardShortcut(item.keyboardShortcut)
			.tint(.red)
		case .sharePortainerURL(let url):
			ShareLink(item: url) {
				label
			}
			.keyboardShortcut(item.keyboardShortcut)
		}
	}
}

// MARK: - ContainerContextMenu+Item

extension ContainerContextMenu {
	/// An option in a container's menu.
	///
	/// The single source of truth for the SwiftUI menu above, which also builds the app menu,
	/// and the UIKit menu of the containers grid.
	enum Item: Hashable {
		case action(ContainerAction)
		case remove
		case sharePortainerURL(URL)

		/// Items available for `container`, grouped in sections.
		@MainActor
		static func sections(for container: Container, portainerStore: PortainerStore) -> [[Self]] {
			var sections: [[Self]] = []

			if !container._isStored {
				let actions = ContainerAction.actionsForState(container.state)
				if !actions.isEmpty {
					sections.append(actions.map { .action($0) })
				}
				sections.append([.remove])
			}

			if let url = PortainerDeeplink(baseURL: portainerStore.serverURL)?.containerURL(containerID: container.id, endpointID: portainerStore.selectedEndpoint?.id) {
				sections.append([.sharePortainerURL(url)])
			}

			return sections
		}

		var title: String {
			switch self {
			case .action(let action):	action.title
			case .remove:				String(localized: "Generic.Remove")
			case .sharePortainerURL:	String(localized: "Generic.SharePortainerURL")
			}
		}

		var icon: String {
			switch self {
			case .action(let action):	action.icon
			case .remove:				SFSymbol.remove
			case .sharePortainerURL:	SFSymbol.share
			}
		}

		var isDestructive: Bool {
			self == .remove
		}

		var keyboardShortcut: KeyboardShortcut {
			switch self {
			case .action(.start):		KeyboardShortcut("s", modifiers: .command)
			case .action(.stop):		KeyboardShortcut("s", modifiers: [.command, .shift])
			case .action(.restart):		KeyboardShortcut("r", modifiers: [.command, .shift])
			case .action(.kill):		KeyboardShortcut("k", modifiers: .command)
			case .action(.pause):		KeyboardShortcut("p", modifiers: .command)
			case .action(.unpause):		KeyboardShortcut("p", modifiers: [.command, .shift])
			case .remove:				KeyboardShortcut(.delete, modifiers: .command)
			case .sharePortainerURL:	KeyboardShortcut("u", modifiers: .command)
			}
		}
	}
}
