import json
from datetime import datetime, timedelta, timezone
from pathlib import Path
import httpx
from fastapi import Depends, FastAPI, HTTPException
from fastapi.responses import FileResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import text
from sqlalchemy.ext.asyncio import AsyncSession
from .config import settings
from .db import get_session, init_db
from .security import create_access_token, decode_access_token, hash_password, verify_password
DATA=Path(__file__).resolve().parents[1]/"data"
app=FastAPI(title="English Master API",version="0.2.0")
bearer=HTTPBearer(auto_error=False)
def load(name):
    with (DATA/name).open(encoding="utf-8") as f: return json.load(f)
@app.on_event("startup")
async def startup(): await init_db()
@app.get("/health")
async def health(): return {"status":"ok","service":"english-master-api","version":"0.2.0"}
@app.get("/api/v1/exams")
async def exams(): return load("exams.json")
@app.get("/api/v1/courses")
async def courses(exam:str|None=None):
    rows=load("courses.json")
    return [x for x in rows if not exam or exam.upper() in x.get("exam_tags",[])]

@app.get("/api/v1/lessons")
async def lessons(exam: str | None = None, skill: str | None = None, course_id: str | None = None):
    rows = load("lessons.json")
    if exam:
        rows = [item for item in rows if exam.upper() in item.get("exam_tags", [])]
    if skill:
        rows = [item for item in rows if item.get("skill") == skill.lower()]
    if course_id:
        rows = [item for item in rows if item.get("course_id") == course_id]
    return rows
@app.get("/api/v1/vocabulary")
async def vocabulary(exam:str|None=None,q:str|None=None,limit:int=50):
    rows=load("vocabulary.sample.json")
    if exam: rows=[x for x in rows if exam.upper() in x.get("exam_tags",[])]
    if q:
        term=q.casefold(); rows=[x for x in rows if term in x["word"].casefold() or term in x["meaning"].casefold()]
    return rows[:max(1,min(limit,200))]
class Register(BaseModel):
    email:EmailStr
    password:str=Field(min_length=8,max_length=128)
    display_name:str=Field(min_length=1,max_length=60)
class Login(BaseModel):
    email:EmailStr
    password:str=Field(min_length=1,max_length=128)
class Review(BaseModel): remembered:bool
class Tutor(BaseModel):
    prompt:str=Field(min_length=1,max_length=4000)
    level:str="B1"
async def me_user(cred:HTTPAuthorizationCredentials|None=Depends(bearer),db:AsyncSession=Depends(get_session)):
    if not cred: raise HTTPException(401,"Not authenticated")
    uid=decode_access_token(cred.credentials)
    if uid is None: raise HTTPException(401,"Invalid or expired token")
    r=await db.execute(text("SELECT id,email,display_name,created_at FROM users WHERE id=:id"),{"id":uid})
    user=r.mappings().first()
    if not user: raise HTTPException(401,"User no longer exists")
    return dict(user)
@app.post("/api/v1/auth/register",status_code=201)
async def register(p:Register,db:AsyncSession=Depends(get_session)):
    email=p.email.lower()
    r=await db.execute(text("SELECT id FROM users WHERE email=:e"),{"e":email})
    if r.first(): raise HTTPException(409,"Email already registered")
    r=await db.execute(text("INSERT INTO users(email,password_hash,display_name) VALUES(:e,:p,:n) RETURNING id,email,display_name"),
      {"e":email,"p":hash_password(p.password),"n":p.display_name.strip()})
    u=dict(r.mappings().one()); await db.commit()
    return {"access_token":create_access_token(u["id"]),"token_type":"bearer","user":u}
@app.post("/api/v1/auth/login")
async def login(p:Login,db:AsyncSession=Depends(get_session)):
    r=await db.execute(text("SELECT id,email,display_name,password_hash FROM users WHERE email=:e"),{"e":p.email.lower()})
    u=r.mappings().first()
    if not u or not verify_password(p.password,u["password_hash"]): raise HTTPException(401,"Incorrect email or password")
    return {"access_token":create_access_token(u["id"]),"token_type":"bearer","user":{"id":u["id"],"email":u["email"],"display_name":u["display_name"]}}
