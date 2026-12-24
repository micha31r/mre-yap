import json, pytest
from anthropic import APIConnectionError
from deepgram.core.api_error import ApiError
from deepgram.errors import BadRequestError
from httpx2 import Request

from app.schemas import Context
from app.services.correct_transcripts import correct_transcripts


def read_llm_input(llm):
    return json.loads(llm.request["messages"][0]["content"])


def test_audio_is_transcribed_with_the_vocabulary(client, service_key, deepgram):
    response = client.transcribe(service_key, ["John", "Nguyễn"])

    assert response.status_code == 200
    assert response.json() == {"transcript": "um let's meet Jon at three"}
    assert deepgram.request["request"] == b"recording"
    assert deepgram.request["keyterm"] == ["John", "Nguyễn"]
    assert deepgram.request["mip_opt_out"] is True


def test_transcripts_are_corrected_together_with_the_context(client, service_key, llm):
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
    }
    response = client.correct(service_key, transcripts, context)

    assert response.status_code == 200
    assert response.json() == {"text": "Let's meet John at three."}

    expected_input = {
        "context": context,
        "transcripts": ["um let's meet Jon", "meet Jon at three"],
    }
    assert read_llm_input(llm) == expected_input


def test_half_an_emoji_is_replaced(llm):
    correct_transcripts(["hello \ud83d"], Context(), app_instructions="")
    assert read_llm_input(llm)["transcripts"] == ["hello ?"]


def test_model_and_effort_come_from_the_settings(client, service_key, llm, monkeypatch):
    client.correct(service_key, ["hello"])
    assert llm.request["model"] == "claude-sonnet-5"
    assert llm.request["output_config"] == {"effort": "medium"}

    monkeypatch.setenv("LLM_MODEL", "another-model")
    monkeypatch.setenv("LLM_EFFORT", "low")
    client.correct(service_key, ["hello"])
    assert llm.request["model"] == "another-model"
    assert llm.request["output_config"] == {"effort": "low"}


def test_llm_errors_are_reported(client, service_key, llm):
    llm.stop_reason = "max_tokens"
    assert client.correct(service_key, ["hello"]).status_code == 502

    llm.error = APIConnectionError(request=Request("POST", "https://example.com"))
    assert client.correct(service_key, ["hello"]).status_code == 502


@pytest.mark.parametrize(
    "error, expected_status",
    [
        (BadRequestError(body="corrupt or unsupported data"), 422),
        (ApiError(status_code=500), 502),
    ],
)
def test_deepgram_errors_are_reported(client, service_key, deepgram, error, expected_status):
    deepgram.error = error
    assert client.transcribe(service_key).status_code == expected_status


def test_silence_returns_empty_text(client, service_key, deepgram, llm):
    deepgram.transcript = ""
    assert client.transcribe(service_key).json() == {"transcript": ""}
    assert client.correct(service_key, ["", ""]).json() == {"text": ""}
    assert llm.request is None


def test_long_vocabulary_stays_within_the_deepgram_limit(client, service_key, deepgram):
    client.transcribe(service_key, ["abcdefghij"] * 60)
    assert len(deepgram.request["keyterm"]) == 50


def test_bad_input_is_refused_without_repeating_it(client, service_key, llm):
    response = client.correct(service_key, ["hello"], {"screen": "private words"})
    assert response.status_code == 422
    assert "private words" not in response.text

    half_an_hour = "x" * 25_000
    assert client.correct(service_key, [half_an_hour, half_an_hour]).status_code == 200
    assert client.correct(service_key, [half_an_hour, half_an_hour, "x"]).status_code == 422


