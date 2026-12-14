# Art Week

An iPhone app that teaches the art market to people coming from finance, in about 10 minutes a day: a market brief, an artist of the day, a short lesson on how art prices work, and a quiz.

## Status

Version 1, step 1: build test. The app has four tabs (Today, Learn, Artists, Quiz) and sample content (2 lessons, 3 artists, 10 questions). News comes in a later step.

## How it is built

- SwiftUI, iOS 18 or later, iPhone only.
- The Xcode project is generated from `project.yml` with [XcodeGen](https://github.com/yonaskolb/XcodeGen).
- Content lives in `ArtWeek/Resources/Content/content.json`.
- GitHub Actions (`.github/workflows/build.yml`) builds an unsigned `ArtWeek.ipa` on every push and pull request. Pushes to `main` also publish it as a release.

## Install on an iPhone (no paid developer account)

1. Set up [SideStore](https://sidestore.io) on the iPhone once (needs a computer for the first pairing).
2. Download `ArtWeek.ipa` from the latest release or the Actions run.
3. Open the file with SideStore. It signs the app with your Apple ID.
4. SideStore refreshes the 7-day signature in the background.
