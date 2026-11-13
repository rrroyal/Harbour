//
//  ContainerContextMenu.swift
//  Harbour
//
//  Created by royal on 27/12/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
import SwiftUI

// MARK: - ContainerContextMenu

struct ContainerContextMenu: View {
	@Environment(PortainerStore.self) private var portainerStore
	/// Optional, as the app menu has no scene to act on while no window is focused.
	@Environment(SceneDelegate.self) private var sceneDelegate: SceneDelegate?
	/// Container to act on. Without one, there's nothing to act on, so all items are unavailable.
	var container: Container?
	/// Whether to show unavailable items disabled, as menu bar menus do, rather than hiding them, as context menus do.
	var showsUnavailableItems = false
	/// Asks to confirm removing the container, in a dialog anchored to the view showing the menu.
	/// Without it, the window asks instead - for menus without a view to anchor the dialog to.
	var removeAction: ((Container) -> Void)?

//	@ViewBuilder
//	private var attachButton: some View {
//		Button(action: attachAction) {
//			Label("ContainerContextMenu.Attach", systemImage: SFSymbol.terminal)
//		}
//	}

	var body: some View {
		let portainerURL = container.flatMap { Item.portainerURL(for: $0, portainerStore: portainerStore) }
		let sections: [[Item]] = if showsUnavailableItems {
			Item.allSections
		} else if let container {
			Item.sections(for: container, portainerURL: portainerURL)
		} else {
			[]
		}

		Group {
			ForEach(sections, id: \.self) { section in
				Section {
					ForEach(section, id: \.self) { item in
						menuItem(item, portainerURL: portainerURL)
							.disabled(!(container.map { item.isAvailable(for: $0, portainerURL: portainerURL) } ?? false))
					}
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

	private func menuItem(_ item: Item, portainerURL: URL?) -> some View {
		let label = Label(item.title, systemImage: item.icon)

		return Group {
			switch item {
			case .action(let action):
				Button {
					if let container {
						sceneDelegate?.executeContainerAction(action, on: container)
					}
				} label: {
					label
				}
			case .remove:
				Button(role: .destructive) {
					guard let container else { return }
					if let removeAction {
						Haptics.generateIfEnabled(.warning)
						removeAction(container)
					} else {
						sceneDelegate?.confirmRemovingContainer(container)
					}
				} label: {
					label
				}
				.tint(.red)
			case .sharePortainerURL:
				if let portainerURL {
					ShareLink(item: portainerURL) {
						label
					}
				} else {
					// Disabled placeholder, keeping the item in menus showing unavailable items.
					Button { } label: {
						label
					}
				}
			}
		}
		.keyboardShortcut(item.keyboardShortcut)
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
		case sharePortainerURL

		/// Every item, grouped in sections, for menus showing unavailable items too.
		static let allSections: [[Self]] = [
			[.action(.start), .action(.stop), .action(.restart), .action(.pause), .action(.unpause), .action(.kill)],
			[.remove],
			[.sharePortainerURL]
		]

		/// Items available for `container`, grouped in sections, ordered by relevance to its state.
		static func sections(for container: Container, portainerURL: URL?) -> [[Self]] {
			[
				ContainerAction.actionsForState(container.state).map { .action($0) },
				[.remove],
				[.sharePortainerURL]
			]
			.map { $0.filter { $0.isAvailable(for: container, portainerURL: portainerURL) } }
			.filter { !$0.isEmpty }
		}

		/// URL of `container` in the Portainer web UI, shared by ``sharePortainerURL``.
		@MainActor
		static func portainerURL(for container: Container, portainerStore: PortainerStore) -> URL? {
			PortainerDeeplink(baseURL: portainerStore.serverURL)?.containerURL(containerID: container.id, endpointID: portainerStore.selectedEndpoint?.id)
		}

		func isAvailable(for container: Container, portainerURL: URL?) -> Bool {
			switch self {
			case .action(let action):	!container._isStored && ContainerAction.actionsForState(container.state).contains(action)
			case .remove:				!container._isStored
			case .sharePortainerURL:	portainerURL != nil
			}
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
