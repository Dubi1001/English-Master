import asyncio
import uuid

from httpx import ASGITransport, AsyncClient

from app.db import engine, init_db
from app.main import app


def test_auth_vocabulary_practice_review_end_to_end():
    async def scenario():
        await init_db()
        async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
            email = f"ci-{uuid.uuid4().hex[:12]}@example.com"
            registration = await client.post("/api/v1/auth/register", json={
                "email": email, "password": "SecureTest123!", "display_name": "CI Learner"
            })
            assert registration.status_code == 201, registration.text
            token = registration.json()["access_token"]
            headers = {"Authorization": f"Bearer {token}"}

            login = await client.post("/api/v1/auth/login", json={
                "email": email, "password": "SecureTest123!"
            })
            assert login.status_code == 200, login.text
            login_token = login.json()["access_token"]
            assert login_token
            bad_login = await client.post("/api/v1/auth/login", json={
                "email": email, "password": "WrongPassword123!"
            })
            assert bad_login.status_code == 401

            profile = await client.get("/api/v1/me", headers=headers)
            assert profile.status_code == 200
            assert profile.json()["email"] == email

            login_headers = {"Authorization": f"Bearer {login_token}"}
            login_profile = await client.get("/api/v1/me", headers=login_headers)
            assert login_profile.status_code == 200
            unauthenticated_tutor = await client.post("/api/v1/ai/tutor", json={
                "prompt": "Explain the present perfect tense", "level": "B1"
            })
            assert unauthenticated_tutor.status_code == 401

            exams = await client.get("/api/v1/exams")
            assert exams.status_code == 200 and len(exams.json()) >= 4

            courses = await client.get("/api/v1/courses?exam=IELTS")
            assert courses.status_code == 200
            assert any(item["id"] == "ielts-writing-speaking" for item in courses.json())
            lessons = await client.get("/api/v1/lessons?exam=IELTS")
            assert lessons.status_code == 200
            assert any(item["id"] == "l007" for item in lessons.json())
            toefl_lessons = await client.get("/api/v1/lessons?exam=TOEFL")
            assert toefl_lessons.status_code == 200
            assert any(item["id"] == "l018" for item in toefl_lessons.json())
            all_lessons = await client.get("/api/v1/lessons")
            assert all_lessons.status_code == 200 and len(all_lessons.json()) >= 18
            reading_lessons = await client.get("/api/v1/lessons?skill=reading")
            assert reading_lessons.status_code == 200
            assert all(item["skill"] == "reading" for item in reading_lessons.json())

            today = await client.get("/api/v1/learning/today", headers=headers)
            assert today.status_code == 200
            assert today.json()["daily_goal_minutes"] == 20
            goal = await client.put("/api/v1/learning/goal", headers=headers, json={"daily_goal_minutes": 30})
            assert goal.status_code == 200 and goal.json()["daily_goal_minutes"] == 30
            invalid_goal = await client.put("/api/v1/learning/goal", headers=headers, json={"daily_goal_minutes": 3})
            assert invalid_goal.status_code == 422
            completed_lesson = await client.post("/api/v1/lessons/l001/complete", headers=headers)
            assert completed_lesson.status_code == 200
            assert completed_lesson.json()["total_lessons_completed"] == 1
            repeated_lesson = await client.post("/api/v1/lessons/l001/complete", headers=headers)
            assert repeated_lesson.status_code == 200
            assert repeated_lesson.json()["total_lessons_completed"] == 1
            today_after = await client.get("/api/v1/learning/today", headers=headers)
            assert today_after.status_code == 200
            assert today_after.json()["daily_goal_minutes"] == 30
            assert today_after.json()["completed_lessons_today"] == 1
            missing_lesson = await client.post("/api/v1/lessons/not-a-real-lesson/complete", headers=headers)
            assert missing_lesson.status_code == 404

            lesson_answer = await client.post("/api/v1/lessons/l001/answer", headers=headers,
                                               json={"question_index": 0, "answer": "He has finished his homework."})
            assert lesson_answer.status_code == 200 and lesson_answer.json()["correct"] is True
            lesson_wrong = await client.post("/api/v1/lessons/l001/answer", headers=headers,
                                              json={"question_index": 0, "answer": "He have finished his homework."})
            assert lesson_wrong.status_code == 200 and lesson_wrong.json()["correct"] is False
            lesson_stats = await client.get("/api/v1/lessons/progress/summary", headers=headers)
            assert lesson_stats.status_code == 200
            assert lesson_stats.json()["attempts"] == 2
            assert lesson_stats.json()["correct"] == 1
            words_response = await client.get("/api/v1/vocabulary?limit=100")
            assert words_response.status_code == 200
            words = words_response.json()
            assert len(words) >= 30
            target = words[0]

            question = await client.get("/api/v1/practice/question?mode=meaning_choice", headers=headers)
            assert question.status_code == 200
            q = question.json()
            q_word = next(w for w in words if w["id"] == q["vocabulary_id"])
            assert q_word["meaning"] in q["options"]
            correct = await client.post("/api/v1/practice/answer", headers=headers, json={
                "vocabulary_id": q["vocabulary_id"], "mode": "meaning_choice", "answer": q_word["meaning"]
            })
            assert correct.status_code == 200 and correct.json()["correct"] is True

            spelling_q = await client.get("/api/v1/practice/question?mode=spelling", headers=headers)
            assert spelling_q.status_code == 200
            sq = spelling_q.json()
            spelling_word = next(w for w in words if w["id"] == sq["vocabulary_id"])
            spelling = await client.post("/api/v1/practice/answer", headers=headers, json={
                "vocabulary_id": sq["vocabulary_id"], "mode": "spelling", "answer": spelling_word["word"]
            })
            assert spelling.status_code == 200 and spelling.json()["correct"] is True

            wrong = await client.post("/api/v1/practice/answer", headers=headers, json={
                "vocabulary_id": target["id"], "mode": "spelling", "answer": "definitely-not-the-word"
            })
            assert wrong.status_code == 200 and wrong.json()["correct"] is False
            mistakes = await client.get("/api/v1/practice/mistakes", headers=headers)
            assert mistakes.status_code == 200
            assert any(item["id"] == target["id"] for item in mistakes.json())

            practice_summary = await client.get("/api/v1/practice/summary", headers=headers)
            assert practice_summary.status_code == 200
            assert practice_summary.json()["total_attempts"] == 3
            assert practice_summary.json()["correct_attempts"] == 2

            reviewed = await client.post(f"/api/v1/vocabulary/{target['id']}/review",
                                          headers=headers, json={"remembered": True})
            assert reviewed.status_code == 200
            progress = await client.get("/api/v1/progress/summary", headers=headers)
            assert progress.status_code == 200
            assert progress.json()["tracked_words"] == 1

            invalid = await client.get("/api/v1/me", headers={"Authorization": "Bearer invalid"})
            assert invalid.status_code == 401
        await engine.dispose()

    asyncio.run(scenario())
