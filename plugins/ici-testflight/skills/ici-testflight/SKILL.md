---
name: ici-testflight
description: Ship a delivered Flutter app to TestFlight on the ICI TECH App Store Connect account end to end - find or replace the project under /Volumes/MacMini/projects, patch Info.plist (iPad full-screen/rotation and encryption-export keys) and the signing team, create the App Store Connect app record if it is new, build and upload with fastlane, then set up the internal "test" group with the configured testers and a public TestFlight link submitted to beta review. Use when the user gives an app folder (often in ~/Downloads) and says "bunu tf çık", "TestFlight'a at", "tf'ye yükle", "yeni app attım tf çıkalım", "bunu da tf çıkıcaz", or wants an updated build of an app that is already on TestFlight. Not for App Store review submission or Google Play.
argument-hint: "<app folder> [another folder ...]"
---

# ici-testflight

One command turns a delivered Flutter app into a TestFlight build with internal
and public testing on the **ICI TECH** account.

Account settings (API key path, team ids, Apple ID, testers, reference app)
live only on the machine, in `~/.fastlane/ici_testflight.json` (format at the
top of `scripts/config.rb`). This repo is public: never write emails, tester
names, ids or key contents into the skill files. If the file is missing, ask
the user for the values and create it (chmod 600). Never use
`~/.fastlane/api_key.json`; that key belongs to the B1 account.

Scripts are run through `scripts/run.sh` (Ruby with fastlane gems, UTF-8):

```bash
S=<this skill dir>/scripts
$S/run.sh inspect.rb <folder>
```

Talk to the user in Turkish. Keep a task list; several apps can run one after
another, and builds can run in the background while you prepare the next app.

## 1. Inspect

If you were given a `.zip` (handoff archives usually are), extract it into a
new folder of its own next to it (`mkdir X && unzip -q X.zip -d X`) and use
that folder.

`$S/run.sh inspect.rb <folder>` prints JSON: Flutter root, pubspec name and
version, flavor (`production` or empty), production bundle id, Android id,
iPhone orientations, notes files and `existing_in_projects`.

- Read the notes files (README, TESLIM_NOTU, DEVELOPER_HANDOFF). They may
  state the intended bundle id, store name, or that an id is a placeholder.
  If the notes give a different bundle id than the project, or call it a
  placeholder, ask the user before going on.
