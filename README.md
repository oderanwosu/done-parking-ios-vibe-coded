# Xcode Project Setup & Run Guide

## Requirements
- **macOS** (latest recommended)
- **Xcode** (version matching the project’s deployment target)

---

## Getting Started

### 1. Clone the Repository
```bash
git clone <repo-url>
cd <project-folder>
```

2. Install Dependencies
If using Swift Package Manager (SPM)
Xcode will automatically resolve packages when you open the project.

If using CocoaPods

```bash
sudo gem install cocoapods   # if you don’t have it
pod install
```

Then open the workspace:

open YourProject.xcworkspace
Opening the Project
Open the project in Xcode:


open YourProject.xcodeproj
or (for CocoaPods or SPM workspaces):

open YourProject.xcworkspace
Running the App
Select a target device (e.g., iPhone 15 simulator) in the top bar.

Press ⌘ + R or click the Run button.

Xcode will build and launch the app on the selected device.

Building for Release
Go to Product > Archive.

Once the archive is created:

Export for App Store or Ad Hoc distribution.

Manage the archive in Organizer.
