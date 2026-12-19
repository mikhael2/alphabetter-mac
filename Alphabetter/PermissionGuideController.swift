import AppKit
import ApplicationServices
import CoreGraphics
import SwiftUI

enum PermissionOSGeneration {
    case macOS27_3OrNewer
    case macOS27_0To27_2
    case macOS14To26

    static var current: PermissionOSGeneration {
        let info = ProcessInfo.processInfo
        if info.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 3, patchVersion: 0)) {
            return .macOS27_3OrNewer
        }
        if info.isOperatingSystemAtLeast(OperatingSystemVersion(majorVersion: 27, minorVersion: 0, patchVersion: 0)) {
            return .macOS27_0To27_2
        }
        return .macOS14To26
    }

    var accessibilityPaneName: String {
        switch self {
        case .macOS27_3OrNewer: "System & App Protection Override"
        case .macOS27_0To27_2: "Device Control and Data Access"
        case .macOS14To26: "Accessibility"
        }
    }
}

struct PermissionGuideStep: Identifiable, Equatable {
    enum Kind: Equatable {
        case openProtectionPane
        case chooseOverrideScope
        case confirmProtectionRows
        case toggleAccessibility(paneName: String)
        case toggleInputMonitoring
    }

    let id: Int
    let kind: Kind
    let openButtonTitle: String
    let settingsURLString: String

    static func steps(for generation: PermissionOSGeneration) -> [PermissionGuideStep] {
        let axURL = "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility"
        let inputURL = "x-apple.systempreferences:com.apple.preference.security?Privacy_ListenEvent"

        return switch generation {
        case .macOS27_3OrNewer:
            [
                PermissionGuideStep(id: 0, kind: .openProtectionPane, openButtonTitle: "Open Settings", settingsURLString: axURL),
                PermissionGuideStep(id: 1, kind: .chooseOverrideScope, openButtonTitle: "Open Settings", settingsURLString: axURL),
                PermissionGuideStep(id: 2, kind: .confirmProtectionRows, openButtonTitle: "Open Settings", settingsURLString: axURL),
                PermissionGuideStep(id: 3, kind: .toggleInputMonitoring, openButtonTitle: "Open Input Monitoring", settingsURLString: inputURL)
            ]
        case .macOS27_0To27_2, .macOS14To26:
            [
                PermissionGuideStep(
                    id: 0,
                    kind: .toggleAccessibility(paneName: generation.accessibilityPaneName),
                    openButtonTitle: "Open Settings",
                    settingsURLString: axURL
                ),
                PermissionGuideStep(
                    id: 1,
                    kind: .toggleInputMonitoring,
                    openButtonTitle: "Open Input Monitoring",
                    settingsURLString: inputURL
                )
            ]
        }
    }
}

@MainActor
@Observable
final class PermissionGuideController {
    static let shared = PermissionGuideController()

    private static let settingsBundleID = "com.apple.systempreferences"
    private static let pendingCompletionKey = "pendingPermissionCompletionMessage"
    private static let pollInterval: TimeInterval = 0.12
    private static let dockGap: CGFloat = 6

    let generation: PermissionOSGeneration
    let steps: [PermissionGuideStep]

    var currentStepIndex: Int = 0
    var tailSide: PermissionBubbleTailSide = .none
    var isShowingCompletion: Bool = false

    var currentStep: PermissionGuideStep {
        steps[min(max(currentStepIndex, 0), steps.count - 1)]
    }

    private var panel: NSPanel?
    private var hostingView: NSHostingView<PermissionBubbleView>?
    private var pollTimer: Timer?
    private var isDismissed = false
    private var hasSeenSettingsActive = false
    private var manualStepOverride = false
    private var lastSheetBucket = -1
    private var lastWindowCount = -1
    private var lastPanelFrame: CGRect = .zero

    private init() {
        let gen = PermissionOSGeneration.current
        self.generation = gen
        self.steps = PermissionGuideStep.steps(for: gen)
    }

    func show(openSettings: Bool, force: Bool = false) {
        if force {
            isDismissed = false
            hasSeenSettingsActive = false
        }
        guard !isDismissed else { return }

        let isTrusted = AXIsProcessTrusted()
        let canListen = CGPreflightListenEventAccess()
        guard !(isTrusted && canListen) else {
            handlePermissionsGranted()
            return
        }

        // Persist across macOS "Quit & Reopen" so we show the completion card once after relaunch.
        UserDefaults.standard.set(true, forKey: Self.pendingCompletionKey)
        isShowingCompletion = false

        if isTrusted, let inputIdx = steps.firstIndex(where: { $0.kind == .toggleInputMonitoring }) {
            currentStepIndex = inputIdx
            manualStepOverride = true
        } else if !isTrusted, currentStepIndex >= steps.count - 1 {
            currentStepIndex = 0
            manualStepOverride = false
        }

        ensurePanel()
        startPolling()
        updateLayoutAndState()

        if openSettings {
            self.openSettings(for: currentStep)
        }
    }

