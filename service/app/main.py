import logging

from fastapi import FastAPI
from fastapi.exceptions import RequestValidationError
from mre_auth.accounts import set_account_listener
from mre_auth.errors import report_bad_input
from mre_auth.routes import router as auth_router

from app.routes import account_settings, app_events, transcription
from app.services.metrics import record_metric


# It logs the address of every request, and Deepgram's holds the names and terms.
logging.getLogger("httpx").setLevel(logging.WARNING)

# Counts everybody, without saying who.
set_account_listener(lambda event: record_metric(event, tags={}))

app = FastAPI(title="Transcription")

app.exception_handler(RequestValidationError)(report_bad_input)

app.include_router(auth_router)
app.include_router(transcription.router)
app.include_router(account_settings.router)
app.include_router(app_events.router)
