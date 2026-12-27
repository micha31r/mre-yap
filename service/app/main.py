import logging

from fastapi import FastAPI
from fastapi.exceptions import RequestValidationError
from mre_auth.errors import report_bad_input
from mre_auth.routes import router as auth_router

from app.routes import account_settings, app_events, transcription


# It logs the address of every request, and Deepgram's holds the names and terms.
logging.getLogger("httpx").setLevel(logging.WARNING)

app = FastAPI(title="Transcription")

app.exception_handler(RequestValidationError)(report_bad_input)

app.include_router(auth_router)
app.include_router(transcription.router)
app.include_router(account_settings.router)
app.include_router(app_events.router)
