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
	func navigate(to navigationItem: ContainerDetailsView.NavigationItem, subdestinations: [ContainerDetailsView.Subdestination] = []) {
		activeTab = .containers
		navigationState.containers.show(navigationItem, subdestinations: subdestinations)
	}

	@MainActor
	func navigate(to navigationItem: StackDetailsView.NavigationItem, subdestinations: [StackDetailsView.Subdestination] = []) {
		activeTab = .stacks
		navigationState.stacks.show(navigationItem, subdestinations: subdestinations)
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

			navigate(
				to: DestinationView.navigationItem(for: destination),
				subdestinations: DestinationView.subdestinations(for: destination)
			)
		case .stacks:
			navigate(to: .stacks)
		case .stackDetails:
			typealias DestinationView = StackDetailsView
			let destination = destination as! DestinationView.DeeplinkDestination

			navigate(
				to: DestinationView.navigationItem(for: destination),
				subdestinations: DestinationView.subdestinations(for: destination)
			)
		case .settings:
			isSettingsSheetPresented = true
		}
		// swiftlint:enable force_cast
	}
}

// MARK: - SceneDelegate+NavigationState

extension SceneDelegate {
	struct NavigationState {
		var containers = TabNavigationState<ContainerDetailsView>()
		var stacks = TabNavigationState<StackDetailsView>()
	}

	/// Navigation state of a single tab: the item selected in the sidebar, and the subdestinations pushed on top of it.
	struct TabNavigationState<Destination: Navigable> {
		typealias Item = Destination.NavigationItem
		typealias Subdestination = Destination.Subdestination

		/// Item selected in the sidebar, displayed in the detail.
		var selection: Item? {
			didSet {
				// Subdestinations belong to the previous selection.
				if selection != oldValue {
					storedSubdestinations = []
					storedCompactPath = Self.compactPath(selection: selection, subdestinations: [])
					pendingSubdestinations = []
				}
			}
		}

		/// Subdestinations pushed on top of the ``selection`` in regular widths, in the detail column of a `NavigationSplitView`.
		var subdestinations: [Subdestination] {
			get { storedSubdestinations }
			set {
				storedSubdestinations = newValue
				storedCompactPath = Self.compactPath(selection: selection, subdestinations: newValue)
			}
		}

		/// Navigation path in compact widths, where a `NavigationStack` pushes the ``selection`` and its subdestinations from the list.
		///
		/// `NavigationPath` can't be read back, so the subdestinations pushed onto it aren't tracked in ``subdestinations``.
		var compactPath: NavigationPath {
			get { storedCompactPath }
			set {
				storedCompactPath = newValue
				storedSubdestinations = []
				if newValue.isEmpty {
					selection = nil
				}
			}
		}

		/// Subdestinations to push once the detail shows the ``selection``.
		///
		/// They're pushed by the detail itself, as it declares their destinations, and as
		/// `NavigationSplitView` resets the detail column whenever the selection changes.
		private(set) var pendingSubdestinations: [Subdestination] = []

		private var storedSubdestinations: [Subdestination] = []
		private var storedCompactPath = NavigationPath()

		/// Shows `item` in the detail, with `subdestinations` pushed on top of it.
		mutating func show(_ item: Item, subdestinations: [Subdestination] = []) {
			selection = item
			self.subdestinations = []
			pendingSubdestinations = subdestinations
		}

		/// Pushes the ``pendingSubdestinations``; call once the detail shows the ``selection``.
		mutating func pushPendingSubdestinations() {
			guard !pendingSubdestinations.isEmpty else { return }
			subdestinations = pendingSubdestinations
			pendingSubdestinations = []
		}

		mutating func reset() {
			selection = nil
		}

		private static func compactPath(selection: Item?, subdestinations: [Subdestination]) -> NavigationPath {
			guard let selection else { return NavigationPath() }
			var path = NavigationPath([selection])
			subdestinations.forEach { path.append($0) }
			return path
		}
	}
}