def test_an_account_reaches_only_its_own_keys(client, deepgram, llm):
    alice_token = client.log_in_as_new_account("alice@example.com")
    bob_token = client.log_in_as_new_account("bob@example.com")
    alice_key = client.generate_key(alice_token)
    alice_path = f"/v1/keys/{alice_key['id']}"

    assert client.send("GET", "/v1/keys", bob_token).json() == {"keys": []}
    assert client.send("DELETE", alice_path, bob_token).status_code == 404
    assert client.transcribe(alice_key["service_key"]).status_code == 200

    # Each kind of key works only for its own requests.
    assert client.transcribe(alice_token).status_code == 401
    assert client.correct(alice_token, ["hello"]).status_code == 401
    assert client.send("GET", "/v1/keys", alice_key["service_key"]).status_code == 401

    expected_key = {
        "id": alice_key["id"],
        "name": "Website",
    }
    assert client.send("GET", "/v1/keys", alice_token).json() == {"keys": [expected_key]}
    assert client.send("DELETE", alice_path, alice_token).status_code == 204
    assert client.transcribe(alice_key["service_key"]).status_code == 401
    assert client.correct(alice_key["service_key"], ["hello"]).status_code == 401

    client.send("POST", "/v1/logout", alice_token)
    assert client.send("GET", "/v1/keys", alice_token).status_code == 401


def test_the_daily_audio_limit_stops_transcribing(client, service_key, deepgram, monkeypatch):
    monkeypatch.setenv("DAILY_AUDIO_MINUTES", "1")
    deepgram.seconds = 45.0
    assert client.transcribe(service_key).status_code == 200
    assert client.transcribe(service_key).status_code == 200

    response = client.transcribe(service_key)
    assert response.status_code == 429
    assert "midnight UTC" in response.json()["detail"]


def test_the_daily_correction_limit_stops_correcting(client, service_key, llm, monkeypatch):
    monkeypatch.setenv("DAILY_CORRECTION_CHARACTERS", "10")
    assert client.correct(service_key, ["hello"]).status_code == 200
    assert client.correct(service_key, ["hello", "!"]).status_code == 429
    assert client.correct(service_key, ["hello"]).status_code == 200


def test_usage_is_shown_for_today(client, deepgram, llm):
    session_token = client.log_in_as_new_account("alice@example.com")
    service_key = client.generate_key(session_token)["service_key"]
    deepgram.seconds = 90.0
    client.transcribe(service_key)
    client.correct(service_key, ["hello"])

    expected_usage = {
        "audio_minutes": 1.5,
        "audio_minutes_limit": 60,
        "corrected_characters": 5,
        "corrected_characters_limit": 100000,
    }
    assert client.send("GET", "/v1/usage", session_token).json() == expected_usage


def test_saved_instructions_are_added_to_every_correction(client, llm):
    session_token = client.log_in_as_new_account("alice@example.com")
    service_key = client.generate_key(session_token)["service_key"]
    client.correct(service_key, ["hello"])
    built_in_prompt = llm.request["system"]

    body = {"instructions": "Use British spelling."}
    assert client.send("PUT", "/v1/instructions", session_token, json=body).json() == body
    assert client.send("GET", "/v1/instructions", session_token).json() == body

    client.correct(service_key, ["hello"])
    assert llm.request["system"].startswith(built_in_prompt)
    assert llm.request["system"].endswith("Use British spelling.")

    # Instructions sent with a request replace the saved ones for that request.
    client.correct(service_key, ["hello"], instructions="Write in lowercase.")
    assert llm.request["system"].endswith("Write in lowercase.")
    assert "British" not in llm.request["system"]

    client.send("PUT", "/v1/instructions", session_token, json={"instructions": ""})
    client.correct(service_key, ["hello"])
    assert llm.request["system"] == built_in_prompt


def test_instructions_belong_to_one_account(client, llm):
    alice_token = client.log_in_as_new_account("alice@example.com")
    bob_token = client.log_in_as_new_account("bob@example.com")
    bob_key = client.generate_key(bob_token)["service_key"]
    body = {"instructions": "Alice's own rules."}
    client.send("PUT", "/v1/instructions", alice_token, json=body)

    client.correct(bob_key, ["hello"])
    assert "Alice" not in llm.request["system"]

    # A service key cannot change instructions, only a session can.
    assert client.send("PUT", "/v1/instructions", bob_key, json=body).status_code == 401

    too_long = {"instructions": "x" * 5001}
    assert client.send("PUT", "/v1/instructions", alice_token, json=too_long).status_code == 422