    func handlePermissionsGranted() {
        if UserDefaults.standard.bool(forKey: Self.pendingCompletionKey) {
            showCompletion()
        } else if !isShowingCompletion {
            hide()
        }
    }

    private func showCompletion() {
        UserDefaults.standard.set(false, forKey: Self.pendingCompletionKey)
        pollTimer?.invalidate()
        pollTimer = nil
        isShowingCompletion = true
        isDismissed = false
        lastPanelFrame = .zero

        ensurePanel()
        hostingView?.layoutSubtreeIfNeeded()
        refreshPanelSize(anchorTarget: nil)
        panel?.orderFrontRegardless()
    }

    func hide() {
        pollTimer?.invalidate()
        pollTimer = nil
        panel?.orderOut(nil)
        lastPanelFrame = .zero
    }

    func dismiss() {
        UserDefaults.standard.set(false, forKey: Self.pendingCompletionKey)
        isShowingCompletion = false
        isDismissed = true
        hide()
    }

    func nextStep() {
        guard currentStepIndex < steps.count - 1 else { return }
        manualStepOverride = true
        currentStepIndex += 1
        refreshPanelSize(anchorTarget: currentTargetRect())
    }

    func previousStep() {
        guard currentStepIndex > 0 else { return }
        manualStepOverride = true
        currentStepIndex -= 1
        refreshPanelSize(anchorTarget: currentTargetRect())
    }

    func openSettings(for step: PermissionGuideStep) {
        guard let url = URL(string: step.settingsURLString) else { return }
        if step.kind == .toggleInputMonitoring {
            manualStepOverride = true
        }
        NSWorkspace.shared.open(url)
    }

