//
//  KeyValueEntry.swift
//  Harbour
//
//  Created by royal on 15/04/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

import Foundation

// MARK: - KeyValueEntry

struct KeyValueEntry: Codable, Identifiable, Hashable, Sendable {
	var id: Int { hashValue }

	var key: String
	var value: String
}

extension [KeyValueEntry] {
	func sorted() -> Self {
		sorted { ($0.key + $0.value).localizedCaseInsensitiveCompare($1.key + $1.value) == .orderedAscending }
	}
}
