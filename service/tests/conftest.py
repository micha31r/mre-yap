import httpx, json, os, psycopg, pytest
from importlib.resources import files
from pathlib import Path
from types import SimpleNamespace

from anthropic.resources.messages import Messages
from deepgram.core.unchecked_base_model import construct_type
from deepgram.listen.v1.media.client import MediaClient
from deepgram.types import ListenV1Response
from fastapi.testclient import TestClient
from mre_auth import accounts
from mre_auth.database import connect_to_database
from psycopg.conninfo import make_conninfo

from app.main import app
from app.services import metrics


SERVICE_FOLDER = Path(__file__).parent.parent
AUTH_TABLES = sorted(files("mre_auth.tables").iterdir(), key=lambda file: file.name)
SERVICE_TABLES = sorted((SERVICE_FOLDER / "database").iterdir())


class TranscriptionClient:
    def __init__(self):
        self.http = TestClient(app)

    def send(self, method, path, key=None, **options):
        headers = {}

        if key is not None:
            headers["Authorization"] = f"Bearer {key}"

        return self.http.request(method, path, headers=headers, **options)

    def log_in_as_new_account(self, email):
        with connect_to_database() as connection:
            account_id = accounts.sign_up(connection, email, "a long password")
            return accounts.create_session(connection, account_id)

    def transcribe(self, session_token, vocabulary=()):
        files = {"audio": b"recording"}
        form = {"vocabulary": list(vocabulary)}
        return self.send("POST", "/v1/transcribe", session_token, files=files, data=form)

    def make_admin(self, email):
        """
        Mark the account as an admin, the way a developer does in the database.
        """

        with psycopg.connect(os.environ["DATABASE_URL"], autocommit=True) as connection:
            connection.execute("UPDATE accounts SET is_admin = true WHERE email = %s", [email])

    def correct(self, session_token, transcripts, context=None):
        body = {
            "transcripts": transcripts,
            "context": context or {},
        }
        return self.send("POST", "/v1/correct", session_token, json=body)


class FakeDeepgram:
    """
    Stands in for Deepgram. It remembers the requests, and returns the transcript
    or raises the error.
    """

    def __init__(self):
        self.transcript = "um let's meet Jon at three"
        self.language = "en"
        self.seconds = 30.0
        self.error = None
        self.requests = []

    def transcribe_file(self, **request):
        self.requests.append(request)

        if self.error is not None:
            raise self.error

        alternative = {"transcript": self.transcript, "languages": [self.language]}
        response = {
            "metadata": {"duration": self.seconds},
            "results": {"channels": [{"alternatives": [alternative]}]},
        }
        return construct_type(type_=ListenV1Response, object_=response)


class FakeLLM:
    """
    Stands in for the Anthropic API. It remembers the last request, and returns the
    text or raises the error.
    """

    def __init__(self):
        self.text = "Let's meet John at three."
        self.stop_reason = "end_turn"
        self.error = None
        self.request = None

    def create(self, **request):
        self.request = request

        if self.error is not None:
            raise self.error

        blocks = [
            SimpleNamespace(type="thinking", thinking=""),
            SimpleNamespace(type="text", text=json.dumps({"text": self.text})),
        ]
        usage = SimpleNamespace(input_tokens=900, output_tokens=40)
        return SimpleNamespace(stop_reason=self.stop_reason, content=blocks, usage=usage)


@pytest.fixture
def client(monkeypatch):
    """
    Create empty tables in their own Postgres schema, so that the tests leave
    any other tables in the database alone.
    """
    monkeypatch.delenv("DAILY_AUDIO_MINUTES", raising=False)
    monkeypatch.delenv("DAILY_CORRECTION_CHARACTERS", raising=False)
    monkeypatch.delenv("TELEMETRY_URL", raising=False)
    monkeypatch.delenv("TELEMETRY_SERVICE_KEY", raising=False)

    database_url = make_conninfo(
        os.environ["TEST_DATABASE_URL"],
        options="-c search_path=transcription_test",
    )
    monkeypatch.setenv("DATABASE_URL", database_url)

    with psycopg.connect(database_url, autocommit=True) as connection:
        connection.execute("DROP SCHEMA IF EXISTS transcription_test CASCADE")
        connection.execute("CREATE SCHEMA transcription_test")

        for file in [*AUTH_TABLES, *SERVICE_TABLES]:
            connection.execute(file.read_bytes())

        yield TranscriptionClient()
        connection.execute("DROP SCHEMA transcription_test CASCADE")


@pytest.fixture
def session_token(client):
    return client.log_in_as_new_account("jason@example.com")


@pytest.fixture
def deepgram(monkeypatch):
    fake = FakeDeepgram()
    monkeypatch.setenv("DEEPGRAM_API_KEY", "deepgram key")
    monkeypatch.setattr(MediaClient, "transcribe_file", fake.transcribe_file)
    return fake


@pytest.fixture
def llm(monkeypatch):
    fake = FakeLLM()
    monkeypatch.setenv("ANTHROPIC_API_KEY", "anthropic key")
    monkeypatch.delenv("LLM_MODEL", raising=False)
    monkeypatch.delenv("LLM_EFFORT", raising=False)
    monkeypatch.setattr(Messages, "create", fake.create)
    return fake


@pytest.fixture
def telemetry(monkeypatch):
    """
    Stand in for the telemetry service, and return the list of what it receives.
    """
    received = []

    def receive(url, json, headers, timeout):
        received.extend((url, headers, item) for item in json["items"])
        return httpx.Response(201, request=httpx.Request("POST", url))

    monkeypatch.setattr(metrics.httpx, "post", receive)
    monkeypatch.setenv("TELEMETRY_URL", "https://telemetry.example.com/")
    monkeypatch.setenv("TELEMETRY_SERVICE_KEY", "telemetry key")
    return received
