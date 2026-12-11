# English Master

A complete AI-powered English learning platform with CET-4, CET-6, IELTS and TOEFL practice.

## Current milestone: Phase 2 foundation

- FastAPI backend with Docker Compose
- Email/password registration and login with signed bearer tokens
- Passwords stored with PBKDF2-HMAC-SHA256 (never plaintext)
- Authenticated profile, vocabulary review scheduling and progress summary
- Optional local Ollama tutor endpoint
- Flutter Android starter client

This is an actively developed MVP foundation, not a production-ready Duolingo replacement. Sample vocabulary is small demonstration content, not an official exam bank.

## Run locally

1. Copy `.env.example` to `.env`.
2. Change `POSTGRES_PASSWORD` and `SECRET_KEY` before exposing the service.
3. Run `docker compose up --build`.
4. Visit `http://localhost:8000/docs` and `http://localhost:8000/health`.

The API initializes its tables at startup. PostgreSQL data persists in a Docker volume.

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
- `POST /api/v1/ai/tutor`

Test requests through the interactive OpenAPI page at `/docs`. Register or log in, then authorize with the returned token.

## Local AI

Install Ollama on the host, pull a suitable model, and configure `OLLAMA_BASE_URL` and `OLLAMA_MODEL`. The tutor endpoint returns HTTP 503 when Ollama is unavailable. Core learning APIs do not require a paid AI service.

## Android

The `mobile/` directory contains a Flutter scaffold. The next mobile milestone will add login, vocabulary cards, quizzes and synchronized progress. Set `API_BASE_URL` to the reachable backend URL.

## Roadmap

1. Responsive web learning interface
2. Flutter login, vocabulary practice and progress sync
3. Larger licensed vocabulary corpus, exercise engine and mistake notebook
4. CET-4/CET-6/IELTS/TOEFL skill modules and mock exams
5. Writing feedback, speaking practice, speech recognition and TTS
6. Production deployment, HTTPS, backups and security review

## Content and licensing

Use original, public-domain, openly licensed or properly licensed learning material. Do not redistribute copyrighted test papers without permission. No project-wide license has been selected yet.
