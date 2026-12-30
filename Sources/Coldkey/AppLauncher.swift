import AppKit

enum AppLauncher {
    static func shouldHide(_ binding: Binding, isActive: Bool, isHidden: Bool) -> Bool {
        !isHidden && (binding.hideWhenNotFrontmost || (binding.hideOnRepeat && isActive))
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
            if shouldHide(binding, isActive: app.isActive, isHidden: app.isHidden) { app.hide() }
            else { app.unhide(); app.activate(options: [.activateIgnoringOtherApps]) }
        } else {
            let configuration = NSWorkspace.OpenConfiguration()
            configuration.activates = true
            NSWorkspace.shared.openApplication(at: url, configuration: configuration) { _, error in
                if let error { DispatchQueue.main.async { onError(error.localizedDescription) } }
            }
        }
    }
}
