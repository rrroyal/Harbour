//
//  StacksView+StacksList.swift
//  Harbour
//
//  Created by royal on 24/07/2025.
//  Copyright © 2025 shameful. All rights reserved.
//

import CommonHaptics
import PortainerKit
import SwiftUI

extension StacksView {
	struct StacksList: View {
		@Environment(SceneDelegate.self) private var sceneDelegate
		@Environment(StacksView.ViewModel.self) private var viewModel
		@Environment(PortainerStore.self) private var portainerStore
		var stacks: [StacksView.StackItem]
		var filterByStackNameAction: (String) -> Void

		var body: some View {
			@Bindable var sceneDelegate = sceneDelegate
			let containersByStack = Dictionary(grouping: portainerStore.containers, by: \.stack)

			List(selection: $sceneDelegate.navigationState.stacks.selection) {
				ForEach(stacks) { stackItem in
					let containers = containersByStack[stackItem.name] ?? []

					Group {
						if stackItem.stack != nil {
							StackCell(
								stackItem,
								containers: containers,
								filterAction: { filterByStackNameAction(stackItem.name) }
							)
							.tag(StackDetailsView.NavigationItem(stackID: stackItem.id, stackName: stackItem.name))
						} else {
							StackCell(
								stackItem,
								containers: containers,
								filterAction: { filterByStackNameAction(stackItem.name) }
							)
						}
					}
					#if os(macOS)
					.padding(.horizontal, 8)
					.padding(.vertical, 4)
					.listRowSeparator(.hidden)
					#endif
					.groupedListRowBackground(isSelected: sceneDelegate.navigationState.stacks.selection?.stackID == stackItem.id)
					.confirmationDialog(
						"StacksView.RemoveStackAlert.Title StackName:\(sceneDelegate.stackToRemove?.name ?? "")",
						item: $sceneDelegate.stackToRemove,
						titleVisibility: .visible
					) { stack in
						Button("StacksView.RemoveStackAlert.Remove", role: .destructive) {
							Haptics.generateIfEnabled(.heavy)
							sceneDelegate.removeStack(stack)
						}
						.tint(.red)

						Button("Generic.Cancel", role: .cancel) { }
					} message: { _ in
						Text("StacksView.RemoveStackAlert.Message")
					}
				}
			}
			#if os(iOS)
			.listStyle(.insetGrouped)
			#elseif os(macOS)
			.listStyle(.inset)
			#endif
			.animation(.default, value: stacks)
		}
	}
}