@app.get("/api/v1/me")
async def profile(u=Depends(me_user)): return u
@app.get("/api/v1/vocabulary/due")
async def due(exam:str|None=None,limit:int=30,u=Depends(me_user),db:AsyncSession=Depends(get_session)):
    words=load("vocabulary.sample.json")
    if exam: words=[w for w in words if exam.upper() in w.get("exam_tags",[])]
    byid={w["id"]:w for w in words}
    r=await db.execute(text("SELECT vocabulary_id,repetitions,interval_days,due_at FROM vocabulary_progress WHERE user_id=:u AND due_at<=NOW() ORDER BY due_at LIMIT :n"),{"u":u["id"],"n":max(1,min(limit,100))})
    return [{**byid[x["vocabulary_id"]],"repetitions":x["repetitions"],"interval_days":x["interval_days"],"due_at":x["due_at"]} for x in r.mappings() if x["vocabulary_id"] in byid]
@app.post("/api/v1/vocabulary/{vid}/review")
async def review(vid:str,p:Review,u=Depends(me_user),db:AsyncSession=Depends(get_session)):
    if vid not in {w["id"] for w in load("vocabulary.sample.json")}: raise HTTPException(404,"Vocabulary item not found")
    r=await db.execute(text("SELECT repetitions,interval_days,ease_factor FROM vocabulary_progress WHERE user_id=:u AND vocabulary_id=:v"),{"u":u["id"],"v":vid})
    old=r.mappings().first(); reps=old["repetitions"] if old else 0; interval=old["interval_days"] if old else 0; ease=old["ease_factor"] if old else 2.5
    if p.remembered:
        reps+=1; interval=1 if reps==1 else 3 if reps==2 else max(1,round(interval*ease)); ease=min(3.0,ease+0.05)
    else: reps=0; interval=1; ease=max(1.3,ease-0.2)
    due=datetime.now(timezone.utc)+timedelta(days=interval)
    await db.execute(text("""INSERT INTO vocabulary_progress(user_id,vocabulary_id,repetitions,interval_days,ease_factor,due_at,last_result,updated_at)
    VALUES(:u,:v,:r,:i,:e,:d,:ok,NOW()) ON CONFLICT(user_id,vocabulary_id) DO UPDATE SET repetitions=EXCLUDED.repetitions,interval_days=EXCLUDED.interval_days,ease_factor=EXCLUDED.ease_factor,due_at=EXCLUDED.due_at,last_result=EXCLUDED.last_result,updated_at=NOW()"""),
    {"u":u["id"],"v":vid,"r":reps,"i":interval,"e":ease,"d":due,"ok":p.remembered})
    await db.commit()
    return {"vocabulary_id":vid,"remembered":p.remembered,"repetitions":reps,"next_review_at":due}
@app.get("/api/v1/progress/summary")
async def summary(u=Depends(me_user),db:AsyncSession=Depends(get_session)):
    r=await db.execute(text("SELECT COUNT(*) AS tracked,COUNT(*) FILTER(WHERE due_at<=NOW()) AS due,COUNT(*) FILTER(WHERE last_result) AS remembered FROM vocabulary_progress WHERE user_id=:u"),{"u":u["id"]})
    x=r.mappings().one()
    return {"tracked_words":x["tracked"],"currently_due":x["due"],"last_reviews_remembered":x["remembered"]}
@app.post("/api/v1/ai/tutor")
async def tutor(p:Tutor, u=Depends(me_user)):
    try:
        async with httpx.AsyncClient(timeout=90) as client:
            r=await client.post(settings.ollama_base_url.rstrip("/")+"/api/generate",json={"model":settings.ollama_model,"prompt":f"You are a patient English tutor. Student level: {p.level}. Correct and explain clearly.\n{p.prompt}","stream":False})
            r.raise_for_status(); data=r.json()
        return {"provider":"ollama","model":settings.ollama_model,"answer":data.get("response","")}
    except (httpx.HTTPError,ValueError): raise HTTPException(503,"Local AI unavailable; check Ollama configuration.")

@app.get("/", include_in_schema=False)
async def web_home():
    return FileResponse(Path(__file__).resolve().parent.parent / "web" / "index.html")


class PracticeAnswer(BaseModel):
    vocabulary_id: str = Field(min_length=1, max_length=80)
    mode: str = Field(pattern="^(meaning_choice|spelling)$")
    answer: str = Field(min_length=1, max_length=200)

def normalize_answer(value: str) -> str:
    return " ".join(value.casefold().strip().split())

