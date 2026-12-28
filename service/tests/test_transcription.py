import httpx, json, pytest
from anthropic import APIConnectionError, APITimeoutError
from anthropic.resources.messages import Messages
from deepgram.core.api_error import ApiError
from deepgram.errors import BadRequestError
from httpx2 import Request

from app.services import metrics, usage
from app.services.correct_transcripts import BUILT_IN_INSTRUCTIONS
from app.services.instructions import BUNDLED_INSTRUCTIONS


FINISHED_DICTATION = {
    "name": "dictation.finished",
    "platform": "iphone",
    "app_version": "1.5",
    "system_version": "27.0.1",
    "device": "iPhone18,1",
    "source": "keyboard",
    "waiting_seconds": 1.25,
}


def read_corrected_characters(client, session_token):
    return client.send("GET", "/v1/usage", session_token).json()["corrected_characters"]


def read_llm_input(llm):
    return json.loads(llm.request["messages"][0]["content"])


def test_audio_is_transcribed_with_the_vocabulary(client, session_token, deepgram):
    response = client.transcribe(session_token, ["John", "Nguyễn"])

    assert response.status_code == 200
    assert response.json() == {"transcript": "um let's meet Jon at three"}
    [request] = deepgram.requests
    assert request["request"] == b"recording"
    assert request["keyterm"] == ["John", "Nguyễn"]
    assert request["mip_opt_out"] is True
    assert request["redact_usage"] is True


def test_audio_heard_in_another_language_is_heard_again(client, session_token, deepgram):
    deepgram.language = "fa"

    response = client.transcribe(session_token, ["John"])

    assert response.status_code == 200
    _, request = deepgram.requests
    assert request["request"] == b"recording"
    assert request["keyterm"] == ["John"]
    assert request["mip_opt_out"] is True
    assert request["redact_usage"] is True
    assert request["request_options"] == {
        "additional_query_parameters": {"detect_language": ["en", "zh"]},
    }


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
    assert len(deepgram.requests[0]["keyterm"]) == 50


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


def test_custom_knowledge_belongs_to_the_account(client, session_token):
    other_token = client.log_in_as_new_account("other@example.com")
    path = "/v1/knowledge"
    assert client.send("GET", path, session_token).json() == {"knowledge": ""}

    for text in ["Nguyen", "Nguyen\nMy sister is called Zoe.", ""]:
        saved = {"knowledge": text}
        assert client.send("PUT", path, session_token, json=saved).json() == saved
        assert client.send("GET", path, session_token).json() == saved

    client.send("PUT", path, session_token, json={"knowledge": "Nguyen"})
    assert client.send("GET", path, other_token).json() == {"knowledge": ""}
    assert client.send("GET", path).status_code == 401

    too_long = {"knowledge": "x" * 20_001}
    assert client.send("PUT", path, session_token, json=too_long).status_code == 422


def dictate(client, session_token, query):
    audio = {"audio": b"recording"}
    client.send("POST", f"/v1/transcribe{query}", session_token, files=audio)
    client.send("POST", f"/v1/correct{query}", session_token, json={"transcripts": ["hello"]})


def test_usage_is_recorded_in_telemetry(client, session_token, deepgram, llm, telemetry):
    dictate(client, session_token, "?share_statistics=true")

    url, headers, item = telemetry[0]
    assert url == "https://telemetry.example.com/v1/items"
    assert headers == {"Authorization": "Bearer telemetry key"}
    assert item["name"] == "audio.transcribed"
    assert item["tags"] == {"seconds": 30.0}
    assert "lifespan" not in item
    characters = 5 + 2 + len(BUNDLED_INSTRUCTIONS)
    assert telemetry[1][2]["tags"] == {
        "characters": characters,
        "words": 5,
        "input_tokens": 900,
        "output_tokens": 40,
    }


