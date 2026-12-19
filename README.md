# TOActionSheet

![TOActionSheet](screenshot.jpg)

[![CI](https://github.com/TimOliver/TOActionSheet/workflows/CI/badge.svg)](https://github.com/TimOliver/TOActionSheet/actions?query=workflow%3ACI)
[![GitHub license](https://img.shields.io/badge/license-MIT-blue.svg)](https://raw.githubusercontent.com/TimOliver/TOActionSheet/master/LICENSE)
[![PayPal](https://img.shields.io/badge/paypal-donate-blue.svg)](https://www.paypal.com/cgi-bin/webscr?cmd=_s-xclick&hosted_button_id=M4RKULAVKV7K8)

`TOActionSheet` is an iOS UI control providing a modal prompt control, similar to `UIActionSheet`. 
Unlike `UIActionSheet`, it can be very heavily re-themed, and avoids the delegate model by using blocks for each button.

## Features
* Pre-defined light and dark themes.
* Every colour is editable, and subscribes to `UIAppearance`.
* A custom header view may be specified as the top element.
* Plays a bubbly pop-up animation.
* Button callback is provided via blocks.
* Adapts to size changes, such as rotation, Split View and Stage Manager on iPad.


## Installation

### Swift Package Manager
In Xcode, choose **File > Add Package Dependencies…** and enter:

```
https://github.com/TimOliver/TOActionSheet.git
```

Or add it to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/TimOliver/TOActionSheet.git", from: "2.0.0")
]
```

Then import it with `import TOActionSheet` in Swift, or `@import TOActionSheet;` in Objective-C.

### Manually
Copy the `TOActionSheet` folder into your project.

## Usage

```objc
TOActionSheet *actionSheet = [[TOActionSheet alloc] initWithTitle:@"Are you sure?"];
[actionSheet addButtonWithTitle:@"Do the thing" tappedBlock:^{
    NSLog(@"Done!");
}];
[actionSheet addDestructiveButtonWithTitle:@"Delete the thing" tappedBlock:^{
    NSLog(@"Deleted!");
}];
[actionSheet showFromView:sender inView:self.view];
```

## Technical Requirements
iOS 15.0 or above.


## License

`TOActionSheet` is licensed under the MIT License, please see the LICENSE file. ![analytics](https://ga-beacon.appspot.com/UA-5643664-16/TOActionSheet/README.md?pixel)
