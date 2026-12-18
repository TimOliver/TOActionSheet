# CHANGELOG
All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](http://keepachangelog.com/en/1.0.0/)
and this project adheres to [Semantic Versioning](http://semver.org/spec/v2.0.0.html).

## 1.1.0 - 2026-12-18

### Added
- Swift Package Manager support.
- Nullability annotations, for nicer Swift interop.
- VoiceOver support: the sheet is now an accessibility modal, and can be dismissed with the escape gesture.
- Unit tests.

### Changed
- Minimum deployment target is now iOS 15.0.
- Removed CocoaPods support.
- The localizations moved to `TOActionSheet/Resources`.
- Left and right aligned content now has padding from the edge of the button when there is no icon.
- Replaced deprecated APIs (status bar orientation notifications, `titleEdgeInsets`, `UIGraphicsBeginImageContext`, `UIScreen.mainScreen`, `UI_USER_INTERFACE_IDIOM`).
- Bar button items are located with the public `frameInView:` API on iOS 17 and up.

### Fixed
- In regular size classes, the popover was drawn offset from the item it pointed at.
- A crash when a button with an icon was added after a button without one.
- Icons becoming attached to the wrong buttons after inserting or removing buttons.
- `TOActionSheetContentStyleRight` aligning content to the left.
- A single button paired with a destructive button being drawn without a background.
- The header not being rounded at the bottom when it was the only element.
- An arrow pointing the wrong way, and the sheet being placed off screen, when there was no room on any side of the target.
- Placing the sheet below its target when it was too tall to fit there.
- Button blocks firing more than once when tapped repeatedly during dismissal.
- Localizations not being found when the library was built as a framework.
- The Italian translation of "Cancel".

## 1.0.4 - 2019-08-24

- Fixed a `UIBarButtonItem` display bug.
- Added shadows to provide contrast.
- Disabled dimming view in favor of shadows.

## 1.0.3 - 2017-11-21

### Added 
- Added a changelog.
- Added iPhone X support.
- Text alignment/icon options.
- Cleaned up the codebase quality.

### Fixed
- A bug where nil blocks weren't properly being checked.
