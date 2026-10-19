//
//  Indicator+ErrorInit.swift
//  Harbour
//
//  Created by royal on 29/09/2022.
//  Copyright © 2023 shameful. All rights reserved.
//

import IndicatorsKit
import SwiftUI

extension Indicator {
	init(error: Error) {
		let title = String(localized: "Indicators.Error")
		let subtitle = [error.localizedDescription, (error as? LocalizedError)?.failureReason]
			.compactMap { $0?.isEmpty == false ? $0 : nil }
			.joined(separator: "\n")

		self.init(
			id: "Error.\(title.hashValue).\(subtitle.hashValue)",
			title: title,
			subtitle: subtitle,
			style: .error
		)
	}
}
