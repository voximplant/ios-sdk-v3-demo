# Video Call Kit Helper

A sample call demo application with [CallKit](https://developer.apple.com/documentation/callkit) and [PushKit](https://developer.apple.com/documentation/pushkit) integration, built with SwiftUI using the [Voximplant iOS SDK 3.x](https://github.com/voximplant/ios-sdk-releases).

This app is the Audio Call Kit project under a new name and bundle id. Calls are audio.

## Usage

### Login

<img src="../screenshots/login.png" width=220> <img src="../screenshots/start_call.png" width=220>

### Active call

<img src="../screenshots/inc_call.png" width=220> <img src="../screenshots/active_call.png" width=220> <img src="../screenshots/switch_audio.png" width=220>

### CallKit

<img src="../screenshots/callKit_inc_call.png" width=220> <img src="../screenshots/callKit_active_call.png" width=220>

## Features

- Login with Voximplant credentials
- Make and receive audio calls
- CallKit integration (native iOS call UI, call history, system call management)
- Push notifications for incoming calls

## Getting Started

1. Open `video-call-kit-helper.xcodeproj` in Xcode.
2. Build and run on a real device (required for CallKit).

> [!WARNING]
> Please consider that you need to set up a Voximplant account to make calls.

> [!WARNING]
> Push notifications require additional setup. If the application is built from the source code, [set up push notifications](https://voximplant.com/docs/guides/sdk/ios-push).

## Account Setup

Refer to the [main README](../README.md#voximplant-account-setup) for account configuration details.
