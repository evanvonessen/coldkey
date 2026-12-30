import AppKit

enum AppLauncher {
    static func shouldHide(_ binding: Binding, isActive: Bool, isHidden: Bool) -> Bool {
        !isHidden && (binding.hideWhenNotFrontmost || (binding.hideOnRepeat && isActive))
    }

    enum Action { case reopen, hide, activate }

    static func action(for binding: Binding, policy: NSApplication.ActivationPolicy, isActive: Bool, isHidden: Bool,
                       pid: pid_t, windows: () -> [[String: Any]]? = onScreenWindows) -> Action {
        // Apps like 1Password can switch to accessory mode when their last window closes.
        // isHidden is still false, and activating the process alone won't reopen a window.
        if policy == .accessory && !isActive && !isHidden {
            let hasWindow = windows()?.contains { window in
                window[kCGWindowOwnerPID as String] as? pid_t == pid &&
                window[kCGWindowLayer as String] as? Int == NSWindow.Level.normal.rawValue &&
                (window[kCGWindowAlpha as String] as? Double ?? 1) > 0
            }
            if hasWindow != true { return .reopen }
        }
        return shouldHide(binding, isActive: isActive, isHidden: isHidden) ? .hide : .activate
    }

    private static func onScreenWindows() -> [[String: Any]]? {
        CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]]
    }

    static func run(_ binding: Binding, onError: @escaping (String) -> Void) {
        let url = URL(fileURLWithPath: binding.appPath)
        guard binding.appPath.hasPrefix("/"), FileManager.default.fileExists(atPath: url.path) else {
            onError("\(binding.name) could not be found. Edit its shortcut and choose the app again.")
            return
        }
        // Launch Services can report the destination of a symlink with a trailing directory slash.
        let path = url.standardizedFileURL.path
        let resolvedPath = url.resolvingSymlinksInPath().path
        if let app = NSWorkspace.shared.runningApplications.first(where: {
            guard let runningPath = $0.bundleURL?.standardizedFileURL.path else { return false }
            return runningPath == path || runningPath == resolvedPath
        }) {
            switch action(for: binding, policy: app.activationPolicy, isActive: app.isActive, isHidden: app.isHidden,
                          pid: app.processIdentifier) {
            case .hide:
                app.hide()
                return
            case .activate:
                app.unhide()
                app.activate(options: [.activateIgnoringOtherApps])
                return
            case .reopen:
                break
            }
        }

        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
            if let error { DispatchQueue.main.async { onError(error.localizedDescription) } }
        }
    }
}