@app.get("/api/v1/practice/question")
async def practice_question(exam: str | None = None, mode: str = "meaning_choice", u=Depends(me_user)):
    if mode not in {"meaning_choice", "spelling"}:
        raise HTTPException(400, "Unsupported practice mode")
    rows = load("vocabulary.sample.json")
    if exam:
        rows = [w for w in rows if exam.upper() in w.get("exam_tags", [])]
    if not rows:
        raise HTTPException(404, "No vocabulary available for this exam")
    import secrets
    target = secrets.choice(rows)
    if mode == "meaning_choice":
        distractors = [w["meaning"] for w in rows if w["id"] != target["id"]]
        options = [target["meaning"]]
        while distractors and len(options) < min(4, len(rows)):
            choice = secrets.choice(distractors)
            distractors.remove(choice)
            if choice not in options:
                options.append(choice)
        secrets.SystemRandom().shuffle(options)
        return {
            "vocabulary_id": target["id"], "mode": mode,
            "prompt": f"请选择 “{target['word']}” 的正确释义",
            "word": target["word"], "phonetic": target.get("phonetic", ""),
            "options": options
        }
    return {
        "vocabulary_id": target["id"], "mode": mode,
        "prompt": f"根据中文释义拼写英文单词：{target['meaning']}",
        "meaning": target["meaning"]
    }

@app.post("/api/v1/practice/answer")
async def practice_answer(p: PracticeAnswer, u=Depends(me_user), db: AsyncSession = Depends(get_session)):
    target = next((w for w in load("vocabulary.sample.json") if w["id"] == p.vocabulary_id), None)
    if not target:
        raise HTTPException(404, "Vocabulary item not found")
    expected = target["meaning"] if p.mode == "meaning_choice" else target["word"]
    correct = normalize_answer(p.answer) == normalize_answer(expected)
    stored_answer = json.dumps({"mode": p.mode, "answer": p.answer}, ensure_ascii=False)
    await db.execute(text(
        "INSERT INTO practice_attempts(user_id,vocabulary_id,answer,is_correct) VALUES(:u,:v,:a,:c)"
    ), {"u": u["id"], "v": p.vocabulary_id, "a": stored_answer, "c": correct})
    await db.commit()
    return {
        "correct": correct,
        "correct_answer": expected,
        "word": target["word"],
        "meaning": target["meaning"],
        "example": target.get("example", ""),
        "explanation": f"{target['word']}：{target['meaning']}"
    }

@app.get("/api/v1/practice/mistakes")
async def practice_mistakes(limit: int = 50, u=Depends(me_user), db: AsyncSession = Depends(get_session)):
    result = await db.execute(text(
        """SELECT vocabulary_id, COUNT(*) AS wrong_count, MAX(created_at) AS last_wrong_at
        FROM practice_attempts
        WHERE user_id=:u AND is_correct=FALSE
        GROUP BY vocabulary_id ORDER BY last_wrong_at DESC LIMIT :n"""
    ), {"u": u["id"], "n": max(1, min(limit, 100))})
    by_id = {w["id"]: w for w in load("vocabulary.sample.json")}
    return [
        {**by_id[row["vocabulary_id"]], "wrong_count": row["wrong_count"], "last_wrong_at": row["last_wrong_at"]}
        for row in result.mappings() if row["vocabulary_id"] in by_id
    ]

@app.get("/api/v1/practice/summary")
async def practice_summary(u=Depends(me_user), db: AsyncSession = Depends(get_session)):
    result = await db.execute(text(
        """SELECT COUNT(*) AS total, COUNT(*) FILTER(WHERE is_correct) AS correct,
        COUNT(DISTINCT vocabulary_id) FILTER(WHERE is_correct=FALSE) AS distinct_mistakes
        FROM practice_attempts WHERE user_id=:u"""
    ), {"u": u["id"]})
    row = result.mappings().one()
    total = row["total"] or 0
    correct = row["correct"] or 0
    return {"total_attempts": total, "correct_attempts": correct,
            "accuracy": round(correct / total, 4) if total else 0,
            "words_with_mistakes": row["distinct_mistakes"] or 0}


class LearningGoal(BaseModel):
    daily_goal_minutes: int = Field(ge=5, le=240)


