import XCTest
import Carbon
@testable import Coldkey

final class BindingTests: XCTestCase {
    func testConflictIgnoresSelfButRejectsSameChordForAnotherApp() {
        let first = Binding(appPath: "/Applications/Safari.app", keyCode: 0, modifiers: UInt32(cmdKey), keyLabel: "A", hideOnRepeat: true)
        var second = first
        XCTAssertFalse(first.conflicts(with: second))
        second.id = UUID(); second.appPath = "/Applications/Mail.app"
        XCTAssertTrue(first.conflicts(with: second))
        second.modifiers = UInt32(optionKey)
        XCTAssertFalse(first.conflicts(with: second))
    }
    func testBindingsSurviveReloadAndRemoval() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let binding = Binding(appPath: "/Applications/Safari.app", keyCode: 0, modifiers: UInt32(cmdKey | optionKey), keyLabel: "A", hideOnRepeat: true)
        try BindingStore(defaults: defaults).save([binding])
        let restored = BindingStore(defaults: defaults)
        XCTAssertEqual(restored.bindings, [binding])
        XCTAssertEqual(restored.bindings.first?.shortcut, "⌥⌘A")
        try restored.save([])
        XCTAssertTrue(BindingStore(defaults: defaults).bindings.isEmpty)
    }

    func testBareAndModifiedFunctionKeysSurviveReloadTogether() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let bare = Binding(appPath: "/Applications/Safari.app", keyCode: UInt32(kVK_F1), modifiers: 0, keyLabel: "F1", hideOnRepeat: true)
        var modified = bare; modified.id = UUID(); modified.modifiers = UInt32(cmdKey | optionKey)
        XCTAssertFalse(bare.conflicts(with: modified))
        try BindingStore(defaults: defaults).save([bare, modified])
        let restored = BindingStore(defaults: defaults).bindings
        XCTAssertEqual(restored, [bare, modified])
        XCTAssertEqual(restored.map(\.shortcut), ["F1", "⌥⌘F1"])
    }

    func testOlderSavedShortcutsKeepTheirBehavior() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        let id = UUID()
        let legacy = """
        [{"id":"\(id.uuidString)","appPath":"/Applications/Safari.app","keyCode":0,"modifiers":256,"keyLabel":"A","hideOnRepeat":true}]
        """
        defaults.set(Data(legacy.utf8), forKey: "bindings")
        let restored = BindingStore(defaults: defaults)
        XCTAssertEqual(restored.bindings.count, 1)
        let binding = try XCTUnwrap(restored.bindings.first)
        XCTAssertEqual(binding.id, id)
        XCTAssertTrue(binding.hideOnRepeat)
        XCTAssertFalse(binding.hideWhenNotFrontmost)
        XCTAssertEqual(binding.targetKind, .application)
        XCTAssertNil(binding.folderBookmark)
    }

    func testBackgroundHideSavesIndependentlyOfOriginalOption() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        for originalOption in [false, true] {
            var binding = Binding(appPath: "/Applications/Safari.app", keyCode: 0, modifiers: UInt32(cmdKey), keyLabel: "A", hideOnRepeat: originalOption)
            XCTAssertFalse(binding.hideWhenNotFrontmost)
            binding.hideWhenNotFrontmost = true
            try BindingStore(defaults: defaults).save([binding])
            XCTAssertEqual(BindingStore(defaults: defaults).bindings, [binding])
            binding.hideWhenNotFrontmost = false
            try BindingStore(defaults: defaults).save([binding])
            XCTAssertEqual(BindingStore(defaults: defaults).bindings, [binding])
        }
    }

    func testLegacyFolderCloseOptionMigratesToBackgroundOptionOnly() throws {
        for legacyClose in [false, true] {
            let legacy = """
            {"id":"\(UUID().uuidString)","appPath":"/tmp/Example","keyCode":2,"modifiers":256,"keyLabel":"D","hideOnRepeat":false,"targetKind":"folder","closeFolderOnRepeat":\(legacyClose)}
            """
            let decoded = try JSONDecoder().decode(Binding.self, from: Data(legacy.utf8))
            XCTAssertFalse(decoded.closeFolderOnRepeat)
            XCTAssertEqual(decoded.closeFolderWhenNotFrontmost, legacyClose)
            let reloaded = try JSONDecoder().decode(Binding.self, from: JSONEncoder().encode(decoded))
            XCTAssertEqual(reloaded, decoded)
        }
    }

    func testLegacyAppOptionsDoNotTurnOnFolderClosing() throws {
        let legacy = """
        {"id":"\(UUID().uuidString)","appPath":"/Applications/Safari.app","keyCode":2,"modifiers":256,"keyLabel":"D","hideOnRepeat":true,"hideWhenNotFrontmost":true,"targetKind":"application","closeFolderOnRepeat":true}
        """
        let decoded = try JSONDecoder().decode(Binding.self, from: Data(legacy.utf8))
        XCTAssertTrue(decoded.hideOnRepeat)
        XCTAssertTrue(decoded.hideWhenNotFrontmost)
        XCTAssertFalse(decoded.closeFolderOnRepeat)
        XCTAssertFalse(decoded.closeFolderWhenNotFrontmost)
    }

    func testFunctionRowShortcutHasDefaultNameAndChordWithoutAnApp() throws {
        let binding = Binding.functionRowDefault()
        XCTAssertEqual(binding.targetKind, .functionRow)
        XCTAssertEqual(binding.name, "Toggle Function Row")
        XCTAssertEqual(binding.shortcut, "⌘F12")
        XCTAssertEqual(binding.keyCode, UInt32(kVK_F12))
        XCTAssertEqual(binding.modifiers, UInt32(cmdKey))
        XCTAssertTrue(binding.appPath.isEmpty)
        XCTAssertEqual(try JSONDecoder().decode(Binding.self, from: JSONEncoder().encode(binding)), binding)
    }

    func testFunctionRowMigrationAddsDefaultOnlyOnceAndRespectsRemoval() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let store = BindingStore(defaults: defaults)
        XCTAssertTrue(store.bindings.isEmpty, "Opening a store must not mutate it")
        XCTAssertNil(try store.ensureFunctionRowShortcut())
        XCTAssertEqual(store.bindings, [Binding.functionRowDefault()])
        XCTAssertNil(try store.ensureFunctionRowShortcut())
        XCTAssertEqual(store.bindings.count, 1)
        try store.save([])
        let reloaded = BindingStore(defaults: defaults)
        XCTAssertNil(try reloaded.ensureFunctionRowShortcut())
        XCTAssertTrue(reloaded.bindings.isEmpty)
    }

    func testUnreadableBindingsAreNeverOverwrittenByMigrationOrSaving() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let original = Data("[{\"id\":".utf8)
        for migrated in [false, true] {
            defaults.set(original, forKey: "bindings")
            defaults.set(migrated, forKey: "functionRowShortcutAdded")
            let store = BindingStore(defaults: defaults)
            XCTAssertThrowsError(try store.ensureFunctionRowShortcut())
            XCTAssertEqual(defaults.bool(forKey: "functionRowShortcutAdded"), migrated)
            XCTAssertThrowsError(try store.save([.functionRowDefault()]))
            XCTAssertEqual(defaults.data(forKey: "bindings"), original)
            XCTAssertTrue(store.bindings.isEmpty)
        }
    }

    func testFunctionRowMigrationPreservesExistingCommandF12Binding() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var existing = Binding.functionRowDefault()
        existing.id = UUID(); existing.targetKind = .application; existing.appPath = "/Applications/Safari.app"
        let store = BindingStore(defaults: defaults)
        try store.save([existing])
        let warning = try XCTUnwrap(store.ensureFunctionRowShortcut())
        XCTAssertTrue(warning.contains("Safari"))
        XCTAssertEqual(store.bindings, [existing])
        XCTAssertEqual(store.functionRowConflictWarning, warning)
        var replacement = Binding.functionRowDefault()
        replacement.keyCode = UInt32(kVK_F20); replacement.keyLabel = "F20"
        try store.save([existing, replacement])
        XCTAssertNil(store.functionRowConflictWarning)
        try store.save([])
        XCTAssertNil(store.functionRowConflictWarning)
        let reloaded = BindingStore(defaults: defaults)
        XCTAssertNil(try reloaded.ensureFunctionRowShortcut())
        XCTAssertTrue(reloaded.bindings.isEmpty, "Removing the old binding must not trigger a deferred default")
    }

    func testFunctionRowMigrationPreservesPreviouslyReboundToggle() throws {
        let suite = "ColdkeyTests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var existing = Binding.functionRowDefault()
        existing.id = UUID(); existing.keyCode = UInt32(kVK_ANSI_K)
        existing.modifiers = UInt32(controlKey | optionKey); existing.keyLabel = "K"
        let store = BindingStore(defaults: defaults)
        try store.save([existing])
        XCTAssertNil(try store.ensureFunctionRowShortcut())
        XCTAssertEqual(store.bindings, [existing])
    }
}
