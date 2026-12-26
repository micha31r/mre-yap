import httpx, json, pytest
from anthropic import APIConnectionError, APITimeoutError
from anthropic.resources.messages import Messages
from deepgram.core.api_error import ApiError
from deepgram.errors import BadRequestError
from httpx2 import Request

from app.services import metrics, usage
from app.services.correct_transcripts import BUILT_IN_INSTRUCTIONS
from app.services.instructions import BUNDLED_INSTRUCTIONS


def read_corrected_characters(client, session_token):
    return client.send("GET", "/v1/usage", session_token).json()["corrected_characters"]


def read_llm_input(llm):
    return json.loads(llm.request["messages"][0]["content"])


def test_audio_is_transcribed_with_the_vocabulary(client, session_token, deepgram):
    response = client.transcribe(session_token, ["John", "Nguyễn"])

    assert response.status_code == 200
    assert response.json() == {"transcript": "um let's meet Jon at three"}
    assert deepgram.request["request"] == b"recording"
    assert deepgram.request["keyterm"] == ["John", "Nguyễn"]
    assert deepgram.request["mip_opt_out"] is True


def test_transcripts_are_corrected_together_with_the_context(client, session_token, llm):
    transcripts = [
        "um let's meet Jon",
        "",
        "meet Jon at three",
    ]
    context = {
        "app": "Gmail",
        "text_before_cursor": "Hi Sam,",
        "selected_text": "See you then.",
        "text_after_cursor": "Best, Jason",
        "screen_text": "John: are you free on Friday? 明日",
        "vocabulary": ["John"],
        "knowledge": "John runs the Friday meetings.",
    }
    response = client.correct(session_token, transcripts, context)

    assert response.status_code == 200
    assert response.json() == {"text": "Let's meet John at three."}

    expected_input = {
        "context": context,
        "transcripts": ["um let's meet Jon", "meet Jon at three"],
    }
    assert read_llm_input(llm) == expected_input


def test_model_and_effort_come_from_the_settings(client, session_token, llm, monkeypatch):
    client.correct(session_token, ["hello"])
    assert llm.request["model"] == "claude-haiku-5-5"
    assert llm.request["output_config"]["effort"] == "medium"

    monkeypatch.setenv("LLM_MODEL", "another-model")
    monkeypatch.setenv("LLM_EFFORT", "low")
    client.correct(session_token, ["hello"])
    assert llm.request["model"] == "another-model"
    assert llm.request["output_config"]["effort"] == "low"


def test_the_reply_is_limited_by_the_length_of_the_transcripts(client, session_token, llm):
    client.correct(session_token, ["x" * 500, "x" * 500])
    assert llm.request["max_tokens"] == 10_000

    client.correct(session_token, ["x" * 50_000])
    assert llm.request["max_tokens"] == 32_000


def test_only_a_correction_that_cost_nothing_is_refunded(client, session_token, llm):
    request = Request("POST", "https://example.com")
    llm.error = APIConnectionError(request=request)
    assert client.correct(session_token, ["hello"]).status_code == 502
    assert read_corrected_characters(client, session_token) == 0

    llm.error = APITimeoutError(request=request)
    assert client.correct(session_token, ["hello"]).status_code == 422
    after_timeout = read_corrected_characters(client, session_token)
    assert after_timeout > 0

    llm.error = None
    llm.stop_reason = "max_tokens"
    assert client.correct(session_token, ["hello"]).status_code == 422
    assert read_corrected_characters(client, session_token) == 2 * after_timeout


def test_a_refund_after_midnight_goes_to_the_day_before(client, session_token, llm, monkeypatch):
    today = usage.TODAY

    def fail_after_midnight(self, **request):
        monkeypatch.setattr(usage, "TODAY", f"({today} + 1)")
        raise APIConnectionError(request=Request("POST", "https://example.com"))

    monkeypatch.setattr(Messages, "create", fail_after_midnight)
    assert client.correct(session_token, ["hello"]).status_code == 502
    assert read_corrected_characters(client, session_token) == 0

    monkeypatch.setattr(usage, "TODAY", today)
    assert read_corrected_characters(client, session_token) == 0


@pytest.mark.parametrize(
    "error, expected_status",
    [
        (BadRequestError(body="corrupt or unsupported data"), 422),
        (ApiError(status_code=500), 502),
    ],
)
def test_deepgram_errors_are_reported(client, session_token, deepgram, error, expected_status):
    deepgram.error = error
    assert client.transcribe(session_token).status_code == expected_status


def test_silence_returns_empty_text(client, session_token, deepgram, llm):
    deepgram.transcript = ""
    assert client.transcribe(session_token).json() == {"transcript": ""}
    assert client.correct(session_token, ["", ""]).json() == {"text": ""}
    assert llm.request is None


def test_long_vocabulary_stays_within_the_deepgram_limit(client, session_token, deepgram):
    client.transcribe(session_token, ["abcdefghij"] * 60)
    assert len(deepgram.request["keyterm"]) == 50


def test_bad_input_is_refused_without_repeating_it(client, session_token, llm):
    response = client.correct(session_token, ["hello"], {"screen": "private words"})
    assert response.status_code == 422
    assert "private words" not in response.text

    half_an_hour = "x" * 25_000
    assert client.correct(session_token, [half_an_hour, half_an_hour]).status_code == 200
    assert client.correct(session_token, [half_an_hour, half_an_hour, "x"]).status_code == 422


def test_the_daily_audio_limit_stops_transcribing(client, session_token, deepgram, monkeypatch):
    monkeypatch.setenv("DAILY_AUDIO_MINUTES", "1")
    deepgram.seconds = 45.0
    assert client.transcribe(session_token).status_code == 200
    assert client.transcribe(session_token).status_code == 200

    response = client.transcribe(session_token)
    assert response.status_code == 429
    assert "midnight UTC" in response.json()["detail"]


