# English Master

A complete AI-powered English learning platform with CET-4, CET-6, IELTS and TOEFL practice.

## Current milestone: Offline Android + Windows MVP (alongside the original Web/API backend)

The backend now serves a responsive Chinese/English web interface at `/`, alongside the API documentation at `/docs`.

### Available now in this codebase
- Responsive desktop/mobile browser interface
- Email registration and login with signed bearer tokens
- Password hashing with PBKDF2-HMAC-SHA256
- Personal profile endpoint
- Exam track selector: General English, CET-4, CET-6, IELTS and TOEFL
- Vocabulary cards with reveal-and-self-assess flow
- First spaced-review scheduling and progress summary
- Meaning-choice and spelling practice endpoints
- Persistent practice attempts, accuracy summary and mistake notebook
- Optional local Ollama tutor API
- PostgreSQL persistence through Docker Compose
- Flutter Android client with login/register, exam selection, vocabulary review, quizzes, mistake notebook and progress summary
- GitHub Actions checks for backend syntax/data and Flutter analysis, and builds a downloadable release APK

This is an MVP foundation, not yet a production-ready Duolingo replacement. The offline bundle currently contains 67 vocabulary entries, 15 course records and 18 lesson records. These are starter materials only, not complete CET-4/CET-6/IELTS/TOEFL syllabi or official exam papers. Content expansion and licensing review remain required.

## Run locally

1. Copy `.env.example` to `.env`.
2. Replace `POSTGRES_PASSWORD` with a unique long password. Put the same password in `DATABASE_URL` (URL-encode special characters such as `@`, `/` and `:`).
3. Generate a unique signing secret, for example with `python -c "import secrets; print(secrets.token_urlsafe(48))"`, and put it in `SECRET_KEY`. The API refuses to start with the example placeholder.
4. Run `docker compose up --build -d` from the repository root.
5. Check `docker compose ps` and `docker compose logs -f api`.
6. Open `http://localhost:8000` for the learning interface or `http://localhost:8000/docs` for API testing.

Do not expose port 8000 directly to the public internet; put the API behind an HTTPS reverse proxy and configure firewall rules before public deployment.

The API creates its required database tables at startup. PostgreSQL data persists in a Docker volume. The first run requires Docker to download the base images and Python packages.

## API endpoints

- `POST /api/v1/auth/register`
- `POST /api/v1/auth/login`
- `GET /api/v1/me` (Bearer token)
- `GET /api/v1/exams`
- `GET /api/v1/courses?exam=CET4`
- `GET /api/v1/vocabulary?exam=IELTS`
- `GET /api/v1/vocabulary/due` (Bearer token)
- `POST /api/v1/vocabulary/{id}/review` (Bearer token; JSON: `{"remembered":true}`)
- `GET /api/v1/progress/summary` (Bearer token)
- `GET /api/v1/practice/question?mode=meaning_choice&exam=CET4` (Bearer token)
- `POST /api/v1/practice/answer` (Bearer token; JSON: `{"vocabulary_id":"v001","mode":"meaning_choice","answer":"实现；达到"}`)
- `GET /api/v1/practice/mistakes` (Bearer token)
- `GET /api/v1/practice/summary` (Bearer token)
- `POST /api/v1/ai/tutor`

## Local AI

Install Ollama on the host, pull a suitable model, and configure `OLLAMA_BASE_URL` and `OLLAMA_MODEL`. The tutor endpoint returns HTTP 503 when Ollama is unavailable. Core learning APIs do not require a paid AI service.

## Android and Windows offline app

The Flutter client now launches directly into the offline learning experience. It does not require registration, a server, or an internet connection for core learning. Learning history is stored in a local SQLite database on each device.

### Android APK

From the `mobile/` directory:

```bash
flutter create --platforms=android --org com.englishmaster --project-name english_master .
flutter pub get
flutter analyze
flutter build apk --release
```

The release APK is created at `build/app/outputs/flutter-apk/app-release.apk`. The GitHub Actions workflow also builds and uploads an Android APK artifact.

### Windows desktop

From the `mobile/` directory on Windows with Flutter desktop support installed:

```powershell
flutter create --platforms=windows --org com.englishmaster --project-name english_master .
flutter pub get
flutter analyze
flutter build windows --release
```

The release application is created under `build/windows/x64/runner/Release/`. GitHub Actions packages this directory as a ZIP artifact.

### Local data and backup

The app stores its SQLite database in the operating system's application-support directory. The in-app backup action displays a JSON backup that can be copied and saved; the restore action accepts pasted JSON. Keep a copy of this backup when changing devices. The original Web/API backend remains a separate, optional server-based code path and is not required by the offline Flutter client.

## Next development milestones

1. Expand vocabulary into a structured, tagged curriculum with licensed/original learning content
2. Expand quiz types with listening audio, reading passages and richer mistake review
3. Add daily plans, streaks, lesson progression and richer learning analytics
4. Build Flutter login and full learning flow
5. Add writing feedback, speaking practice, speech recognition and TTS
6. Production deployment, HTTPS, backups, monitoring and security review

## Content and licensing

Use original, public-domain, openly licensed or properly licensed learning material. Do not redistribute copyrighted test papers without permission. No project-wide license has been selected yet.


## Third-party vocabulary data

The bundled CET-4/CET-6 vocabulary is adapted from [KyleBing/english-vocabulary](https://github.com/KyleBing/english-vocabulary) under the BSD 3-Clause License. The source contains 7,508 CET-4 rows and 5,651 CET-6 rows, including duplicate headwords; after deduplication there are 4544 distinct CET-4 headwords and 3998 distinct CET-6 headwords, with 1880 shared. Attribution and the complete license text are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
