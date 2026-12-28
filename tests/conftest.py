"""Shared test setup.

pytest loads this file before any test module, so the environment is in place
before ``config`` and ``app`` are first imported. Do not reload ``app`` in tests:
that creates a second SQLAlchemy instance that already-imported models don't use.
"""

import os
import tempfile

# Keep a reference so the directory lives until the test run ends.
_db_dir = tempfile.TemporaryDirectory(prefix="subscription-tracker-tests-")

os.environ.setdefault("SECRET_KEY", "test-secret-key")
# Always override DATABASE_URL: the tests drop all tables, so they must never
# run against a real database. File-backed SQLite keeps the pool settings valid.
os.environ["DATABASE_URL"] = f"sqlite:///{os.path.join(_db_dir.name, 'test.db')}"
