import AppKit
import XCTest
@testable import Coldkey

final class AppLauncherTests: XCTestCase {
    private func binding(original: Bool = false, background: Bool = false) -> Binding {
        Binding(appPath: "/Applications/Safari.app", keyCode: 0, modifiers: 256,
                keyLabel: "A", hideOnRepeat: original, hideWhenNotFrontmost: background)
    }

    func testBothOptionsOffAlwaysShowsRunningApp() {
        XCTAssertFalse(AppLauncher.shouldHide(binding(), isActive: true, isHidden: false))
        XCTAssertFalse(AppLauncher.shouldHide(binding(), isActive: false, isHidden: false))
        XCTAssertFalse(AppLauncher.shouldHide(binding(), isActive: false, isHidden: true))
    }

    func testClosedMenuBarAppReopensEvenWhenBackgroundHidingIsEnabled() {
        let shortcut = binding(original: true, background: true)
        let action = AppLauncher.action(for: shortcut, policy: .accessory, isActive: false, isHidden: false, pid: 42) {
            [
                [kCGWindowOwnerPID as String: pid_t(42), kCGWindowLayer as String: NSWindow.Level.statusBar.rawValue],
                [kCGWindowOwnerPID as String: pid_t(43), kCGWindowLayer as String: 0],
                [kCGWindowOwnerPID as String: pid_t(42), kCGWindowLayer as String: 0, kCGWindowAlpha as String: 0.0]
            ]
        }
        XCTAssertEqual(action, .reopen)
    }

    func testWindowlessAccessoryReopensWithHideOptionsOffOrWindowListUnavailable() {
        for windows: [[String: Any]]? in [[], nil] {
            let action = AppLauncher.action(for: binding(), policy: .accessory, isActive: false, isHidden: false,
                                            pid: 42, windows: { windows })
            XCTAssertEqual(action, .reopen)
        }
    }

    func testAccessoryWithVisibleWindowKeepsBackgroundHiding() {
        let action = AppLauncher.action(for: binding(background: true), policy: .accessory, isActive: false,
                                        isHidden: false, pid: 42) {
            [[kCGWindowOwnerPID as String: NSNumber(value: 42), kCGWindowLayer as String: NSNumber(value: 0)]]
        }
        XCTAssertEqual(action, .hide)
    }

    func testRegularActiveAndHiddenAppsDoNotQueryWindows() {
        let shortcut = binding(original: true, background: true)
        for (policy, active, hidden) in [(NSApplication.ActivationPolicy.regular, false, false),
                                         (.regular, false, true), (.accessory, true, false), (.accessory, false, true)] {
            let action = AppLauncher.action(for: shortcut, policy: policy, isActive: active, isHidden: hidden, pid: 42) {
                XCTFail("Only inactive, unhidden accessory apps need a window check")
                return nil
            }
            XCTAssertEqual(action, hidden ? .activate : .hide)
        }
    }

    func testMissingOrRelativeApplicationPathIsRejectedBeforeLaunch() {
        for path in ["", ".", "/Applications/\(UUID().uuidString).app"] {
            var target = binding()
            target.appPath = path
            var error: String?
            AppLauncher.run(target) { error = $0 }
            XCTAssertTrue(error?.contains("could not be found") == true)
        }
    }

    func testOriginalOptionOnlyHidesFrontmostApp() {
        XCTAssertTrue(AppLauncher.shouldHide(binding(original: true), isActive: true, isHidden: false))
        XCTAssertFalse(AppLauncher.shouldHide(binding(original: true), isActive: false, isHidden: false))
        XCTAssertFalse(AppLauncher.shouldHide(binding(original: true), isActive: false, isHidden: true))
    }

    func testNewOptionHidesVisibleAppsAndRestoresHiddenApps() {
        for originalOption in [false, true] {
            let shortcut = binding(original: originalOption, background: true)
            XCTAssertTrue(AppLauncher.shouldHide(shortcut, isActive: true, isHidden: false))
            XCTAssertTrue(AppLauncher.shouldHide(shortcut, isActive: false, isHidden: false))
            XCTAssertFalse(AppLauncher.shouldHide(shortcut, isActive: false, isHidden: true))
        }
    }
}
