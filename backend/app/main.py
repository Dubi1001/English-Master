import json
from pathlib import Path
import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from .config import settings

DATA_DIR = Path(__file__).resolve().parents[1] / "data"
app = FastAPI(title="English Master API", version="0.1.0",
              description="Learning API foundation for general English, CET-4/6, IELTS and TOEFL.")

def load_json(name: str):
    with (DATA_DIR / name).open(encoding="utf-8") as f:
        return json.load(f)

@app.get("/health")
async def health():
    return {"status": "ok", "service": "english-master-api"}

@app.get("/api/v1/exams")
async def exams():
    return load_json("exams.json")

@app.get("/api/v1/courses")
async def courses(exam: str | None = None):
    data = load_json("courses.json")
    if exam:
        data = [item for item in data if exam.upper() in item.get("exam_tags", [])]
    return data

@app.get("/api/v1/vocabulary")
async def vocabulary(exam: str | None = None, q: str | None = None, limit: int = 50):
    items = load_json("vocabulary.sample.json")
    if exam:
        items = [item for item in items if exam.upper() in item.get("exam_tags", [])]
    if q:
        needle = q.casefold()
        items = [item for item in items if needle in item["word"].casefold() or needle in item["meaning"].casefold()]
    return items[:max(1, min(limit, 200))]

class TutorRequest(BaseModel):
    prompt: str = Field(min_length=1, max_length=4000)
    level: str = "B1"

@app.post("/api/v1/ai/tutor")
async def tutor(request: TutorRequest):
    url = settings.ollama_base_url.rstrip("/") + "/api/generate"
    payload = {
        "model": settings.ollama_model,
        "prompt": f"You are a patient English tutor. Student level: {request.level}. Explain clearly and correct mistakes.\n\n{request.prompt}",
        "stream": False,
    }
    try:
        async with httpx.AsyncClient(timeout=90) as client:
            response = await client.post(url, json=payload)
            response.raise_for_status()
            data = response.json()
        return {"provider": "ollama", "model": settings.ollama_model, "answer": data.get("response", "")}
    except (httpx.HTTPError, ValueError):
        raise HTTPException(status_code=503, detail="Local AI is unavailable. Start Ollama and check OLLAMA_BASE_URL / OLLAMA_MODEL.")
