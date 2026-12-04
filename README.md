# uni-carpool-app


A university carpooling mobile and web application built with **Flutter** and **Supabase** to help students find rides, post rides, manage their bookings, and set up their profiles.

## Features

- **Authentication & Verification:** University email sign-in (`login_screen.dart`) and code/link verification (`verify_code_screen.dart`).
- **Profile Setup & Management:** First-time profile setup (`profile_setup_screen.dart`) and user profile view (`profile_screen.dart`).
- **Ride Discovery & Booking:** Browse available rides (`find_rides_screen.dart`) and manage active/past rides (`my_rides_screen.dart`).
- **Post a Ride:** Offer rides to fellow students (`post_ride_screen.dart`).
- **Navigation Hub:** Central home navigation (`home_screen.dart`) connecting core app views.

## Tech Stack

- **Frontend:** Flutter (Dart), Material 3, Riverpod (`ProviderScope`)
- **Backend & Auth:** Supabase (`Auth`, database/backend services)
- **Target Platforms:** Web, Android, iOS

## Project Structure

```text
lib/
├── main.dart
├── splash_screen.dart
├── login_screen.dart
├── verify_code_screen.dart
├── profile_setup_screen.dart
├── home_screen.dart
├── find_rides_screen.dart
├── post_ride_screen.dart
├── my_rides_screen.dart
└── profile_screen.dart