def test_the_daily_correction_limit_counts_everything_the_llm_reads(
    client,
    session_token,
    llm,
    monkeypatch,
):
    monkeypatch.setenv("DAILY_CORRECTION_CHARACTERS", "40")
    client.send("PUT", "/v1/instructions", session_token, json={"instructions": "x"})

    # "hello" is 5 characters, the empty context is 2 and the instructions 1.
    assert client.correct(session_token, ["hello"]).status_code == 200
    assert read_corrected_characters(client, session_token) == 8

    # A large context counts too, so it cannot get around the limit.
    response = client.correct(session_token, ["hi"], {"screen_text": "x" * 40})
    assert response.status_code == 429
    assert read_corrected_characters(client, session_token) == 8


def test_usage_is_shown_for_today(client, session_token, deepgram, llm):
    deepgram.seconds = 90.0
    client.transcribe(session_token)
    client.correct(session_token, ["hello"])

    expected_usage = {
        "audio_minutes": 1.5,
        "audio_minutes_limit": 120,
        "corrected_characters": 5 + 2 + len(BUNDLED_INSTRUCTIONS),
        "corrected_characters_limit": 1600000,
    }
    assert client.send("GET", "/v1/usage", session_token).json() == expected_usage


def test_users_reach_only_their_own_session(client, session_token, deepgram, llm):
    assert client.transcribe("wrong token").status_code == 401
    assert client.correct("wrong token", ["hello"]).status_code == 401

    client.send("POST", "/v1/logout", session_token)
    assert client.transcribe(session_token).status_code == 401


def test_the_admin_sets_the_default_and_users_can_replace_it(client, llm):
    admin_token = client.log_in_as_new_account("admin@example.com")
    client.make_admin("admin@example.com")
    alice_token = client.log_in_as_new_account("alice@example.com")
    bob_token = client.log_in_as_new_account("bob@example.com")

    # Until an admin saves a default, the bundled one is used.
    client.correct(alice_token, ["hello"])
    built_in_instructions = BUILT_IN_INSTRUCTIONS.strip()
    assert llm.request["system"] == f"{built_in_instructions}\n\n{BUNDLED_INSTRUCTIONS}".strip()

    default = {"instructions": "The admin's default."}
    path = "/v1/admin/instructions"
    assert client.send("PUT", path, alice_token, json=default).status_code == 403
    assert client.send("PUT", path, admin_token, json=default).json() == default
    assert client.send("GET", "/v1/admin/instructions", admin_token).json() == default

    null_character = {"instructions": "\0"}
    assert client.send("PUT", path, admin_token, json=null_character).status_code == 422

    own = {"instructions": "Alice's own."}
    expected = {
        "instructions": "Alice's own.",
        "default_instructions": "The admin's default.",
    }
    assert client.send("PUT", "/v1/instructions", alice_token, json=own).json() == expected
    assert client.send("GET", "/v1/instructions", alice_token).json() == expected

    # Alice's own instructions replace the default, while Bob gets the default.
    client.correct(alice_token, ["hello"])
    assert llm.request["system"] == f"{built_in_instructions}\n\nAlice's own."
    client.correct(bob_token, ["hello"])
    assert llm.request["system"] == f"{built_in_instructions}\n\nThe admin's default."

    client.send("PUT", "/v1/instructions", alice_token, json={"instructions": ""})
    client.correct(alice_token, ["hello"])
    assert llm.request["system"].endswith("The admin's default.")

    too_long = {"instructions": "x" * 10_001}
    assert client.send("PUT", "/v1/instructions", alice_token, json=too_long).status_code == 422


def test_usage_is_recorded_in_telemetry(client, session_token, deepgram, llm, monkeypatch):
    sent_requests = []

    def send_to_telemetry(url, json, headers, timeout):
        sent_requests.append((url, json, headers))
        return httpx.Response(201, request=httpx.Request("POST", url))

    monkeypatch.setattr(metrics.httpx, "post", send_to_telemetry)
    client.transcribe(session_token)
    assert sent_requests == []

    monkeypatch.setenv("TELEMETRY_URL", "https://telemetry.example.com/")
    monkeypatch.setenv("TELEMETRY_SERVICE_KEY", "telemetry key")
    client.transcribe(session_token)
    client.correct(session_token, ["hello"])

    url, body, headers = sent_requests[0]
    assert url == "https://telemetry.example.com/v1/items"
    assert headers == {"Authorization": "Bearer telemetry key"}
    assert body["items"][0]["name"] == "audio.transcribed"
    assert body["items"][0]["tags"]["seconds"] == 30.0
    assert body["items"][0]["tags"]["account"] == body["items"][0]["visitor"]
    assert body["items"][0]["lifespan"] == 90
    correction_tags = sent_requests[1][1]["items"][0]["tags"]
    assert correction_tags["characters"] == 5 + 2 + len(BUNDLED_INSTRUCTIONS)


def test_a_telemetry_failure_does_not_fail_the_request(
    client,
    session_token,
    deepgram,
    monkeypatch,
):
    def fail(url, json, headers, timeout):
        raise httpx.ConnectError("Telemetry is down.")

    monkeypatch.setattr(metrics.httpx, "post", fail)
    monkeypatch.setenv("TELEMETRY_URL", "https://telemetry.example.com")
    monkeypatch.setenv("TELEMETRY_SERVICE_KEY", "telemetry key")
    assert client.transcribe(session_token).status_code == 200

