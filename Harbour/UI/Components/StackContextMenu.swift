//
//  StackContextMenu.swift
//  Harbour
//
//  Created by royal on 03/05/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
import SwiftUI

// MARK: - StackContextMenu

struct StackContextMenu: View {
	/// Optional, as the app menu has no scene to act on while no window is focused.
	@Environment(SceneDelegate.self) private var sceneDelegate: SceneDelegate?
	@Environment(PortainerStore.self) private var portainerStore
	/// Stack to act on. Without one, there's nothing to act on, so all items are unavailable.
	var stack: Stack?
	/// Whether to show unavailable items disabled, as menu bar menus do, rather than hiding them, as context menus do.
	var showsUnavailableItems = false
	/// Asks to confirm removing the stack, in a dialog anchored to the view showing the menu.
	/// Without it, the window asks instead - for menus without a view to anchor the dialog to.
	var removeAction: ((Stack) -> Void)?

	var body: some View {
		let isEditable = !(stack?._isStored ?? true)
		let portainerURL = stack.flatMap { PortainerDeeplink(baseURL: portainerStore.serverURL)?.stackURL(stack: $0) }

		Group {
			Section {
				item(isAvailable: isEditable && !(stack?.isOn ?? true)) {
					Button {
						if let stack {
							sceneDelegate?.setStackState(stack, started: true)
						}
					} label: {
						Label("StackContextMenu.Start", systemImage: Stack.Status.active.icon)
					}
					.keyboardShortcut("s", modifiers: .command)
				}

				item(isAvailable: isEditable && (stack?.isOn ?? false)) {
					Button {
						if let stack {
							sceneDelegate?.setStackState(stack, started: false)
						}
					} label: {
						Label("StackContextMenu.Stop", systemImage: Stack.Status.inactive.icon)
					}
					.keyboardShortcut("s", modifiers: [.command, .shift])
				}
			}

			Section {
				item(isAvailable: isEditable) {
					Button {
						if let stack {
							sceneDelegate?.stackSheet = .edit(stack)
						}
					} label: {
						Label("Generic.Edit", systemImage: SFSymbol.edit)
					}
					.keyboardShortcut("e", modifiers: .command)
				}
			}

			Section {
				item(isAvailable: isEditable) {
					Button(role: .destructive) {
						guard let stack else { return }
						if let removeAction {
							Haptics.generateIfEnabled(.warning)
							removeAction(stack)
						} else {
							sceneDelegate?.confirmRemovingStack(stack)
						}
					} label: {
						Label("Generic.Remove", systemImage: SFSymbol.remove)
					}
					.keyboardShortcut(.delete, modifiers: .command)
					.tint(.red)
				}
			}

			Section {
				item(isAvailable: portainerURL != nil) {
					if let portainerURL {
						ShareLink("Generic.SharePortainerURL", item: portainerURL)
					} else {
						// Disabled placeholder, keeping the item in menus showing unavailable items.
						Button("Generic.SharePortainerURL", systemImage: SFSymbol.share) { }
					}
				}
				.keyboardShortcut("u", modifiers: .command)
			}
		}
		.labelStyle(.titleAndIcon)
	}

	/// Shows `content` disabled when unavailable in menus showing unavailable items, and hides it otherwise.
	@ViewBuilder @inline(always)
	private func item(isAvailable: Bool, @ViewBuilder content: () -> some View) -> some View {
		if isAvailable || showsUnavailableItems {
			content()
				.disabled(!isAvailable)
		}
	}
}
