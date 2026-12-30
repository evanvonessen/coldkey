# ColdKey 0.4.4 (9) validation

Tested on December 30, 2026 on Apple Silicon running macOS 27.2.1. The bundle identifier remains `com.evanvonessen.coldkey`. The app and installer are signed with Developer ID. Apple accepted both submissions, and both stapled tickets and Gatekeeper assessments passed.

| Artifact | Apple receipt |
| --- | --- |
| App | [70eabf5b-d178-4099-82d0-a28b26d34ddc](ColdKey.dmg.app-notarization.json) |
| DMG | [ea01f5d5-d7fa-4085-88f1-c4a09980c028](ColdKey.dmg.notarization.json) |

## Checks

- All 105 original Swift tests passed before the fixes. The expanded suite passed all 112 tests with zero skips in native Debug, native Release and x86_64 Debug under Rosetta. The Intel test bundle ran with the x86_64 XCTest runner.
- Verified that a blocked function-row shortcut leaves other keys active, conflicts still reject the edited key, unreadable data stays intact, and cancelling a recording restores the previous title.
- Exercised removal during editing and delayed permission responses with isolated preferences and a simulated Finder. Verified that removed shortcuts stay removed and that an earlier request cannot act on a newly selected folder. The Finder script compiled.
- Exercised launch, activation, foreground and background hiding, and restoration with disposable regular apps, both directly and through a symbolic link.
- Switched the live function row in both directions and verified exclusive ⌘F12 registration in each mode. The test confirmed restoration of the original runtime mode and saved preference.
- All five packaging checkpoint tests passed. Verified the read-only DMG, Applications link, strict signatures and macOS 13.0 minimum for arm64 and x86_64. Both architectures launched as a menu bar app and quit cleanly with saved preferences unchanged.
- All five native Sparkle tests passed on disposable copies. Declining prevented download, approval installed the DMG, invalid feeds and archives were rejected, and a current build was recognized. Checked preference persistence and manual checks with scheduled checks disabled.
- Verified the signed feed and installer signature, the README download URL against the feed, and the SHA-256 checksums for both installer filenames.

## Limits

macOS did not hide a test accessory app with no Dock icon. The same hide request worked for regular apps. This release preserves the existing native hide behavior. Physical key delivery across other apps, live Finder window changes, granting or revoking permissions, a login or reboot, a full daily update interval, quarantined first launch, macOS 13 and physical Intel hardware were not tested.

The installer is 1,697,442 bytes. Its [SHA-256 checksum](ColdKey.dmg.sha256) is `4c9566337db6e4b1c8a6d1568bf232413289661e0c8bdde087e62ec3f6b32c7c`.
