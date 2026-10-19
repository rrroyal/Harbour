//
//  SceneDelegate+Navigation.swift
//  Harbour
//
//  Created by royal on 26/03/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Navigation
import SwiftUI

// MARK: - SceneDelegate+DeeplinkHandlable

extension SceneDelegate: DeeplinkHandlable {
	@MainActor
	func resetSheets() {
		isLandingSheetPresented = false
		isSettingsSheetPresented = false
		stackSheet = nil
		isContainerChangesSheetPresented = false
		isActionQueueSheetPresented = false
		queuedActionSheet = nil
	}

	@MainActor
	func navigate(to tab: ViewTab) {
		activeTab = tab

		switch tab {
		case .containers:
			navigationState.containers.reset()
		case .stacks:
			navigationState.stacks.reset()
		}
	}

	@MainActor
	func navigate(to navigationItem: ContainerDetailsView.NavigationItem) {
		activeTab = .containers
		navigationState.containers = .init(selection: navigationItem)
	}

	@MainActor
	func navigate(to navigationItem: StackDetailsView.NavigationItem) {
		activeTab = .stacks
		navigationState.stacks = .init(selection: navigationItem)
	}

	@MainActor
	func handleURL(_ url: URL) {
		logger.notice("Opening from URL: \"\(url.absoluteString)\"")

		guard let destination = Deeplink.destination(from: url) else {
			logger.warning("Failed to create Deeplink.Destination from URL: \"\(url.absoluteString)\"")
			return
		}

		#if os(macOS)
		// Settings open in their own window (see `ContentView`), so this window's sheets can stay.
		if destination.host == .settings {
			isSettingsSheetPresented = true
			return
		}
		#endif

		resetSheets()

		// swiftlint:disable force_cast
		switch destination.host {
		case .containers:
			navigate(to: .containers)
		case .containerDetails:
			typealias DestinationView = ContainerDetailsView
			let destination = destination as! DestinationView.DeeplinkDestination

			navigate(to: DestinationView.navigationItem(for: destination))
			DestinationView.appendSubdestinations(of: destination, to: &navigationState.containers.path)
		case .stacks:
			navigate(to: .stacks)
		case .stackDetails:
			typealias DestinationView = StackDetailsView
			let destination = destination as! DestinationView.DeeplinkDestination

			navigate(to: DestinationView.navigationItem(for: destination))
			DestinationView.appendSubdestinations(of: destination, to: &navigationState.stacks.path)
		case .settings:
			isSettingsSheetPresented = true
		}
		// swiftlint:enable force_cast
	}
}

// MARK: - SceneDelegate+NavigationState

extension SceneDelegate {
	struct NavigationState {
		var containers = TabNavigationState<ContainerDetailsView.NavigationItem>()
		var stacks = TabNavigationState<StackDetailsView.NavigationItem>()
	}

	/// Navigation state of a single tab, displayed as a two-column `NavigationSplitView`.
	struct TabNavigationState<Item: NavigableItem> {
		/// Item displayed as the root of the detail column.
		var selection: Item?

		/// Subdestinations pushed onto the detail column, on top of the ``selection``.
		var path = NavigationPath()

		/// Column displayed on top when the split view is collapsed into a single column.
		var preferredCompactColumn: NavigationSplitViewColumn {
			get {
				selection != nil ? .detail : .sidebar
			}
			set {
				// The split view pops back to the sidebar; clear the detail column with it.
				if newValue == .sidebar {
					reset()
				}
			}
		}

		init(selection: Item? = nil) {
			self.selection = selection
		}

		mutating func reset() {
			selection = nil
			path = NavigationPath()
		}
	}
}
