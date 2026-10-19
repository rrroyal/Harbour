//
//  StacksView+CreatorSheetContentView.swift
//  Harbour
//
//  Created by royal on 14/06/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

extension StacksView {
	struct CreatorSheetContentView: View {
		@Environment(SceneDelegate.self) private var sceneDelegate
		@Environment(PortainerStore.self) private var portainerStore

		var stack: Stack?

		var body: some View {
			NavigationStack {
				CreateStackCreatorView(
					portainerStore: portainerStore,
					existingStack: stack,
					onStackCreation: { _ in
						portainerStore.refreshStacks()
						portainerStore.refreshContainers()
					},
					onEditStackFile: stack.map { stack in
						{ sceneDelegate.stackSheet = .editStackFile(stack) }
					}
				)
				#if os(iOS)
				.navigationBarTitleDisplayMode(.inline)
				#endif
				.addingCloseButton()
			}
		}
	}
}

#Preview {
	let preferences = Preferences()
	let portainerStore = PortainerStore(preferences: preferences)
	StacksView.CreatorSheetContentView()
		.environment(portainerStore)
		.environment(SceneDelegate())
}
