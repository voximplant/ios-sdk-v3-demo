# Video Call Kit Helper

A sample video call demo application with [CallKit](https://developer.apple.com/documentation/callkit) and [PushKit](https://developer.apple.com/documentation/pushkit) integration, built with SwiftUI using the [Voximplant iOS SDK 3.x](https://github.com/voximplant/ios-sdk-releases). CallKit is integrated through the [`VoximplantCallKitHelper`](https://voximplant.com/docs/references/ios_v3/callkithelper/documentation/voximplantcallkithelper/) framework.

## Usage

### Login

<img src="../screenshots/videocallkithelper_login.png" width=220> <img src="../screenshots/videocallkithelper_start_call.png" width=220>

### Active call

<img src="../screenshots/videocallkithelper_inc_call_app.png" width=220> <img src="../screenshots/videocallkithelper_active_call_app.png" width=220> <img src="../screenshots/videocallkithelper_switch_audio.png" width=220> <img src="../screenshots/videocallkithelper_switch_effect.png" width=220>

### CallKit 

<img src="../screenshots/videocallkithelper_inc_call.png" width=220> <img src="../screenshots/videocallkithelper_callkit_active_call.png" width=220>

## Features

- Login with Voximplant credentials
- Make and receive video calls
- Local and remote video on the call screen
- Turn the camera on and off, and switch between the front and back cameras
- Mute the microphone and switch the audio output device
- Background blur and a background image on iOS 18 through [`VoximplantVideoEffects`](https://voximplant.com/docs/references/ios_v3/videoeffects/documentation/voximplantvideoeffects/)
- CallKit integration through [`VICallKitHelper`](https://voximplant.com/docs/references/ios_v3/callkithelper/documentation/voximplantcallkithelper/vicallkithelper/) (native iOS call UI, call history, system call management)
- Push notifications for incoming calls

## Getting Started

1. Open `video-call-kit-helper.xcodeproj` in Xcode.
2. Build and run on a real device (required for CallKit, PushKit, and the camera).
3. Allow camera and microphone access when the app asks for it.

## Invite Link

(WIP add tf link)

> [!WARNING]
> Please consider that you need to set up a Voximplant account to make calls.

> [!WARNING]
> Push notifications require additional setup. If the application is built from the source code, [set up push notifications](https://voximplant.com/docs/guides/sdk/ios-push). If the application was installed from the invite link, push notifications cannot be configured.

## Account Setup

Refer to the [main README](../README.md#voximplant-account-setup) for account configuration details.
