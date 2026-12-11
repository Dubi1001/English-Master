# English Master

A complete AI-powered English learning platform with CET-4, CET-6, IELTS and TOEFL practice.

## Project status

This repository starts with a runnable MVP foundation. It is not yet a production-ready Duolingo replacement.

## Features in this starter

- FastAPI backend with health, course, exam and vocabulary endpoints
- PostgreSQL and Redis services through Docker Compose
- Exam tracks: CET-4, CET-6, IELTS and TOEFL
- Sample vocabulary and course data (demonstration content, not a complete or official exam bank)
- Optional Ollama-compatible local AI tutor endpoint
- Flutter Android starter client

## Quick start (API + database)

1. Copy `.env.example` to `.env` and adjust credentials.
2. Run `docker compose up --build`.
3. Open `http://localhost:8000/health` or `http://localhost:8000/docs`.

## Local AI

Install Ollama separately and pull a model suitable for your hardware, then set `OLLAMA_BASE_URL` and `OLLAMA_MODEL` in `.env`. The tutor endpoint returns a clear unavailable response if Ollama is not running.

## Android

Open the `mobile/` directory with Flutter tooling. Set `API_BASE_URL` to the reachable backend URL before building an APK. The starter is a scaffold, not a complete mobile learning experience.

## Planned roadmap

1. Authentication, user profiles and synchronized progress
2. Spaced repetition, exercise engine, mistakes notebook and course authoring
3. CET-4/CET-6/IELTS/TOEFL skill modules and mock tests
4. AI writing feedback, speaking practice, speech recognition and TTS
5. Flutter client parity, deployment, backups and security hardening

## Content and licensing

Sample content is illustrative. Use original, public-domain, openly licensed or properly licensed material for exam preparation; do not redistribute copyrighted test papers without permission.

## License

No project-wide license has been selected yet. Do not assume this repository is open-source licensed until a license is added.
