# Trademarks and branding

The source code in this repository is open source under the [MIT License](LICENSE). The **Inspekt.ID** brand is not.

## What's reserved

These are not covered by the MIT License, and all rights in them are reserved:

- the name **Inspekt.ID**, and names confusingly similar to it;
- the Inspekt.ID logo, including the animated logo drawn in `InspektID/AnimatedLogoView.swift`;
- the app icon (`InspektID/Assets.xcassets/AppIcon.appiconset/`);
- the `inspekt.id` domain and the official App Store listing.

They're kept in the repository so that the source is exactly what ships in the official app.

## What you can do

- Read, build, modify and run the code, including on your own devices.
- Build and distribute your own app from it, under the terms of the MIT License, **as long as you rebrand it first** (see below).
- Say that your app is "based on Inspekt.ID" or "built from the Inspekt.ID source code", as a factual statement.

## Before you distribute your own build

If you distribute an app built from this code (on the App Store, TestFlight, enterprise distribution, or otherwise), you must:

1. **Rename it.** Change the display name (`INFOPLIST_KEY_CFBundleDisplayName` in the target's build settings) and the "Inspekt.ID" strings shown in the app, such as the Home title, the About screen, Settings and the welcome screens.
2. **Replace the icon and logo.** Use your own app icon, and replace or remove `AnimatedLogoView`.
3. **Use your own bundle ID**, in `Config/Local.xcconfig` (see the README). The exported `.gmrtd` document type is derived from it, so your app won't claim Inspekt.ID's file type.
4. **Use your own privacy policy and support links** in place of `https://inspekt.id/privacy`, and your own Firebase project if you use analytics.
5. **Don't suggest your app is the official Inspekt.ID app** or is endorsed by its maintainers.

Building and running the unmodified app on your own devices, for development or evaluation, is fine.

## Questions

For permission to use the Inspekt.ID name or branding, or questions about this policy, open an issue in this repository.
