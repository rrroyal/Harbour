//
//  ActionQueue+DefaultExecutor.swift
//  Harbour
//

extension ActionQueue {
	static func makeDefaultExecutor() -> any ActionExecuting {
		#if os(macOS)
		MacExecutor()
		#elseif os(iOS)
		if #available(iOS 26.0, *) {
			ContinuedProcessingExecutor()
		} else {
			InProcessExecutor()
		}
		#else
		InProcessExecutor()
		#endif
	}
}