    private func ensurePanel() {
        if panel != nil { return }

        let view = PermissionBubbleView(controller: self)
        let hosting = NSHostingView(rootView: view)
        hosting.sizingOptions = .intrinsicContentSize

        let panel = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 240),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        panel.isFloatingPanel = true
        panel.becomesKeyOnlyIfNeeded = true
        panel.hidesOnDeactivate = false
        panel.level = .floating
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .transient]
        panel.backgroundColor = .clear
        panel.isOpaque = false
        panel.hasShadow = false
        panel.contentView = hosting

        self.hostingView = hosting
        self.panel = panel
    }

    private func startPolling() {
        guard pollTimer == nil else { return }
        let timer = Timer(timeInterval: Self.pollInterval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                self?.updateLayoutAndState()
            }
        }
        RunLoop.main.add(timer, forMode: .common)
        pollTimer = timer
    }

    private func updateLayoutAndState() {
        guard let panel else { return }

        let isTrusted = AXIsProcessTrusted()
        let canListen = CGPreflightListenEventAccess()
        if isTrusted && canListen {
            handlePermissionsGranted()
            return
        }

        // Advance straight to Input Monitoring once primary permission is granted.
        if isTrusted,
           currentStep.kind != .toggleInputMonitoring,
           let inputIdx = steps.firstIndex(where: { $0.kind == .toggleInputMonitoring }) {
            currentStepIndex = inputIdx
            manualStepOverride = true
        }

        let frontBundleID = NSWorkspace.shared.frontmostApplication?.bundleIdentifier
        let settingsActive = frontBundleID == Self.settingsBundleID
        let selfActive = frontBundleID == Bundle.main.bundleIdentifier
        if settingsActive {
            hasSeenSettingsActive = true
        }

        // Stay visible before System Settings is first opened (system prompts/Xcode may hold focus).
        guard settingsActive || selfActive || !hasSeenSettingsActive else {
            panel.orderOut(nil)
            return
        }

        let windows = systemSettingsWindows()
        let targetRect: CGRect?

        if settingsActive, let frontWindow = windows.first {
            // CGWindowListCopyWindowInfo returns windows in front-to-back order, so windows.first
            // is the active sheet even when the disclosure sheet is taller than System Settings.
            let sheetWindow = windows.count >= 2 ? frontWindow : nil
            updateStepFromSheets(isTrusted: isTrusted, windowCount: windows.count, sheetRect: sheetWindow)
            targetRect = frontWindow
        } else {
            targetRect = nil
        }

        refreshPanelSize(anchorTarget: targetRect)
        if !panel.isVisible {
            panel.orderFrontRegardless()
        }
    }

    private func updateStepFromSheets(isTrusted: Bool, windowCount: Int, sheetRect: CGRect?) {
        guard generation == .macOS27_3OrNewer, !isTrusted else { return }

        let sheetBucket = sheetRect.map { Int($0.height / 40) } ?? 0
        if windowCount != lastWindowCount || sheetBucket != lastSheetBucket {
            lastWindowCount = windowCount
            lastSheetBucket = sheetBucket
            // Re-enable auto-tracking when System Settings opens/closes a different sheet.
            manualStepOverride = false
        }

        guard !manualStepOverride else { return }

        let nextIndex: Int
        if let sheet = sheetRect {
            // The disclosure warning sheet is substantially taller than the scope picker sheet.
            nextIndex = sheet.height >= 480 ? 2 : 1
        } else {
            nextIndex = 0
        }

        if currentStepIndex != nextIndex, nextIndex < steps.count {
            currentStepIndex = nextIndex
        }
    }

    private func currentTargetRect() -> CGRect? {
        guard NSWorkspace.shared.frontmostApplication?.bundleIdentifier == Self.settingsBundleID else {
            return nil
        }
        return systemSettingsWindows().first
    }

    private func refreshPanelSize(anchorTarget targetRect: CGRect?) {
        guard let panel, let hostingView else { return }

        let initialSize = hostingView.fittingSize
        let size = CGSize(width: max(initialSize.width, 360), height: max(initialSize.height, 180))

        let screen = screenContaining(targetRect) ?? NSScreen.main ?? NSScreen.screens.first
        guard let visibleFrame = screen?.visibleFrame else { return }

        let desiredTail: PermissionBubbleTailSide
        var origin: CGPoint

        if let target = targetRect {
            let rightX = target.maxX + Self.dockGap
            let leftX = target.minX - size.width - Self.dockGap
            let centeredY = target.midY - size.height / 2

            if rightX + size.width <= visibleFrame.maxX {
                desiredTail = .leading
                origin = CGPoint(x: rightX, y: centeredY)
            } else if leftX >= visibleFrame.minX {
                desiredTail = .trailing
                origin = CGPoint(x: leftX, y: centeredY)
            } else {
                desiredTail = .none
                origin = CGPoint(x: visibleFrame.maxX - size.width - 12, y: centeredY)
            }
        } else {
            desiredTail = .none
            origin = CGPoint(
                x: visibleFrame.midX - size.width / 2,
                y: visibleFrame.midY - size.height / 2
            )
        }

        if tailSide != desiredTail {
            tailSide = desiredTail
        }

        let finalSize = hostingView.fittingSize
        let clampedX = min(max(origin.x, visibleFrame.minX + 6), visibleFrame.maxX - finalSize.width - 6)
        let clampedY = min(max(origin.y, visibleFrame.minY + 6), visibleFrame.maxY - finalSize.height - 6)
        let nextFrame = CGRect(x: round(clampedX), y: round(clampedY), width: ceil(finalSize.width), height: ceil(finalSize.height))

        if abs(nextFrame.minX - lastPanelFrame.minX) >= 1
            || abs(nextFrame.minY - lastPanelFrame.minY) >= 1
            || abs(nextFrame.width - lastPanelFrame.width) >= 1
            || abs(nextFrame.height - lastPanelFrame.height) >= 1 {
            lastPanelFrame = nextFrame
            panel.setFrame(nextFrame, display: true)
        }
    }

    private func screenContaining(_ rect: CGRect?) -> NSScreen? {
        guard let rect else { return NSScreen.main ?? NSScreen.screens.first }
        let center = CGPoint(x: rect.midX, y: rect.midY)
        return NSScreen.screens.first(where: { $0.frame.contains(center) })
            ?? NSScreen.screens.first(where: { $0.frame.intersects(rect) })
    }

    /// Reads on-screen System Settings window rects using PID matching so it works in all locales
    /// without requiring Screen Recording or Accessibility permission.
    private func systemSettingsWindows() -> [CGRect] {
        guard let settingsPID = NSWorkspace.shared.runningApplications
            .first(where: { $0.bundleIdentifier == Self.settingsBundleID })?.processIdentifier else {
            return []
        }

        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let infoList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return []
        }

        let primaryHeight = NSScreen.screens
            .first(where: { $0.frame.origin == .zero })?.frame.height
            ?? NSScreen.screens.first?.frame.height
            ?? 0

        var results: [CGRect] = []
        for entry in infoList {
            guard let pid = entry[kCGWindowOwnerPID as String] as? pid_t, pid == settingsPID else { continue }
            guard let layer = entry[kCGWindowLayer as String] as? Int, layer == 0 else { continue }
            guard let boundsDict = entry[kCGWindowBounds as String] as? [String: Any],
                  let cgRect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary) else { continue }
            guard cgRect.width >= 240, cgRect.height >= 140 else { continue }

            // Convert Quartz top-left origin to AppKit bottom-left origin.
            let appKitRect = CGRect(
                x: cgRect.minX,
                y: primaryHeight - cgRect.maxY,
                width: cgRect.width,
                height: cgRect.height
            )
            results.append(appKitRect)
        }
        return results
    }
}
