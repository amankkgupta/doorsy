# Repository Guidelines

## Project Structure

Doorsy is a Flutter app for service booking, document storage, and payments. The entry point is `lib/main.dart`, with routing in `lib/app_routes.dart` and Provider setup in `lib/providers.dart`. Keep feature code under `lib/auth/`, `lib/home/`, `lib/product/`, `lib/profile/`, or `lib/payments/`. Reusable widgets and platform adapters live in `lib/shared/`. Declare bundled assets from `lib/assets/` in `pubspec.yaml`. Flutter tests live in `test/`, and Razorpay Supabase Edge Functions live in `supabase/functions/`.

## Build and Development

Use a Flutter SDK that satisfies the Dart constraint in `pubspec.yaml`. Run these commands from the repository root.

- `flutter pub get` resolves dependencies.
- `flutter run` launches on a connected device or emulator. Use `flutter run -d chrome` for web.
- `dart format lib test` formats Dart sources. `flutter analyze` checks them against `analysis_options.yaml`.
- `flutter test` runs the test suite.
- `bash ./cloudflare-build.sh` builds the production web bundle in `build/web`. See `DEPLOYMENT.md` for hosting setup.

## Coding Style

Use two-space indentation and let the Dart formatter handle wrapping. Use `snake_case.dart` for files, `UpperCamelCase` for types, and `lowerCamelCase` for members. Follow the existing feature layout for views, models, and view models. Keep platform-specific APIs behind conditional imports or exports when the feature also runs on web.

## Testing

Use `flutter_test` and name files `*_test.dart`. Give widget tests behavior-focused names and run a single file with `flutter test test/widget_test.dart`. Initialize or substitute Supabase before pumping `MyApp` directly. The repository has no configured minimum coverage threshold.

## Commits and Pull Requests

Recent commits use brief, plain-language subjects such as `profile page icon fixes`. Keep each commit focused. In pull requests, describe the change and verification, link related issues when available, and include screenshots for visible UI changes. Keep local Firebase configuration, signing credentials, and service secrets out of commits.
