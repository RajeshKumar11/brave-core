# Android TV and older Android builds

This fork keeps Brave buildable for Android TV / Google TV and extends the
minimum Android version below upstream Brave's Android 10 (API 29) requirement.
Upstream Brave no longer ships builds for older Android TV releases; the changes
below restore TV launcher support and allow installing on Android 8.0 (API 26)
and newer, covering Android TV 8.0, 8.1 and 9.0 in addition to Android 10+.

## Summary of changes

### Android TV / Google TV support

- **Leanback launcher entry**: the default launcher alias
  (`com.google.android.apps.chrome.Main`) and Brave's alternate app-icon aliases
  declare `android.intent.category.LEANBACK_LAUNCHER`, so Brave appears in the
  Android TV / Google TV home screen app list.
- **TV banner**: `brave/android/java/brave-res/drawable/brave_tv_banner.xml` is
  a 320x180 (160x90 dp) banner built from solid colors so it also renders on
  older Android TV versions.
- **Installable on TV devices**: `android.software.leanback` is declared as an
  optional feature (`android:required="false"`), and the existing optional
  touchscreen declaration is preserved. The APK still installs on phones and
  tablets.
- **Tablet browser UI on TV**: `DeviceFormFactor` treats television mode
  (`Configuration.UI_MODE_TYPE_TELEVISION`) as a tablet, which enables the tab
  strip and tablet browser layout on TVs that otherwise report phone-sized
  widths at TV densities.
- **D-pad navigation in web pages**: Blink spatial navigation is enabled
  automatically on Android TV (`base::android::device_info::is_tv()`), so the
  remote's directional pad moves focus between links, buttons and form fields.
- **Desktop sites by default**: Android TV requests desktop sites by default
  (`DesktopSiteUtils`). The desktop user agent also makes Chromium ignore the
  mobile viewport meta tag, giving pages a desktop layout on TV screens. An
  explicit per-site "Desktop site" opt-out is still honored.

### Older Android versions

- **Minimum SDK lowered to API 26 (Android 8.0)**: Chromium's
  `default_min_sdk_version` is 26 instead of 29 in this fork. API 26 is the
  lowest version where all Java library APIs used by Chromium 160's Android code
  (for example `java.time`, `java.nio.file` and `java.util.Base64`) exist
  without core library desugaring. It is also the minimum used by Chromium-based
  Android TV products such as Google's Cobalt.
- **Javaless child process service gated on API 29+**: Chromium's native
  sandboxed child process service uses NDK AIDL (`libbinder_ndk`), which only
  exists on Android 10+ and is enabled at runtime only on Android 16+. The
  `content/app/BUILD.gn` patch excludes that service and its AIDL native
  dependencies when `android_ndk_api_level < 29`, so the regular Java child
  process service is used on Android 8.0-9.0.
- **Android 8.x compatibility guards**: Chromium 160 uses a few NDK APIs that
  were added in Android 9 (API 28) or Android 10 (API 29) without runtime
  guards now that upstream's minimum is 29. The fork adds:
  - `media/audio/android/aaudio_stream_wrapper.cc`: guard
    `AAudioStreamBuilder_setUsage` and `setInputPreset` (API 28+) with
    `__builtin_available(android 28, *)`.
  - `gpu/command_buffer/service/shared_image/ahardwarebuffer_image_backing_factory.cc`
    and `media/gpu/android/ndk_video_encode_accelerator.cc`: guard
    `AHardwareBuffer_lockPlanes` (API 29+) with
    `__builtin_available(android 29, *)`.
  - NDK MediaCodec wrappers (`ndk_media_codec_wrapper.cc`,
    `ndk_video_encode_accelerator.cc`, `ndk_audio_encoder.cc`) are annotated
    `REQUIRES_ANDROID_API(29)`; they are compiled with
    `-Wunguarded-availability` disabled and only invoked behind API 29 runtime
    checks, so Android 8.x builds compile while Android 10+ devices still use
    the NDK encoders.

Android 6.0/7.x (API 23-25) is not supported by this build: Chromium 160 uses
`java.util.function` (API 24+) across hundreds of files and `java.time` (API 26+)
in several UI components, which D8 cannot backport without core library
desugaring.

## Building

Follow the standard Brave build setup (Linux x86-64 build host, Node 26, pnpm 11).
A full Chromium Android build needs roughly 100 GB of disk, 16+ GB of RAM and a
machine with many cores; expect several hours for a clean build on a laptop-class
CPU.

```sh
pnpm run init --target_os=android --target_arch=arm64 --no-history
./src/build/install-build-deps.sh --android

# 32-bit ARM APK for older TV sticks and boxes
script/build_android_tv.sh arm

# 64-bit ARM APK for newer Android TV / Google TV devices
script/build_android_tv.sh arm64

# x86 APK for Android TV emulators
script/build_android_tv.sh x86
```

The script runs the equivalent of:

```sh
pnpm run build Static --target_os=android --target_arch=<arch> \
  --target_android_output_format=apk \
  --gn=symbol_level:0 --gn=android_static_analysis:off
```

The APKs are written to `src/out/android_Static_<arch>/apks/` (for example
`BraveMonoarm.apk`, `BraveMonoarm64.apk`, `BraveMonox86.apk`).

Notes:

- `dcheck_always_on` defaults to true for non-official Chromium builds, which
  enables V8 debug code and DCHECKs (slower build and runtime). The
  `script/build_android_tv.sh` helper disables them
  (`--gn=dcheck_always_on:false --gn=enable_expensive_dchecks:false`) for faster,
  leaner TV builds; pass `--gn=dcheck_always_on:true` to re-enable them.
- Building `x86` compiles V8 host tools as 32-bit Linux binaries. On Debian /
  Ubuntu hosts install `libc6-i386 lib32stdc++6` so those tools can run.
- If you only want the default TV-capable build without the helper script, plain
  `pnpm run build Static --target_os=android --target_arch=arm64
  --target_android_output_format=apk` works as well; the TV and minimum-SDK
  behavior is enabled by the repository patches.

## Installing

```sh
adb install -r src/out/android_Static_arm/apks/BraveMonoarm.apk
adb shell monkey -p com.brave.browser_default -c android.intent.category.LEANBACK_LAUNCHER 1
```

Non-official builds use the `com.brave.browser_default` package name. The APK
is signed with Chromium's test key; provide Brave signing environment variables
(`brave_android_keystore_path`, `brave_android_keystore_name`,
`brave_android_keystore_password`, `brave_android_key_password`) for a release
signed APK.

## Testing with Android TV emulators

Android TV x86 system images are available from API 23 through API 34. Build the
`x86` APK and create an AVD with an `android-tv` image, then install the APK and
launch it through the Leanback launcher category:

```sh
avdmanager create avd -n tv29 -k "system-images;android-29;android-tv;x86" -d tv_1080p
emulator -avd tv29 -no-window -no-audio -gpu swiftshader_indirect &
adb wait-for-device
adb install -r src/out/android_Static_x86/apks/BraveMonox86.apk
```

See the Android TV section of the commit message for the emulator matrix used
to verify this fork (API 26, 28, and 29+).
