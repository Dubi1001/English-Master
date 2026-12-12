# English Master

A complete AI-powered English learning platform with CET-4, CET-6, IELTS and TOEFL practice.

## Current milestone: Web MVP foundation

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
- Flutter Android starter client (mobile feature parity is not complete)

This is an MVP foundation, not yet a production-ready Duolingo replacement. The bundled vocabulary currently contains 37 curated starter entries across the five study tracks. This is still a small starter set, not a complete syllabus or official exam bank.

## Run locally

1. Copy `.env.example` to `.env`.
2. Set a strong unique `POSTGRES_PASSWORD` and `SECRET_KEY`.
3. Run `docker compose up --build` from the repository root.
4. Open `http://localhost:8000` for the learning interface or `http://localhost:8000/docs` for API testing.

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

## Android

The `mobile/` directory contains the Flutter scaffold. The next mobile milestone will add account login, vocabulary cards, quizzes and synchronized progress. Set `API_BASE_URL` to the reachable backend URL.

## Next development milestones

1. Expand vocabulary into a structured, tagged curriculum with licensed/original learning content
2. Expand quiz types with listening audio, reading passages and richer mistake review
3. Add daily plans, streaks, lesson progression and richer learning analytics
4. Build Flutter login and full learning flow
5. Add writing feedback, speaking practice, speech recognition and TTS
6. Production deployment, HTTPS, backups, monitoring and security review

## Content and licensing

Use original, public-domain, openly licensed or properly licensed learning material. Do not redistribute copyrighted test papers without permission. No project-wide license has been selected yet.
