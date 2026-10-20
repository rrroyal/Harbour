//
//  FocusedValues+.swift
//  Harbour
//
//  Created by royal on 20/10/2026.
//  Copyright © 2026 shameful. All rights reserved.
//

import PortainerKit
import SwiftUI

extension FocusedValues {
	/// Delegate of the focused scene, letting app commands act on it.
	@Entry var sceneDelegate: SceneDelegate?

	/// Container shown by the focused scene, which the app menu's container commands act on.
	@Entry var container: Container?

	/// Stack shown by the focused scene, which the app menu's stack commands act on.
	@Entry var stack: Stack?
}
