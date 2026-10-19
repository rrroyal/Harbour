//
//  PortainerClient.ClientError+LocalizedError.swift
//  Harbour
//
//  Created by royal on 06/06/2023.
//  Copyright © 2023 shameful. All rights reserved.
//

import Foundation
import PortainerKit

extension PortainerClient.ClientError: @retroactive LocalizedError {
	public var errorDescription: String? {
		switch self {
		case .notSetup:
			PortainerError.notSetup.errorDescription
		case .responseCodeUnacceptable(let code):
			String(localized: "PortainerKit.ClientError.ResponseCodeUnacceptable Code:\(code)")
		case .decodingFailed:
			String(localized: "PortainerKit.ClientError.DecodingFailed")
		case .encodingFailed:
			String(localized: "PortainerKit.ClientError.EncodingFailed")
		}
	}

	public var recoverySuggestion: String? {
		switch self {
		case .notSetup:
			PortainerError.notSetup.recoverySuggestion
		case .responseCodeUnacceptable(401), .responseCodeUnacceptable(403):
			String(localized: "PortainerKit.ClientError.ResponseCodeUnacceptable.Unauthorized.RecoverySuggestion")
		case .responseCodeUnacceptable(500...599):
			String(localized: "PortainerKit.ClientError.ResponseCodeUnacceptable.ServerError.RecoverySuggestion")
		case .responseCodeUnacceptable:
			nil
		case .decodingFailed:
			nil
		case .encodingFailed:
			nil
		}
	}
}
