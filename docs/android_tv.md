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
- **Additional compatibility guards**: see the `patches/` files added by the
  Android TV commits for framework API guards needed on Android 8.x and 9.

Android 6.0/7.x (API 23-25) is not supported by this build: Chromium 160 uses
`java.util.function` (API 24+) across hundreds of files and `java.time` (API 26+)
in several UI components, which D8 cannot backport without core library
desugaring.

## Building

Follow the standard Brave build setup (Linux x86-64 build host, Node 26, pnpm 11):

```sh
pnpm run init --target_os=android --target_arch=arm64 --no-history
./src/build/install-build-deps.sh --android

# 32-bit ARM APK for older TV sticks and boxes
pnpm run build Static --target_os=android --target_arch=arm \
  --target_android_output_format=apk \
  --gn=android_static_analysis:off --gn=symbol_level:0

# 64-bit ARM APK for newer Android TV / Google TV devices
pnpm run build Static --target_os=android --target_arch=arm64 \
  --target_android_output_format=apk \
  --gn=android_static_analysis:off --gn=symbol_level:0

# x86 APK for Android TV emulators
pnpm run build Static --target_os=android --target_arch=x86 \
  --target_android_output_format=apk \
  --gn=android_static_analysis:off --gn=symbol_level:0
```

The APKs are written to `src/out/android_Static_<arch>/apks/` (for example
`BraveMonoarm.apk`, `BraveMonoarm64.apk`, `BraveMonox86.apk`).

If you only want the default TV-capable build without the extra flags, plain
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
