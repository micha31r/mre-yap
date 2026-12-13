from fastapi import FastAPI
from fastapi.exceptions import RequestValidationError
from shared_library import account_routes
from shared_library.bad_input import report_bad_input

from app.routes import service_keys, transcription


app = FastAPI(title="Transcription")

app.exception_handler(RequestValidationError)(report_bad_input)

app.include_router(account_routes.router)
app.include_router(service_keys.router)
app.include_router(transcription.router)
