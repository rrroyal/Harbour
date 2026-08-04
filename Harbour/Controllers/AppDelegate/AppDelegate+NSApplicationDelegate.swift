//
//  AppDelegate+NSApplicationDelegate.swift
//  Harbour
//
//  Created by royal on 30/03/2024.
//  Copyright © 2024 shameful. All rights reserved.
//

#if canImport(AppKit) && os(macOS)
import AppKit
import UserNotifications

extension AppDelegate: NSApplicationDelegate {
	func applicationDidFinishLaunching(_ notification: Notification) {
		UNUserNotificationCenter.current().delegate = self
//		for window in NSApplication.shared.windows {
//			window.titleVisibility = .hidden
//			window.titlebarAppearsTransparent = true
//			window.isOpaque = false
//			window.backgroundColor = NSColor.clear
//		}
	}
}
#endif
