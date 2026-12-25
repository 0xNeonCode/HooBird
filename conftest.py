# SPDX-License-Identifier: AGPL-3.0-or-later
# Copyright 2026. Legal name of the copyright holder is not recorded in this repository.
"""Hold the local stack lock for the whole pytest session."""

from __future__ import annotations

import fcntl
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parent
STACK_LOCK = ROOT / "runtime" / "hoobird-stack.lock"


@pytest.fixture(scope="session", autouse=True)
def exclusive_local_stack():
    """Keep pytest and the Dart recovery test off the same stack at once."""
    STACK_LOCK.parent.mkdir(parents=True, exist_ok=True)
    handle = STACK_LOCK.open("a+")
    fcntl.flock(handle.fileno(), fcntl.LOCK_EX)
    try:
        yield
    finally:
        fcntl.flock(handle.fileno(), fcntl.LOCK_UN)
        handle.close()
