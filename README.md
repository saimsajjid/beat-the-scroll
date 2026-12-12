# Beat The Scroll - Focus Timer & Study Spot Finder (CITE 2026)

> **CITE 2026 Mobile Application Development Competition**  
> Built by Saim Sajid and Asadullah Waheed. A distraction-free study companion that combines an anti-cheat focus timer, streak and XP milestones, real-time student rankings, and Haversine-sorted nearby study spots.

---

## Repository & Tech Stack

- **GitHub Repository:** [https://github.com/saimsajjid/beat-the-scroll](https://github.com/saimsajjid/beat-the-scroll)
- **Latest APK Build:** [Releases (`v1.0.0`)](https://github.com/saimsajjid/beat-the-scroll/releases/tag/v1.0.0)
- **Framework:** Flutter (Material 3) + native Android (`Kotlin`) helpers
- **Backend & Auth:** Firebase Authentication (Email/Password) + Cloud Firestore with owner-scoped security rules
- **Places & Location:** `geolocator` + OpenStreetMap Overpass API with parallel Photon & Nominatim failover + native Android Maps directions

---

## Judge Demo Account

- **Email:** `demo@cite.com`
- **Password:** `demo123`
- **Pre-seeded Data:** 4-day study streak (`230 XP`), 4 completed focus sessions across subjects (`Exam Prep`, `Coding`, `Reading`, `Assignment`), 4 unlocked achievements, 2 saved study spots (`COMSATS Library`, `Public Library`), 1 published review, and live leaderboard entry.

---

## Screenshots

| Home Dashboard | Focus Timer | Nearby Study Places | Place Details |
| :---: | :---: | :---: | :---: |
| ![Home Dashboard](screenshots/01_home.png) | ![Focus Timer](screenshots/05_focus_timer.png) | ![Nearby Study Places](screenshots/06_nearby.png) | ![Place Details](screenshots/07_place_details.png) |

| Profile | Achievements | Study Leaderboard | My Favourites |
| :---: | :---: | :---: | :---: |
| ![Profile](screenshots/02_profile.png) | ![Achievements](screenshots/03_achievements.png) | ![Study Leaderboard](screenshots/04_leaderboard.png) | ![My Favourites](screenshots/08_saved.png) |

---

## Key Highlights

- **Anti-Cheat Focus Engine:**
  - Tracks session duration using a monotonic `Stopwatch` instead of the device clock so changing system time cannot forge study minutes.
  - Detects when you leave the app while unlocked (`WidgetsBindingObserver` + Android `PowerManager`/`KeyguardManager`) and pauses the timer automatically while posting a reminder notification.
  - Keeps counting if you lock your phone screen to study, showing a live countdown notification and alerting you when the timer hits `00:00`.
  - Includes a compact **Keep Screen Awake** toggle (`FLAG_KEEP_SCREEN_ON`) at the top right of the timer ring for desk sessions.
  - Saves active progress locally every 5 seconds via `SharedPreferences` and restores interrupted sessions paused on restart.
  - Enforces a single-device session lock (`activeSession`) and an idempotent Firestore transaction (`!existingSession.exists`) with create-only `firestore.rules` so the same session ID can never earn XP twice.

- **Progress, Achievements & Real-Time Leaderboard:**
  - Interactive **Last 7 Days** and **Last 30 Days** bar charts, daily goal tracking (`15 – 480` min custom target), and daily 2-session challenges.
  - Dedicated **Achievements** screen with 8 study milestones and an animated **All / Unlocked / Locked** filter slider.
  - Full-screen **Session Complete** celebration showing only newly unlocked milestones, daily goal progress, and next milestone preview.
  - Live **Study Leaderboard** backed by `leaderboard/{uid}` in Cloud Firestore, updating automatically as students finish sessions.

- **Nearby Study Places, Favourites & Reviews:**
  - Finds libraries, study centres, and cafes sorted nearest-first with exact **Haversine** distances (`lib/core/haversine.dart`).
  - Races 4 Overpass mirrors in parallel alongside Photon (with sequential Nominatim fallback) so slow mirrors do not stall results.
  - Bookmark favourites to `users/{uid}/favourites`, submit validated 1–5 star ratings and reviews to `places/{placeId}/reviews`, and launch native **Get Directions** directly in Google Maps.

- **Clear Offline & Permission Recovery:**
  - Dedicated recovery cards for disabled GPS, denied permissions, offline network state, empty searches, and pending XP sync (`Claim XP`) when a session finishes offline.

- **Neo-Brutalist Whiteboard Aesthetic:**
  - Clean white canvas (`#FFFFFF`), crisp ink borders (`#141414`), tactile cards, Space Grotesk / Plus Jakarta Sans / JetBrains Mono typography, and a reactive blinking mascot.
  - Zero-emoji UI and zero clutter badges.

---

## Project Structure

| Directory | Responsibility |
| :--- | :--- |
| `lib/core/` | Theme tokens, Haversine distance utility, date/distance formatters, haptics, and safe bottom padding |
| `lib/models/` | `FocusSession`, `UserProfile`, `StudyPlace`, `PlaceReview`, and `LeaderboardEntry` models |
| `lib/services/` | `AuthService`, `FirestoreService`, `PlacesService`, `LocationService`, `LocalSessionStore`, `MapsLauncher`, `FocusNotificationService` |
| `lib/state/` | `ChangeNotifier` controllers (`AuthController`, `FocusController`, `PlacesController`, `ProgressController`) |
| `lib/screens/` | Auth, Home Dashboard, Focus Timer, Session Complete, Achievements, Leaderboard, Nearby Places, Place Details, Favourites, Profile, Splash |
| `lib/widgets/` | Reusable mascot, tactile containers, floating navigation bar, profile avatar, goal sheet, and feedback cards |
| `firestore.rules` | Owner-scoped read/write rules, immutable session records, validated reviews, and safe public leaderboard documents |

---

## Setup & Run Locally

1. **Install dependencies:**
   ```bash
   flutter pub get
   ```

2. **Add Firebase configuration** (gitignored for credential protection):
   - Place your Firebase Android config at `android/app/google-services.json`.
   - Enable **Email/Password** sign-in in Firebase Authentication and create a **Cloud Firestore** database.

3. **Deploy Firestore security rules:**
   ```bash
   firebase deploy --only firestore:rules
   ```

4. **Run tests & static analysis:**
   ```bash
   flutter analyze
   flutter test
   ```

5. **Run on device or build release APK:**
   ```bash
   flutter run
   flutter build apk --release
   ```
