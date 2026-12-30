# Voximplant iOS SDK 3.x Demos

This repository contains sample iOS applications that demonstrate basic functionality of the [Voximplant iOS SDK 3.x](https://github.com/voximplant/ios-sdk-releases).
The applications are developed using SwiftUI.

## Applications

| Application | Description |
|---|---|
| [AudioCall](AudioCall) | Audio call demo |
| [AudioCallKit](AudioCallKit) | Audio call demo with [CallKit](https://developer.apple.com/documentation/callkit) and [PushKit](https://developer.apple.com/documentation/pushkit) integration |
| [VideoCallKitHelper](VideoCallKitHelper) | Video call demo with camera, local and remote video, and video effects. [CallKit](https://developer.apple.com/documentation/callkit) is integrated through the [`VoximplantCallKitHelper`](https://voximplant.com/docs/references/ios_v3/callkithelper/documentation/voximplantcallkithelper/) framework, with [PushKit](https://developer.apple.com/documentation/pushkit) for incoming calls |

## Packages

Opening a project also loads these local packages:

- `Shared` exposes `CommonUI`: login, audio devices, and the shared UI. All three demos link it.
- `CallKitShared` exposes the CallKit extensions, the CallKit logo, the call wrapper, and push handling. Only AudioCallKit and VideoCallKitHelper link it. Audio Call does not.

## Requirements

- Xcode 26.4 (or newer)
- iOS 16 (or newer)

## Getting Started

1. Clone the repository:
    ```
    git clone https://github.com/voximplant/ios-sdk-v3-demo.git
    ```
2. Open the desired project in Xcode (e.g. `AudioCall/audio-call.xcodeproj`).
3. Run `AudioCall` on a real device or a simulator. Run `AudioCallKit` and `VideoCallKitHelper` on a real device: CallKit and PushKit require a device, and `VideoCallKitHelper` also needs the camera.

## Voximplant Account Setup

Make sure you have a Voximplant account. [Register here](https://voximplant.com/).

Your account should be configured with:
- Voximplant application
- At least two Voximplant users
- VoxEngine scenario
- Routing setup

## Have a Question?

- Contact us via [support@voximplant.com](mailto:support@voximplant.com)
- Create a new [issue](https://github.com/voximplant/ios-sdk-v3-demo/issues)
- Join our developer [Discord](https://discord.gg/sfCbT5u) community
