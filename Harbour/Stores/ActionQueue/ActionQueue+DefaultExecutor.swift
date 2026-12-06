//
//  ActionQueue+DefaultExecutor.swift
//  Harbour
//

extension ActionQueue {
	nonisolated static func makeDefaultExecutor() -> any ActionExecuting {
		#if os(macOS) || targetEnvironment(macCatalyst)
		MacExecutor()
		#elseif os(iOS)
		#if targetEnvironment(simulator)
		// BGTaskScheduler isn't available in the Simulator
		BackgroundTimeExecutor()
		#else
		if #available(iOS 26.0, *) {
			ContinuedProcessingExecutor()
		} else {
			BackgroundTimeExecutor()
		}
		#endif
		#endif
	}
}
