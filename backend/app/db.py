from collections.abc import AsyncGenerator
from sqlalchemy.ext.asyncio import AsyncSession, async_sessionmaker, create_async_engine
from sqlalchemy import text
from .config import settings
engine = create_async_engine(settings.database_url, pool_pre_ping=True)
SessionLocal = async_sessionmaker(engine, expire_on_commit=False, class_=AsyncSession)
async def get_session() -> AsyncGenerator[AsyncSession, None]:
    async with SessionLocal() as session:
        yield session
async def init_db():
    statements = [
      """CREATE TABLE IF NOT EXISTS users (id BIGSERIAL PRIMARY KEY, email TEXT UNIQUE NOT NULL, password_hash TEXT NOT NULL, display_name TEXT NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW())""",
      """CREATE TABLE IF NOT EXISTS vocabulary_progress (id BIGSERIAL PRIMARY KEY, user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE, vocabulary_id TEXT NOT NULL, repetitions INTEGER NOT NULL DEFAULT 0, interval_days INTEGER NOT NULL DEFAULT 0, ease_factor REAL NOT NULL DEFAULT 2.5, due_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), last_result BOOLEAN, updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), UNIQUE(user_id, vocabulary_id))""",
      """CREATE TABLE IF NOT EXISTS practice_attempts (id BIGSERIAL PRIMARY KEY, user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE, vocabulary_id TEXT NOT NULL, answer TEXT NOT NULL, is_correct BOOLEAN NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW())""",
      """CREATE TABLE IF NOT EXISTS lesson_completions (id BIGSERIAL PRIMARY KEY, user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE, lesson_id TEXT NOT NULL, completed_at TIMESTAMPTZ NOT NULL DEFAULT NOW(), UNIQUE(user_id, lesson_id))""",
      """CREATE TABLE IF NOT EXISTS lesson_attempts (id BIGSERIAL PRIMARY KEY, user_id BIGINT NOT NULL REFERENCES users(id) ON DELETE CASCADE, lesson_id TEXT NOT NULL, answer TEXT NOT NULL, is_correct BOOLEAN NOT NULL, created_at TIMESTAMPTZ NOT NULL DEFAULT NOW())""",
      "CREATE INDEX IF NOT EXISTS ix_lesson_attempts_user_recent ON lesson_attempts(user_id, created_at DESC)",
      """CREATE TABLE IF NOT EXISTS learning_preferences (user_id BIGINT PRIMARY KEY REFERENCES users(id) ON DELETE CASCADE, daily_goal_minutes INTEGER NOT NULL DEFAULT 20 CHECK (daily_goal_minutes BETWEEN 5 AND 240), updated_at TIMESTAMPTZ NOT NULL DEFAULT NOW())""",
      "CREATE INDEX IF NOT EXISTS ix_lesson_completions_user_date ON lesson_completions(user_id, completed_at DESC)",
      "CREATE INDEX IF NOT EXISTS ix_vocab_due ON vocabulary_progress(user_id, due_at)",
      "CREATE INDEX IF NOT EXISTS ix_attempts_user_recent ON practice_attempts(user_id, created_at DESC)",
      "CREATE INDEX IF NOT EXISTS ix_attempts_user_mistakes ON practice_attempts(user_id, is_correct, created_at DESC)"
    ]
    async with engine.begin() as conn:
        for sql in statements: await conn.execute(text(sql))
