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
	@Environment(SceneDelegate.self) private var sceneDelegate
	@Environment(PortainerStore.self) private var portainerStore
	var stack: Stack
	var setStackStateAction: (Bool) -> Void

	var body: some View {
		Group {
			if !stack._isStored {
				Button {
					Haptics.generateIfEnabled(.light)
					setStackStateAction(!stack.isOn)
				} label: {
					Label(
						stack.isOn ? "StackContextMenu.Stop" : "StackContextMenu.Start",
						systemImage: stack.isOn ? Stack.Status.inactive.icon : Stack.Status.active.icon
					)
				}
				.keyboardShortcut("s", modifiers: stack.isOn ? [.command, .shift] : .command)

				Divider()

				Button {
//					Haptics.generateIfEnabled(.sheetPresentation)
					sceneDelegate.stackSheet = .editStack(stack)
				} label: {
					Label("Generic.Edit", systemImage: SFSymbol.edit)
				}
				.keyboardShortcut("e", modifiers: .command)

				Button {
//					Haptics.generateIfEnabled(.sheetPresentation)
					sceneDelegate.stackSheet = .editStackFile(stack)
				} label: {
					Label("StackContextMenu.EditStackFile", systemImage: "doc.text")
				}
				.keyboardShortcut("e", modifiers: [.command, .option])

				Button(role: .destructive) {
					Haptics.generateIfEnabled(.warning)
					sceneDelegate.stackToRemove = stack
				} label: {
					Label("Generic.Remove", systemImage: SFSymbol.remove)
				}
				.keyboardShortcut(.delete, modifiers: .command)
				.tint(.red)
			}

			if let portainerDeeplinkURL = PortainerDeeplink(baseURL: portainerStore.serverURL)?.stackURL(stack: stack) {
				Divider()

				ShareLink("Generic.SharePortainerURL", item: portainerDeeplinkURL)
					.keyboardShortcut("u", modifiers: .command)
			}
		}
		.labelStyle(.titleAndIcon)
	}
}
