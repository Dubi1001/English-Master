# English Master

A complete AI-powered English learning platform with CET-4, CET-6, IELTS and TOEFL practice.

## Project status

This repository starts with a runnable MVP foundation. It is not yet a production-ready Duolingo replacement.

## Features in this starter

- FastAPI backend with health, course, exam and vocabulary endpoints
- PostgreSQL and Redis services through Docker Compose
- Exam tracks: CET-4, CET-6, IELTS and TOEFL
- 5,278-entry syllabus-based CET-4/CET-6 list (plus 8 legacy starter entries; not claimed as a complete official list), with 4,030 CET-4-tagged and 1,261 CET-6-tagged entries in the app; source and dataset licensing are documented in `backend/data/CET_VOCABULARY_ATTRIBUTION.md`
- Optional Ollama-compatible local AI tutor, multi-turn chat and original per-word contextual example generation
- Flutter Android and Windows vocabulary client build pipeline with swipe navigation, text-to-speech, a 10-question multiple-choice quiz and exam-specific spelling dictation
- AI conversation screen with English (UK) speech recognition and spoken replies
- In-app Bilibili CET-4/CET-6 course recommendations that open externally without copying creator materials
- GitHub Actions checks Flutter analysis and tests, builds Android APK and Windows desktop release artifacts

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

GitHub Actions checks dependencies, static analysis and tests, then builds an Android release APK and a Windows desktop release. Both are published as workflow artifacts when the corresponding jobs pass. This repository remains an MVP foundation, not a production-ready Duolingo replacement.

## Planned roadmap

1. Authentication, user profiles and synchronized progress
2. Spaced repetition, exercise engine, mistakes notebook and course authoring
3. CET-4/CET-6/IELTS/TOEFL skill modules and mock tests
4. AI writing feedback, richer speaking assessment and conversational speaking exercises
5. Flutter client parity, deployment, backups and security hardening

## Vocabulary quiz

The mobile client includes a 10-question multiple-choice quiz for CET-4, CET-6, IELTS and TOEFL. Questions and answer options are shuffled for each session, immediate feedback is shown after each answer, and the best score is stored locally per exam track.

## Vocabulary sessions

The learner can select a vocabulary track (All, CET-4, CET-6, IELTS or TOEFL), enter a custom session size from 1 to 200 words, and start a newly shuffled session. Progress and review-word IDs are stored separately for each track on the device. Learners can mark words as mastered or add them to the review queue, view track-specific counts, and launch a shuffled review session for saved mistakes. The backend vocabulary endpoint also supports exam filtering with `?exam=CET6` and optional server-side random ordering with `?shuffle=true`.

## Content and licensing

The app currently contains 5,278 syllabus-based CET entries from `exam-data/CETVocabulary`, plus 8 legacy starter entries (5,286 total). The app has 4,030 CET4-tagged and 1,261 CET6-tagged entries. The upstream dataset marks 1,253 words as CET-6; the app's tag totals also include overlapping legacy entries. This is a substantial study corpus, not a verified complete or current official word list: the NEEA syllabus PDF describes 5,418 headwords. Source, modifications, license terms and Bilibili references are documented in `backend/data/CET_VOCABULARY_ATTRIBUTION.md`.

The imported dataset is licensed CC BY-NC-SA 4.0 and is intended for non-commercial learning. Redistribution of the dataset or adaptations must retain attribution, indicate changes and use the same license. Do not use it commercially without separate permission. Third-party exam-paper example sentences and paid Bilibili course materials are not copied into the app. Context sentences are generated as original examples by the user's configured local Ollama model.

## License

No project-wide license has been selected yet. Do not assume this repository is open-source licensed until a license is added.


### Learning progress

The mobile app stores mastered-word and review-word IDs locally on the device using SharedPreferences, separately for All, CET-4, CET-6, IELTS and TOEFL. During a vocabulary session, mark a word as “认识了” or “还不认识 · 加入复习”; the choice is retained across app restarts. A lightweight spaced-repetition schedule is also stored per exam track: successful recalls are scheduled after 1, 3, 7, 14, 30 and 60 days (then the interval grows, capped at 180 days), while missed words become due immediately. Review sessions shuffle saved mistakes together with words whose review date has arrived. This is device-local progress and is not yet synchronised between Windows, Android, and the server.


## Spelling and listening dictation

The mobile client includes a short dictation session for CET-4, CET-6, IELTS or TOEFL. It plays each selected word with the device's English (UK) text-to-speech voice, accepts typed spelling, provides an optional Chinese meaning hint, checks answers immediately, and stores the best score and missed-word IDs locally for each exam track. Sessions contain up to 10 randomly selected words from the selected exam track. This is word-level dictation, not yet a full sentence listening exercise.


## CET-4 / CET-6 vocabulary corpus and contextual memorisation

The API serves the expanded syllabus dataset from `backend/data/cet_vocabulary.json`. It contains 5,278 entries adapted from a dataset based on the 2016 revised national CET-4/CET-6 syllabus; the upstream dataset marks 1,253 entries as CET-6. The NEEA-hosted syllabus PDF describes 5,418 headwords, so this imported 5,278-entry corpus is a substantial starter list, not a verified complete official word list. The project preserves eight additional legacy starter entries. The app uses the syllabus level marker to separate CET-4 and CET-6 tracks and randomizes samples across the full selected track rather than only the first page.

Each word card can request an original contextual example sentence and Chinese translation from the configured local Ollama model. Generated examples are cached on the device and can be played with text-to-speech. This avoids redistributing third-party example sentences from exam papers or paid video courses. Context generation requires the backend to reach a running Ollama service; the vocabulary list itself remains available without AI. Official reference: https://cet.neea.edu.cn/res/Home/1704/55b02330ac17274664f06d9d3db8249d.pdf

The imported vocabulary dataset is licensed **CC BY-NC-SA 4.0** and is intended for non-commercial use. Attribution, modification notes and redistribution obligations are documented in `backend/data/CET_VOCABULARY_ATTRIBUTION.md`. Do not use this dataset commercially without separate permission. Bilibili courses are linked only as learning references; paid course material and video transcripts are not copied into the app.


## Bilibili learning resources

The mobile home screen includes a Bilibili resources page with curated CET-4/CET-6 vocabulary explanations, listening/reading practice and contextual-memory references. Links open on Bilibili; videos, paid handouts and transcripts are not downloaded or redistributed. The vocabulary data itself comes from the separately attributed syllabus-based dataset, not by copying creators' course materials.


## Contextual cloze practice

The mobile app includes a five-question contextual cloze mode for CET-4, CET-6, IELTS and TOEFL. It retrieves words from the selected exam track, requests an original sentence and Chinese translation from the configured local Ollama model when no cached context exists, then asks the learner to choose the missing target word from four options. Learners can play the full sentence with device text-to-speech. Generated contexts are cached locally to avoid repeated model calls. This mode requires the API and local Ollama model for first-time sentence generation; previously generated contexts can be reused from the local cache.


### Learning statistics
- Added an on-device dashboard for CET-4, CET-6, IELTS and TOEFL.
- Shows mastered words, incorrect words, due spaced-repetition reviews, and best scores for vocabulary quiz, spelling dictation and contextual cloze.
- Statistics are read from local app preferences and are not synced between devices.
