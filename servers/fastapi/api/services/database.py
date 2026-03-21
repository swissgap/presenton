from contextlib import contextmanager
import os
from sqlalchemy import create_engine
from sqlmodel import Session


def _get_database_url() -> str:
    """Get database URL from environment. Supports PostgreSQL and SQLite."""
    database_url = os.getenv("DATABASE_URL")
    if database_url:
        return database_url
    # Fallback to SQLite for local development
    return "sqlite:///" + os.path.join(
        os.getenv("APP_DATA_DIRECTORY", "/app/user_data"), "fastapi.db"
    )


def _create_engine():
    url = _get_database_url()
    if url.startswith("sqlite"):
        return create_engine(url, connect_args={"check_same_thread": False})
    return create_engine(url, pool_pre_ping=True)


sql_engine = _create_engine()


@contextmanager
def get_sql_session():
    session = Session(sql_engine)
    try:
        yield session
    finally:
        session.close()
