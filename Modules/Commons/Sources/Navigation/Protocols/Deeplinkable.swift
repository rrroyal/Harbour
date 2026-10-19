//
//  Deeplinkable.swift
//  Navigation
//
//  Created by royal on 26/03/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import SwiftUI

/// A type that can be used for deeplinking and programmatic navigation.
///
/// Conform views to this protocol to make them applicable for deeplink navigation:
///
///     struct DetailsView: View {
///         @Bindable var navigationPath: NavigationPath
///         var navigationItem: NavigationItem
///
///         var body: some View {
///             NavigationStack(path: $navigationPath) {
///                 List {
///                     Text(navigationItem.id)
///
///                     NavigationLink(value: Subdestination.settings) {
///                         Text("Settings")
///                     }
///                 }
///                 .navigationDestination(for: Subdestination.self) { subdestination in
///                     switch subdestination {
///                     case .settings:
///                         SettingsView()
///                     }
///                 }
///             }
///         }
///     }
///
///     extension DetailsView: Deeplinkable {
///         struct NavigationItem: Hashable {
///             var id: String
///         }
///
///         enum Subdestination: String {
///             case settings
///         }
///
///         var destination: Deeplink.Destination {
///             .details(navigationItem.id)
///         }
///
///         static func navigationItem(for deeplink: DeeplinkDestination) -> NavigationItem {
///             NavigationItem(id: deeplink.id)
///         }
///
///         static func appendSubdestinations(of deeplink: DeeplinkDestination, to navigationPath: inout NavigationPath) {
///             guard let subdestination = deeplink.subdestination else { return }
///             subdestination
///                 .compactMap { Subdestination(rawValue: $0) }
///                 .forEach { navigationPath.append($0) }
///         }
///     }
///
public protocol Deeplinkable: Navigable {
	associatedtype DeeplinkDestination = Deeplink.Destination

	/// Deeplink destination for this object.
	@MainActor
	var deeplinkDestination: DeeplinkDestination { get }

	/// Creates the item navigating to this view for the supplied deeplink.
	///
	/// The returned item identifies the root of this view, which a `NavigationSplitView` displays in its detail column.
	///
	/// - Parameter deeplink: Deeplink to resolve
	/// - Returns: Item navigating to this view
	@MainActor
	static func navigationItem(for deeplink: DeeplinkDestination) -> NavigationItem

	/// Appends the deeplink's subdestinations to the supplied navigation path.
	///
	/// The path contains only the destinations *within* this view; the view itself is identified by ``navigationItem(for:)``.
	///
	/// - Parameters:
	///   - deeplink: Deeplink to handle
	///   - navigationPath: Navigation path of this view
	@MainActor
	static func appendSubdestinations(of deeplink: DeeplinkDestination, to navigationPath: inout NavigationPath)
}