@app.get("/api/v1/learning/today")
async def learning_today(u=Depends(me_user), db: AsyncSession=Depends(get_session)):
    preference = await db.execute(text(
        "SELECT daily_goal_minutes FROM learning_preferences WHERE user_id=:u"
    ), {"u": u["id"]})
    pref = preference.mappings().first()
    goal = pref["daily_goal_minutes"] if pref else 20
    completed = await db.execute(text(
        "SELECT COUNT(*) AS total FROM lesson_completions WHERE user_id=:u AND completed_at::date=CURRENT_DATE"
    ), {"u": u["id"]})
    due = await db.execute(text(
        "SELECT COUNT(*) AS total FROM vocabulary_progress WHERE user_id=:u AND due_at<=NOW()"
    ), {"u": u["id"]})
    lesson_total = await db.execute(text(
        "SELECT COUNT(*) AS total FROM lesson_completions WHERE user_id=:u"
    ), {"u": u["id"]})
    completed_today = completed.mappings().one()["total"]
    due_words = due.mappings().one()["total"]
    lessons_done = lesson_total.mappings().one()["total"]
    tasks = []
    if due_words:
        tasks.append({"type": "vocabulary_review", "title": "复习到期词汇", "count": due_words, "estimated_minutes": min(10, max(3, due_words // 5))})
    tasks.append({"type": "lesson", "title": "完成一个课程课时", "count": 1, "estimated_minutes": 10})
    tasks.append({"type": "practice", "title": "完成专项练习", "count": 5, "estimated_minutes": 5})
    return {
        "date": datetime.now(timezone.utc).date().isoformat(),
        "daily_goal_minutes": goal,
        "completed_lessons_today": completed_today,
        "total_lessons_completed": lessons_done,
        "due_vocabulary_count": due_words,
        "tasks": tasks
    }


@app.put("/api/v1/learning/goal")
async def update_learning_goal(p: LearningGoal, u=Depends(me_user), db: AsyncSession=Depends(get_session)):
    await db.execute(text(
        """INSERT INTO learning_preferences(user_id,daily_goal_minutes,updated_at)
        VALUES(:u,:g,NOW()) ON CONFLICT(user_id) DO UPDATE
        SET daily_goal_minutes=EXCLUDED.daily_goal_minutes,updated_at=NOW()"""
    ), {"u": u["id"], "g": p.daily_goal_minutes})
    await db.commit()
    return {"daily_goal_minutes": p.daily_goal_minutes}


@app.post("/api/v1/lessons/{lesson_id}/complete")
async def complete_lesson(lesson_id: str, u=Depends(me_user), db: AsyncSession=Depends(get_session)):
    lesson = next((item for item in load("lessons.json") if item["id"] == lesson_id), None)
    if lesson is None:
        raise HTTPException(404, "Lesson not found")
    result = await db.execute(text(
        """INSERT INTO lesson_completions(user_id,lesson_id)
        VALUES(:u,:lesson) ON CONFLICT(user_id,lesson_id) DO NOTHING"""
    ), {"u": u["id"], "lesson": lesson_id})
    await db.commit()
    count = await db.execute(text(
        "SELECT COUNT(*) AS total FROM lesson_completions WHERE user_id=:u"
    ), {"u": u["id"]})
    return {"lesson_id": lesson_id, "completed": True, "total_lessons_completed": count.mappings().one()["total"]}


class LessonAnswer(BaseModel):
    question_index: int = Field(ge=0, le=50)
    answer: str = Field(min_length=1, max_length=4000)


@app.post("/api/v1/lessons/{lesson_id}/answer")
async def answer_lesson(lesson_id: str, p: LessonAnswer, u=Depends(me_user), db: AsyncSession=Depends(get_session)):
    lesson = next((item for item in load("lessons.json") if item["id"] == lesson_id), None)
    if lesson is None:
        raise HTTPException(404, "Lesson not found")
    questions = lesson.get("questions", [])
    if p.question_index >= len(questions):
        raise HTTPException(404, "Question not found")
    question = questions[p.question_index]
    expected = str(question.get("answer", "")).strip()
    if question.get("type") == "self_check":
        correct = normalize_answer(p.answer) == normalize_answer(expected)
    else:
        correct = normalize_answer(p.answer) == normalize_answer(expected)
    await db.execute(text(
        """INSERT INTO lesson_attempts(user_id,lesson_id,answer,is_correct)
        VALUES(:u,:lesson,:answer,:correct)"""
    ), {"u": u["id"], "lesson": lesson_id, "answer": p.answer, "correct": correct})
    await db.commit()
    return {
        "lesson_id": lesson_id,
        "question_index": p.question_index,
        "correct": correct,
        "correct_answer": expected,
        "explanation": question.get("explanation", ""),
        "completed": correct
    }


@app.get("/api/v1/lessons/progress/summary")
async def lesson_progress_summary(u=Depends(me_user), db: AsyncSession=Depends(get_session)):
    result = await db.execute(text(
        """SELECT COUNT(*) AS attempts,
        COUNT(*) FILTER(WHERE is_correct) AS correct,
        COUNT(DISTINCT lesson_id) AS attempted_lessons
        FROM lesson_attempts WHERE user_id=:u"""
    ), {"u": u["id"]})
    row = result.mappings().one()
    return {"attempts": row["attempts"], "correct": row["correct"],
            "attempted_lessons": row["attempted_lessons"]}
