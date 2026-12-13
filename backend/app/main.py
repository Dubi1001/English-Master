import json
import random
from pathlib import Path
import httpx
from fastapi import FastAPI, HTTPException
from pydantic import BaseModel, Field
from .config import settings

DATA_DIR = Path(__file__).resolve().parents[1] / "data"
app = FastAPI(title="English Master API", version="0.2.0",
              description="English learning API with local AI conversation.")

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
async def vocabulary(exam: str | None = None, q: str | None = None, limit: int = 50, shuffle: bool = False):
    items = load_json("cet_vocabulary.json")
    if exam:
        items = [item for item in items if exam.upper() in item.get("exam_tags", [])]
    if q:
        needle = q.casefold()
        items = [item for item in items if needle in item["word"].casefold() or needle in item["meaning"].casefold()]
    if shuffle:
        random.SystemRandom().shuffle(items)
    return items[:max(1, min(limit, 200))]

class TutorRequest(BaseModel):
    prompt: str = Field(min_length=1, max_length=4000)
    level: str = "B1"

class VocabularyContextRequest(BaseModel):
    word: str = Field(min_length=1, max_length=100)
    meaning: str = Field(min_length=1, max_length=300)
    level: str = Field(default="B1", max_length=10)


@app.post("/api/v1/ai/vocabulary-context")
async def vocabulary_context(request: VocabularyContextRequest):
    prompt = (
        "Create one original, natural English learning example sentence for the target vocabulary. "
        "The sentence must use the exact target word form, make its supplied meaning clear from context, "
        "and be appropriate for a Chinese university student at CEFR level " + request.level + ". "
        "Do not quote a textbook, exam paper, website, or existing example. "
        "Return JSON only with exactly two string fields: sentence and translation. "
        "The translation must be natural simplified Chinese. "
        f"Target word: {request.word}\\nTarget meaning: {request.meaning}"
    )
    url = settings.ollama_base_url.rstrip("/") + "/api/generate"
    try:
        async with httpx.AsyncClient(timeout=120) as client:
            response = await client.post(url, json={
                "model": settings.ollama_model,
                "prompt": prompt,
                "format": "json",
                "stream": False,
            })
            response.raise_for_status()
            data = response.json()
        generated = json.loads(data.get("response", "{}"))
        sentence = str(generated.get("sentence", "")).strip()
        translation = str(generated.get("translation", "")).strip()
        if (not sentence or not translation or
                request.word.casefold() not in sentence.casefold()):
            raise ValueError("Generated context did not meet the requested format.")
        return {
            "provider": "ollama",
            "word": request.word,
            "sentence": sentence,
            "translation": translation,
        }
    except (httpx.HTTPError, ValueError, TypeError, json.JSONDecodeError):
        raise HTTPException(
            status_code=503,
            detail="本地 AI 暂时无法生成语境例句，请检查 Ollama 和模型配置后重试。",
        )

@app.post("/api/v1/ai/tutor")
async def tutor(request: TutorRequest):
    prompt = f"You are a patient English tutor. Student level: {request.level}. Explain clearly and correct mistakes.\\n\\n{request.prompt}"
    return await _ollama_generate(prompt)

class ChatMessage(BaseModel):
    role: str = Field(pattern="^(user|assistant)$")
    content: str = Field(min_length=1, max_length=4000)

class ChatRequest(BaseModel):
    messages: list[ChatMessage] = Field(min_length=1, max_length=30)
    level: str = "B1"

async def _ollama_generate(prompt: str):
    url = settings.ollama_base_url.rstrip("/") + "/api/generate"
    try:
        async with httpx.AsyncClient(timeout=120) as client:
            response = await client.post(url, json={
                "model": settings.ollama_model, "prompt": prompt, "stream": False
            })
            response.raise_for_status()
            data = response.json()
        return {"provider": "ollama", "model": settings.ollama_model,
                "answer": data.get("response", "")}
    except (httpx.HTTPError, ValueError):
        raise HTTPException(status_code=503, detail="Local AI is unavailable. Start Ollama and check OLLAMA_BASE_URL / OLLAMA_MODEL.")

@app.post("/api/v1/ai/chat")
async def chat(request: ChatRequest):
    system = (
        "You are a warm, encouraging British-English conversation partner and "
        "patient English tutor. Use natural, clear British English (modern standard "
        "southern British pronunciation is the target for spoken output, but do not "
        "claim to be any fictional character or imitate an actor). "
        f"The learner's level is {request.level}. Keep replies concise and friendly. "
        "When the learner makes an English mistake, first respond naturally, then "
        "give a gentle correction and a short explanation. If they write Chinese, "
        "you may explain in Chinese while encouraging them to practise English."
    )
    messages = [{"role": "system", "content": system}]
    messages.extend([m.model_dump() for m in request.messages])
    url = settings.ollama_base_url.rstrip("/") + "/api/chat"
    try:
        async with httpx.AsyncClient(timeout=120) as client:
            response = await client.post(url, json={
                "model": settings.ollama_model,
                "messages": messages,
                "stream": False,
            })
            response.raise_for_status()
            data = response.json()
        answer = data.get("message", {}).get("content", "")
        return {"provider": "ollama", "model": settings.ollama_model, "answer": answer}
    except (httpx.HTTPError, ValueError):
        raise HTTPException(status_code=503, detail="本地 AI 暂时不可用，请启动 Ollama 并检查模型配置。")