- If the version is below `1.0.0` (e.g. `0.1.0+1`), set it to `1.0.0+1` in
  pubspec.yaml (the user's standing choice) and say so in the report.
- Take the store name from the notes (`store/README.md`, listing files,
  "mağaza başlığı"); you need it in step 5.
- `iphone_only: true` (`TARGETED_DEVICE_FAMILY = 1`) is fine; the iPad keys are
  still added and do no harm.

## 2. Find or replace in projects

- **`existing_in_projects` has a match:** this app was shipped before. Replace
  it with the new delivery:
  `$S/replace_project.sh <existing_root_or_container> <new_root_or_container>`.
  Old copy goes to the Trash as "<name> (eski <stamp>)"; `.git` and
  `fastlane/` are kept. Match the same level on both sides: if the delivery
  is a container like `Game/1_kaynak_kod/app`, replace the container that
  holds the existing root at the same relative path. Report what changed
  between the two (files only in old / only in new) in one or two lines.
- **No match:** copy the delivery into `/Volumes/MacMini/projects/` (keep its
  folder name; `rsync -a --exclude build --exclude .dart_tool`), then
  `git init && git add -A && git commit -m "Baseline: teslim hali"` there.

From here on work only in the projects copy, never in Downloads.

## 3. iOS settings

`$S/run.sh patch_ios.rb <flutter_root>` sets:

- `ITSAppUsesNonExemptEncryption=false`, so the export-compliance question
  never appears;
- `UIRequiresFullScreen` and `UIRequiresFullScreen~ipad` = true, plus iPad
  orientations, so the upload does not fail on the iPad multitasking /
  orientation rule (portrait-only on iPhone gives Portrait + UpsideDown on
  iPad; if the game supports landscape, all four);
- `DEVELOPMENT_TEAM = <team_id>` before every `PRODUCT_BUNDLE_IDENTIFIER`.

Pass `--ipad-all-orientations` only if the code clearly supports landscape
while Info.plist says otherwise.

Then **always** run `$S/run.sh uiscene.rb <flutter_root>`. iOS 27 does not
launch an app built with the iOS 27 SDK (Xcode 27) unless it uses the UIScene
lifecycle; such a build uploads fine but quits at once on testers' phones.
The script adds `UIApplicationSceneManifest` to Info.plist, creates
`SceneDelegate.swift` (`FlutterSceneDelegate`) and adds it to the Runner
target, and moves plugin registration in `AppDelegate.swift` to
`FlutterImplicitEngineDelegate`. If it prints a warning that AppDelegate uses
a window, method channels or registrar, move that code as the Flutter guide
says (https://flutter.dev/to/uiscene-migration) before building.

**Privacy manifest tracking keys (ITMS-91064).** In
`ios/Runner/PrivacyInfo.xcprivacy`, `NSPrivacyTracking` must agree with
`NSPrivacyTrackingDomains`: empty list → `false`, non-empty list → `true`.
`true` with an empty list uploads fine, shows `VALID`, then turns the version
into **Invalid Binary** when it is submitted for review (Tidyland, Flockle,
Embergeist, 2026-12). AdMob/ATT alone is not a reason for `true`: the ad SDKs
carry their own manifests. Fix with
`plutil -replace NSPrivacyTracking -bool NO ios/Runner/PrivacyInfo.xcprivacy`.
The `ici_beta` lane checks this before building and stops if they disagree.

If the Mac has a simulator for the newest iOS, a quick launch check is worth
it before uploading a new app: `flutter run -d <sim>`. If Flutter prints
"has not been migrated to the UIScene lifecycle", the app will not open.

## 4. Fastlane

`$S/run.sh setup_fastlane.rb <flutter_root> <bundle_id> <flavor>` writes
`fastlane/IciTestflight` (lane `ici_beta`) and imports it from the Fastfile.
An existing Fastfile keeps its own lanes. Build number is the latest
TestFlight build + 1, or 1 for a new app.

## 5. App Store Connect record

`$S/run.sh asc.rb status <bundle_id>`.

- If the bundle id is not registered: `$S/run.sh asc.rb bundle <bundle_id> "<Name>"`.
- If the app does not exist, pick the store name: the name the notes give,
  otherwise "<Game>: <short hook>" in English, at most 30 characters (e.g.
  "Sandlume: Sand Pour Puzzle"). Then run
  `$S/produce.sh <bundle_id> "<name>"` **in a Terminal panel tab**
  (`run_in_terminal`), because it uses the Apple ID session and may ask for a
  2FA code. Read the tab; if it waits for a code, tell the user to type it
  there. If the name is taken, choose another and run it again.
  Confirm with `asc.rb status` afterwards.

## 6. Build and upload

```bash
cd <flutter_root> && flutter pub get && (cd ios && LANG=en_US.UTF-8 pod install)
cd <flutter_root> && LANG=en_US.UTF-8 LC_ALL=en_US.UTF-8 FASTLANE_SKIP_UPDATE_CHECK=1 \
  fastlane ios ici_beta > <scratchpad>/<app>_tf.log 2>&1
```

Run the fastlane line in the background. On success the log has
`ICI_TF_UPLOADED build=N`. Then `$S/run.sh asc.rb wait <bundle_id> N` until
`VALID`.

Common failures:

- *multibyte char / US-ASCII*: the UTF-8 env vars were missing (lane files
  written from 1.2.0 start with `# encoding: utf-8`, older ones need the env).
- *ITMS-91064 risk* from `ici_privacy_check`: see "Privacy manifest tracking
  keys" in step 3.
- *Could not find lane*: run from the Flutter root, the lane is `ios ici_beta`.
- Release build crashes or refuses to start on test ad ids (some deliveries
  guard this): ask the user; for internal QA pass
  `ICI_FLUTTER_BUILD_ARGS="--dart-define=ALLOW_TEST_ADS_IN_RELEASE=true"`
  only if the code supports that define.
- Signing errors: check `DEVELOPMENT_TEAM` and that the bundle id exists.

## 7. Testers

- `$S/run.sh asc.rb internal <bundle_id>` creates the internal `test` group
  (all builds) and adds the testers listed in the local config (matched by ASC first + last name).
- `$S/run.sh asc.rb public <bundle_id> "<one-sentence beta description>" ["<what to test>"]`
  copies the beta-review contact and feedback email from the reference app, writes
  the description and What to Test, creates the `Public Beta` group with a
  public link, adds the latest VALID build and submits it to beta review.
  Write the description yourself from the notes (English, one sentence, what
  the player does). For an update, the default What to Test is fine unless
  the notes list changes.

If the beta-review step says "Another build is in review", an older build of
the same version is still waiting. The new build is already in the public
group and only needs submitting once that review ends. If the older build is
broken (e.g. it does not launch), tell the user and, with their OK, expire it
(`PATCH v1/builds/<id>` `expired: true`, irreversible), then submit the new
one again.

Do not message anyone on Slack; the internal testers get TestFlight invites
automatically.

## 8. Report

Per app, in Turkish:

- new or replaced (old copy in the Trash);
- version and build;
- the Info.plist / team changes;
- whether the ASC record was created;
- internal group members;
- public link plus beta review state (`WAITING_FOR_REVIEW` is normal; the
  link opens once Apple approves, usually within a day).

Mention anything you could not verify.