def test_reaching_a_daily_limit_is_recorded(
    client,
    session_token,
    deepgram,
    llm,
    telemetry,
    monkeypatch,
):
    monkeypatch.setenv("DAILY_AUDIO_MINUTES", "0")
    monkeypatch.setenv("DAILY_CORRECTION_CHARACTERS", "1")
    dictate(client, session_token, "?share_statistics=false")
    assert telemetry == []

    dictate(client, session_token, "?share_statistics=true")
    items = [item for _, _, item in telemetry]
    assert [item["name"] for item in items] == ["limit.reached", "limit.reached"]
    assert [item["tags"] for item in items] == [{"limit": "audio"}, {"limit": "corrections"}]


def test_accounts_are_counted_without_saying_whose(client, session_token, telemetry):
    password = {"password": "a long password"}
    assert client.send("DELETE", "/v1/account", session_token, json=password).status_code == 204

    item = telemetry[0][2]
    assert item["name"] == "account.deleted"
    assert item["tags"] == {}
    assert item["visitor"] is None


def test_visits_and_downloads_are_counted_by_source(client, telemetry):
    event = {"name": "app.downloaded", "source": "google.com"}
    headers = {"User-Agent": "Googlebot/2.1"}
    response = client.http.post("/v1/site_events", headers=headers, json=event)
    assert response.status_code == 204

    item = telemetry[0][2]
    assert item["name"] == "app.downloaded"
    assert item["tags"] == {"source": "google.com"}
    assert item["visitor"] is None
    assert item["user_agent"] == "Googlebot/2.1"

    response = client.send("POST", "/v1/site_events", json=event | {"email": "a@example.com"})
    assert response.status_code == 422


def test_nothing_is_recorded_without_a_telemetry_service(
    client,
    session_token,
    deepgram,
    llm,
    telemetry,
    monkeypatch,
):
    monkeypatch.delenv("TELEMETRY_URL")
    dictate(client, session_token, "?share_statistics=true")
    assert telemetry == []


@pytest.mark.parametrize("query", ["", "?share_statistics=false"])
def test_a_person_can_keep_their_usage_out_of_telemetry(
    query,
    client,
    session_token,
    deepgram,
    llm,
    telemetry,
):
    dictate(client, session_token, query)
    assert telemetry == []

    # The daily limit still applies.
    usage = client.send("GET", "/v1/usage", session_token).json()
    assert usage["audio_minutes"] == 0.5
    assert usage["corrected_characters"] > 0


def test_app_events_are_recorded_with_the_country(client, session_token, telemetry):
    headers = {"Authorization": f"Bearer {session_token}", "X-Vercel-IP-Country": "AU"}
    response = client.http.post("/v1/app_events", headers=headers, json=FINISHED_DICTATION)
    assert response.status_code == 204

    item = telemetry[0][2]
    assert item["name"] == "dictation.finished"
    assert item["tags"] == {
        "platform": "iphone",
        "app_version": "1.5",
        "system_version": "27.0.1",
        "device": "iPhone18,1",
        "source": "keyboard",
        "waiting_seconds": 1.25,
        "country": "AU",
    }


@pytest.mark.parametrize(
    "change",
    [
        {"name": "text.typed"},
        {"text": "Let's meet at three."},
        {"device": "Michael's iPhone"},
        {"problem": "I said something private"},
    ],
)
def test_app_events_cannot_hold_anything_else(client, session_token, telemetry, change):
    event = FINISHED_DICTATION | change
    response = client.send("POST", "/v1/app_events", session_token, json=event)
    assert response.status_code == 422
    assert telemetry == []


def test_app_events_need_an_account(client, telemetry):
    assert client.send("POST", "/v1/app_events", json=FINISHED_DICTATION).status_code == 401
    assert telemetry == []


def test_a_telemetry_failure_does_not_fail_the_request(
    client,
    session_token,
    monkeypatch,
):
    is_called = False

    def fail(url, json, headers, timeout):
        nonlocal is_called
        is_called = True
        raise httpx.ConnectError("Telemetry is down.")

    monkeypatch.setattr(metrics.httpx, "post", fail)
    monkeypatch.setenv("TELEMETRY_URL", "https://telemetry.example.com")
    monkeypatch.setenv("TELEMETRY_SERVICE_KEY", "telemetry key")
    response = client.send("POST", "/v1/app_events", session_token, json=FINISHED_DICTATION)
    assert response.status_code == 204
    assert is_called

