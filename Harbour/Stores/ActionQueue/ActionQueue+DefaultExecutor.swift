//
//  ActionQueue+DefaultExecutor.swift
//  Harbour
//

extension ActionQueue {
	nonisolated static func makeDefaultExecutor() -> any ActionExecuting {
		#if os(macOS)
		MacExecutor()
		#elseif os(iOS)
			if #available(iOS 26.0, *) {
				ContinuedProcessingExecutor()
			} else {
				LegacyIOSExecutor()
		}
		#else
		InProcessExecutor()
		#endif
	}
}
