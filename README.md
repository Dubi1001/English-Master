# English Master

A complete AI-powered English learning platform with CET-4, CET-6, IELTS and TOEFL practice.

## Project status

This repository starts with a runnable MVP foundation. It is not yet a production-ready Duolingo replacement.

## Features in this starter

- FastAPI backend with health, course, exam and vocabulary endpoints
- PostgreSQL and Redis services through Docker Compose
- Exam tracks: CET-4, CET-6, IELTS and TOEFL
- 48 curated vocabulary entries across CET-4, CET-6, IELTS and TOEFL tags (starter set, not a complete or official exam bank)
- Optional Ollama-compatible local AI tutor and multi-turn chat endpoints
- Flutter Android vocabulary client with swipe navigation and text-to-speech
- AI conversation screen with English (UK) speech recognition and spoken replies
- Automatic Flutter analysis, tests and release-APK build through GitHub Actions

## Quick start (API + database)

1. Copy `.env.example` to `.env` and adjust credentials.
2. Run `docker compose up --build`.
3. Open `http://localhost:8000/health` or `http://localhost:8000/docs`.

## Local AI

Install Ollama separately and pull a model suitable for your hardware, then set `OLLAMA_BASE_URL` and `OLLAMA_MODEL` in `.env`. The tutor endpoint returns a clear unavailable response if Ollama is not running.

## Android

Open the `mobile/` directory with Flutter tooling. Install dependencies with `flutter pub get`, then run or build with a reachable backend URL:

```bash
flutter run --dart-define=API_BASE_URL=http://YOUR_SERVER_IP:8000
flutter build apk --release --dart-define=API_BASE_URL=http://YOUR_SERVER_IP:8000
```

The default `http://10.0.2.2:8000` address is for an Android emulator. A physical phone must use the backend server's reachable LAN or public address. Voice input uses the device speech-recognition service and requires Android microphone permission; spoken AI replies use the device's available `en-GB` text-to-speech voice. Voice recognition and speech synthesis availability/quality vary by device. The AI chat endpoint requires the configured Ollama service to be reachable by the backend.

A GitHub Actions workflow checks Flutter dependencies, static analysis, tests and release APK generation. The generated APK is published as a workflow artifact. This repository remains an MVP foundation, not a production-ready Duolingo replacement.

## Planned roadmap

1. Authentication, user profiles and synchronized progress
2. Spaced repetition, exercise engine, mistakes notebook and course authoring
3. CET-4/CET-6/IELTS/TOEFL skill modules and mock tests
4. AI writing feedback, richer speaking assessment and conversational speaking exercises
5. Flutter client parity, deployment, backups and security hardening

## Vocabulary sessions

The Android learner can select a vocabulary track (All, CET-4, CET-6, IELTS or TOEFL), enter a custom session size from 1 to 200 words, and start a newly shuffled session. The backend vocabulary endpoint also supports exam filtering with `?exam=CET6` and optional server-side random ordering with `?shuffle=true`.

## Content and licensing

The current 48-word vocabulary set is an original curated starter dataset. It is not a complete CET-4/CET-6/IELTS/TOEFL word list and does not claim official exam coverage. Expand it with original, public-domain, openly licensed or properly licensed material; do not redistribute copyrighted test papers without permission. Use original, public-domain, openly licensed or properly licensed material for exam preparation; do not redistribute copyrighted test papers without permission.

## License

No project-wide license has been selected yet. Do not assume this repository is open-source licensed until a license is added.


### Learning progress

The mobile app stores mastered-word and review-word IDs locally on the device using SharedPreferences. During a vocabulary session, mark a word as “认识了” or “还不认识 · 加入复习”; the choice is retained across app restarts. This is device-local progress and is not yet synchronised between Windows, Android, and the server.
