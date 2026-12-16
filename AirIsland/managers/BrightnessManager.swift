//  BrightnessManager.swift
//  AirIsland
//
//  Created by JeanLouis on 08/22/24.

import AppKit

@MainActor
final class BrightnessManager: ObservableObject {
	static let shared = BrightnessManager()

	@Published private(set) var rawBrightness: Float = 0

	private let client = XPCHelperClient.shared
	private var pendingDelta: Float = 0
	private var pendingAbsolute: Float?
	private var cachedTarget: Float?
	private var lastAdjustedUptime: TimeInterval = 0
	private var applyTask: Task<Void, Never>?

	private init() { refresh() }

	func refresh() {
		Task { @MainActor in
			if let current = await client.currentScreenBrightness() {
				self.rawBrightness = current
			}
		}
	}

	func setRelative(delta: Float) {
		pendingDelta += delta
		scheduleApply(postHUD: true)
	}

	func setAbsolute(value: Float) {
		pendingDelta = 0
		pendingAbsolute = max(0, min(1, value))
		scheduleApply(postHUD: false)
	}

	private func scheduleApply(postHUD: Bool) {
		if postHUD, let base = activeBaseValue() {
			let preview = max(0, min(1, base + pendingDelta))
			ActivityCoordinator.shared.post(.brightness, value: Double(preview))
		}
		guard applyTask == nil else { return }
		applyTask = Task { @MainActor [weak self] in
			guard let self else { return }
			defer { self.applyTask = nil }
			while self.pendingAbsolute != nil || self.pendingDelta != 0 {
				let target: Float
				let shouldPostHUD: Bool
				if let absVal = self.pendingAbsolute {
					self.pendingAbsolute = nil
					self.pendingDelta = 0
					target = absVal
					shouldPostHUD = false
				} else {
					let delta = self.pendingDelta
					self.pendingDelta = 0
					let base: Float
					if let recent = self.activeBaseValue() {
						base = recent
					} else {
						base = await self.client.currentScreenBrightness() ?? self.rawBrightness
					}
					let extra = self.pendingDelta
					self.pendingDelta = 0
					target = max(0, min(1, base + delta + extra))
					shouldPostHUD = true
				}
				self.cachedTarget = target
				self.lastAdjustedUptime = ProcessInfo.processInfo.systemUptime
				let ok = await self.client.setScreenBrightness(target)
				if ok {
					self.rawBrightness = target
				} else {
					self.cachedTarget = nil
					self.refresh()
				}
				if shouldPostHUD {
					ActivityCoordinator.shared.post(.brightness, value: Double(target))
				}
			}
		}
	}

	private func activeBaseValue() -> Float? {
		guard let cachedTarget,
			  ProcessInfo.processInfo.systemUptime - lastAdjustedUptime < 0.6 else { return nil }
		return cachedTarget
	}
}

// (DisplayServices helpers moved into XPC helper)

// MARK: - Keyboard Backlight Controller
@MainActor
final class KeyboardBacklightManager: ObservableObject {
	static let shared = KeyboardBacklightManager()

	@Published private(set) var rawBrightness: Float = 0

	private let client = XPCHelperClient.shared
	private var pendingDelta: Float = 0
	private var pendingAbsolute: Float?
	private var cachedTarget: Float?
	private var lastAdjustedUptime: TimeInterval = 0
	private var applyTask: Task<Void, Never>?

	private init() { refresh() }

	func refresh() {
		Task { @MainActor in
			if let current = await client.currentKeyboardBrightness() {
				self.rawBrightness = current
			}
		}
	}

	func setRelative(delta: Float) {
		pendingDelta += delta
		scheduleApply(postHUD: true)
	}

	func setAbsolute(value: Float) {
		pendingDelta = 0
		pendingAbsolute = max(0, min(1, value))
		scheduleApply(postHUD: false)
	}

	private func scheduleApply(postHUD: Bool) {
		if postHUD, let base = activeBaseValue() {
			let preview = max(0, min(1, base + pendingDelta))
			ActivityCoordinator.shared.post(.backlight, value: Double(preview))
		}
		guard applyTask == nil else { return }
		applyTask = Task { @MainActor [weak self] in
			guard let self else { return }
			defer { self.applyTask = nil }
			while self.pendingAbsolute != nil || self.pendingDelta != 0 {
				let target: Float
				let shouldPostHUD: Bool
				if let absVal = self.pendingAbsolute {
					self.pendingAbsolute = nil
					self.pendingDelta = 0
					target = absVal
					shouldPostHUD = false
				} else {
					let delta = self.pendingDelta
					self.pendingDelta = 0
					let base: Float
					if let recent = self.activeBaseValue() {
						base = recent
					} else {
						base = await self.client.currentKeyboardBrightness() ?? self.rawBrightness
					}
					let extra = self.pendingDelta
					self.pendingDelta = 0
					target = max(0, min(1, base + delta + extra))
					shouldPostHUD = true
				}
				self.cachedTarget = target
				self.lastAdjustedUptime = ProcessInfo.processInfo.systemUptime
				let ok = await self.client.setKeyboardBrightness(target)
				if ok {
					self.rawBrightness = target
				} else {
					self.cachedTarget = nil
					self.refresh()
				}
				if shouldPostHUD {
					ActivityCoordinator.shared.post(.backlight, value: Double(target))
				}
			}
		}
	}

	private func activeBaseValue() -> Float? {
		guard let cachedTarget,
			  ProcessInfo.processInfo.systemUptime - lastAdjustedUptime < 0.6 else { return nil }
		return cachedTarget
	}
}

