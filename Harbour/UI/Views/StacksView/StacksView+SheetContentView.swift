//
//  StacksView+SheetContentView.swift
//  Harbour
//
//  Created by royal on 24/07/2025.
//  Copyright © 2025 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

extension StacksView {
	struct SheetContentView: View {
		@Environment(PortainerStore.self) private var portainerStore

		let stack: Stack?
		let mode: CreateStackView.Mode

		var body: some View {
			NavigationStack {
				CreateStackView(
					portainerStore: portainerStore,
					existingStack: stack,
					mode: mode
				)
			}
			#if os(macOS)
			.sheetMinimumFrame(width: 380, height: 400)
			#endif
		}
	}
}

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore.preview(preferences: preferences)
	StacksView.SheetContentView(stack: nil, mode: .creator)
		.withEnvironment(appState: AppState(portainerStore: portainerStore), preferences: preferences, portainerStore: portainerStore)
		.environment(SceneDelegate())
}
