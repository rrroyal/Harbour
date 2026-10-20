//
//  EnvironmentValues+.swift
//  Harbour
//
//  Created by royal on 23/07/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import SwiftUI

extension EnvironmentValues {
	/// An action that can handle provided error.
	@Entry
	var errorHandler = ErrorHandler()

	/// An action that presents a provided indicator.
	@Entry
	var presentIndicator = PresentIndicatorAction()

	/// Whether the view is shown in the sidebar column of a split view.
	@Entry
	var isInSidebar = false
}
