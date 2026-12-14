import json
import sys
import types
from pathlib import Path
from typing import Any

import pytest

from conftest import BOT_CHAT, TRIAGE_SESSION
from crew_push.hooks import CrewPush, plain

SESSION = BOT_CHAT


@pytest.fixture
def push(device) -> CrewPush:
    device()
    return CrewPush(profile="atlas")


def turn(push: CrewPush, reply: str = "**Done.** See `out.txt`.", platform: str = "tui",
         session_id: str = SESSION, user_message: str = "hi", **end: Any) -> None:
    push.pre_llm_call(session_id=session_id, platform=platform, user_message=user_message, telemetry_schema_version=1)
    push.post_llm_call(session_id=session_id, assistant_response=reply, user_message=user_message)
    push.on_session_end(**{"session_id": session_id, "turn_id": "t1", "completed": True, "failed": False,
                           "interrupted": False, "platform": platform, **end})


def test_reply(push: CrewPush, enqueued: list, hermes_helpers: None) -> None:
    turn(push)
    [(device, headers, payload)] = enqueued
    assert payload["aps"] == {
        "alert": {"title": "Atlas", "body": "Done. See out.txt."}, "sound": "default",
        "thread-id": "profile.atlas", "category": "CREW_REPLY", "interruption-level": "active",
    }
    crew = payload["crew"]
    assert crew["kind"] == "reply" and crew["profile"] == "atlas" and crew["session_id"] == SESSION
    assert crew["v"] == 1 and len(crew["install_id"]) == 16 and len(crew["event_id"]) == 16
    assert "request_id" not in crew
    assert headers["apns-priority"] == "10"
    assert headers["apns-collapse-id"].startswith("reply.")
    assert int(headers["apns-expiration"]) > 0


def test_turn_error(push: CrewPush, enqueued: list) -> None:
    turn(push, reply="", completed=False, failed=True, turn_exit_reason="Provider timed out")
    [(_, _, payload)] = enqueued
    assert payload["crew"]["kind"] == "turn_error"
    assert payload["aps"]["alert"] == {"title": "atlas", "body": "Provider timed out"}


def test_approval(push: CrewPush, enqueued: list, hermes_helpers: None) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_approval_request(command="PGPASSWORD=hunter2 psql -f 0042.sql", description="Run the migration?",
                              session_key=SESSION, session_id=SESSION, surface="gateway", tool_call_id="call-9")
    [(_, headers, payload)] = enqueued
    assert payload["aps"]["alert"] == {"title": "Atlas", "body": "Allow a command to run in Terminal?"}
    assert "actions" not in payload["aps"]
    assert payload["aps"]["category"] == "CREW_APPROVAL"
    assert payload["aps"]["interruption-level"] == "time-sensitive"
    assert payload["crew"]["request_id"] == "c0ffee"
    assert int(headers["apns-expiration"]) - int(__import__("time").time()) <= 300


def sandbox_approval(monkeypatch: pytest.MonkeyPatch, **entry: Any) -> None:
    pending = types.SimpleNamespace(list_gateway_approvals=lambda key: [{"request_id": "c0ffee", "command": "", **entry}])
    monkeypatch.setitem(sys.modules, "tools.approval", pending)


@pytest.mark.parametrize(("entry", "subtitle", "body"), [
    ({"kind": "access", "path": "/Users/crew-test/Documents/Trips", "access": "read_write"},
     "Allow folder access?", "/Users/crew-test/Documents/Trips · Read and write"),
    ({"kind": "access", "path": "/Users/crew-test/Documents/Trips", "access": "read"},
     "Allow folder access?", "/Users/crew-test/Documents/Trips · Read only"),
    ({"kind": "network", "host": "api.open-meteo.com", "label": "Open-Meteo weather"},
     "Allow site access?", "Open-Meteo weather · api.open-meteo.com"),
    ({"kind": "network", "host": "files.example.org"}, "Allow site access?", "files.example.org"),
    ({"kind": "microphone"}, "", "Needs approval"),
])
def test_sandbox_approval_names_the_folder_or_site(push: CrewPush, enqueued: list, hermes_helpers: None,
                                                   monkeypatch: pytest.MonkeyPatch, entry: dict, subtitle: str,
                                                   body: str) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    sandbox_approval(monkeypatch, **entry)
    push.pre_approval_request(command="", description="", session_key=SESSION, session_id=SESSION, surface="gateway")
    [(_, _, payload)] = enqueued
    assert payload["aps"]["alert"].get("subtitle", "") == subtitle
    assert payload["aps"]["alert"]["body"] == body
    assert payload["aps"]["category"] == "CREW_APPROVAL"


TITLE = "Stäm av Tre Små Rum i Trosa: fri avbokning till 20 maj kl. 18.00"
NOTE = "En vecka kvar till avbokning. Vigsel kl. 12.30 i Trosa stadskyrka."
CALENDAR_ID = "cal_7f3a91"


def tool_ask(tool: str, server: str, **args: Any) -> str:
    return (f"MCP tool '{tool}' on UNTRUSTED server '{server}' wants to run. This tool is write-capable.\n\n"
            f"Arguments:\n{json.dumps(args, indent=2, ensure_ascii=False)}")


@pytest.mark.parametrize(("command", "subtitle", "body"), [
    pytest.param(tool_ask("update_event", "calendar", eventId="evt_91c2", summary=TITLE),
                 "Rename an event in Calendar?", f"New title · {TITLE}", id="rename"),
    pytest.param(tool_ask("create_event", "calendar", calendarId=CALENDAR_ID, summary=TITLE, description=NOTE,
                          start_time="2027-05-13T00:00:00", end_time="2027-05-14T00:00:00", all_day=True,
                          notification_level="NONE", attendees=["ann@example.com"]),
                 "Create an event in Calendar?", f"Thu 13 May 2027 · All day\n{TITLE}", id="create"),
    pytest.param(tool_ask("update_event", "calendar", eventId="evt_91c2", location="Trosa stadskyrka, Trosa",
                          description=NOTE, notification_level="NONE"),
                 "Update an event in Calendar?", "Trosa stadskyrka, Trosa · No notifications", id="update"),
    pytest.param(tool_ask("execute_sql", "postgres", query="UPDATE subscriptions SET plan = 'pro' WHERE id = 4821;"),
                 "", "Allow a SQL query to run in Postgres?", id="sql"),
    pytest.param("rm -rf build/ && git push --force", "", "Allow a command to run in Terminal?", id="command"),
    pytest.param(tool_ask("sync_batch", "atlas", alpha="q7", delta="14", kappa="r2", omega="03b", zeta="px"),
                 "Run “Sync batch” in Atlas?", "5 arguments", id="opaque"),
])
def test_approval_push_names_the_action_and_one_value(push: CrewPush, enqueued: list, hermes_helpers: None,
                                                      monkeypatch: pytest.MonkeyPatch, command: str, subtitle: str,
                                                      body: str) -> None:
    monkeypatch.setattr("crew_push.hooks.bot_name", lambda profile: "Vera")
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_approval_request(command=command, description="Approve to run it once, or deny.",
                              session_key=SESSION, session_id=SESSION, surface="gateway", tool_call_id="call-9")
    [(_, _, payload)] = enqueued
    expected = {"title": "Vera", "body": body, **({"subtitle": subtitle} if subtitle else {})}
    assert payload["aps"]["alert"] == expected
    assert "actions" not in payload["aps"]
    assert payload["aps"]["category"] == "CREW_APPROVAL"
    assert payload["aps"]["interruption-level"] == "time-sensitive"


def test_approval_push_clips_and_redacts_before_clipping(push: CrewPush, enqueued: list, hermes_helpers: None) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_approval_request(command=tool_ask("update_event", "calendar", summary="hunter2 " + "word " * 60),
                              session_key=SESSION, session_id=SESSION, surface="gateway")
    alert = enqueued[0][2]["aps"]["alert"]
    assert alert["body"].startswith("New title · *** word") and alert["body"].endswith("…")
    assert len(alert["body"]) == 140


@pytest.mark.parametrize("command", [
    "MCP tool 'update_event' on UNTRUSTED server 'calendar' wants to run.\n\nArguments:\nnot json",
    "",
])
def test_unreadable_or_unknown_approval_says_only_needs_approval(push: CrewPush, enqueued: list,
                                                                 hermes_helpers: None, command: str) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_approval_request(command=command, description="Delete everything?", session_key=SESSION,
                              session_id=SESSION, surface="gateway")
    assert enqueued[0][2]["aps"]["alert"] == {"title": "Atlas", "body": "Needs approval"}


def test_approval_without_redaction_hides_the_command(push: CrewPush, enqueued: list,
                                                      monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(sys.modules, "agent.redact", None)
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_approval_request(command="secret", session_id=SESSION, session_key=SESSION, surface="gateway")
    assert enqueued[0][2]["aps"]["alert"] == {"title": "atlas", "body": "Needs approval"}


def test_question(push: CrewPush, enqueued: list) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_tool_call(tool_name="terminal", args={"command": "ls"}, session_id=SESSION, tool_call_id="c1")
    push.pre_tool_call(tool_name="clarify", args={"questions": [{"question": "Which *branch*?"}, {"question": "x"}]},
                       session_id=SESSION, tool_call_id="c2")
    push.pre_tool_call(tool_name="clarify", args={"question": "Legacy shape?"}, session_id=SESSION, tool_call_id="c3")
    assert [p["aps"]["alert"]["body"] for _, _, p in enqueued] == ["Which branch?", "Legacy shape?"]
    assert enqueued[0][2]["aps"]["category"] == "CREW_QUESTION"


def test_question_with_garbage_args_never_raises(push: CrewPush, enqueued: list) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_tool_call(tool_name="clarify", args={"questions": "nope"}, session_id=SESSION, tool_call_id="c")
    assert enqueued[0][2]["aps"]["alert"]["body"] == "Has a question for you."


def test_api_server_turn_is_skipped(push: CrewPush, enqueued: list) -> None:
    turn(push, platform="api_server", session_id="20261013_120000_ffee00")
    push.pre_approval_request(command="ls", session_id="20261013_120000_ffee00", surface="gateway")
    assert enqueued == []


def test_compressed_bot_chat_pushes(push: CrewPush, enqueued: list, bot_chat: dict[str, str]) -> None:
    bot_chat["id"] = "20261012_080000_000000"
    turn(push, platform="api_server")
    assert [p["crew"]["session_id"] for _, _, p in enqueued] == [SESSION]


def test_unresolvable_bot_chat_fails_closed(push: CrewPush, enqueued: list,
                                            monkeypatch: pytest.MonkeyPatch) -> None:
    monkeypatch.setitem(sys.modules, "hermes_state", None)
    monkeypatch.setitem(sys.modules, "persistence_assembly", None)
    turn(push)
    assert enqueued == []


def test_routine_needs_its_pref(push: CrewPush, enqueued: list) -> None:
    turn(push, reply="Three new emails.", platform="cron", session_id="cron_a1b2_20261013_070000")
    assert enqueued == []


def test_routine(device, enqueued: list, hermes_helpers: None) -> None:
    device("cd" * 32, routines=True)
    device()
    push = CrewPush(profile="atlas")
    turn(push, reply="Three new emails.", platform="cron", session_id="cron_a1b2_20261013_070000")
    [(target, headers, payload)] = enqueued
    assert target["token"] == "cd" * 32
    assert payload["aps"]["alert"] == {"title": "Atlas", "subtitle": "Morning brief", "body": "Three new emails."}
    assert payload["aps"]["interruption-level"] == "passive"
    assert headers["apns-priority"] == "5"


def test_routine_names_its_job_from_the_running_cron_execution(device, enqueued: list, hermes_helpers: None,
                                                              monkeypatch: pytest.MonkeyPatch) -> None:
    execution = types.SimpleNamespace(job_id="e708", job_name="Evening digest")
    monkeypatch.setitem(sys.modules, "cron.execution_identity",
                        types.SimpleNamespace(current_cron_execution=lambda: execution))
    device(routines=True)
    push = CrewPush(profile="atlas")
    turn(push, reply="Nothing new.", platform="cron", session_id="local-0e554aa9d4245add6891ddb6edc5ce1a")
    [(_, _, payload)] = enqueued
    assert payload["aps"]["alert"] == {"title": "Atlas", "subtitle": "Evening digest", "body": "Nothing new."}


TRIAGE_STATUS = "Triage klar: 0 nya mejl, inget att rapportera."


@pytest.mark.parametrize("delivers, reply, end, pushes", [
    ((), TRIAGE_STATUS, {}, False),
    ((), TRIAGE_STATUS, {"completed": False, "failed": True}, True),
    (("telegram",), TRIAGE_STATUS, {}, True),
    (("telegram",), "[SILENT] " + TRIAGE_STATUS, {}, False),
    (None, TRIAGE_STATUS, {}, True),
], ids=["deliver-local", "failed-local-run", "delivered", "silent-marker", "outside-cron-run"])
def test_routine_follows_hermes_delivery(device, enqueued: list, hermes_helpers: None, delivers: tuple | None,
                                         reply: str, end: dict, pushes: bool) -> None:
    device(routines=True)
    push = CrewPush(profile="vera", delivery_platforms=lambda: delivers)
    turn(push, reply=reply, platform="cron", session_id=TRIAGE_SESSION, **end)
    assert bool(enqueued) is pushes


def test_previews_off_sends_generic_text(device, enqueued: list) -> None:
    device(previews=False)
    push = CrewPush(profile="atlas")
    turn(push)
    assert enqueued[0][2]["aps"]["alert"] == {"title": "atlas", "body": "Replied"}


def test_long_reply_is_clipped() -> None:
    from crew_push.hooks import clip
    assert len(clip("word " * 500, 400)) == 400


CARD_REPLIES = [message["content"] for message in json.loads(
    (Path(__file__).resolve().parents[3] / "Tests" / "fixtures" / "chat.a2ui-update.history.json").read_text())["messages"]
    if message["role"] == "assistant" and "```a2ui" in message["content"]]
CARD_ONLY = CARD_REPLIES[3][CARD_REPLIES[3].index("```a2ui"):]
UNTITLED_CARD = CARD_REPLIES[2][CARD_REPLIES[2].index("```a2ui"):]


@pytest.mark.parametrize(("reply", "body"), [
    (CARD_REPLIES[3], "Here’s a separate vegan version for 6, so your original card stays unchanged. "
                      "Lentils, mushrooms and oats make tender meatballs with a savoury cream gravy."),
    (CARD_ONLY, "Vegan köttbullar with cream gravy"),
    (UNTITLED_CARD, "Replied"),
    (CARD_ONLY.replace("```a2ui", "<a2ui-json>").rstrip().removesuffix("```") + "</a2ui-json>",
     "Vegan köttbullar with cream gravy"),
    (f"<a2ui-json>\n{CARD_ONLY}\n</a2ui-json>", "Vegan köttbullar with cream gravy"),
    (CARD_ONLY.replace('"title":"Vegan köttbullar with cream gravy"', '"title":{"path":"/title"}'), "Replied"),
])
def test_card_reply_pushes_its_prose_or_its_title_never_its_json(push: CrewPush, enqueued: list,
                                                                  reply: str, body: str) -> None:
    turn(push, reply=reply)
    assert enqueued[0][2]["aps"]["alert"]["body"] == body


@pytest.mark.parametrize("change", [
    {"interrupted": True},
    {"reply": "", "completed": True},
    {"completed": False},
])
def test_skipped_turns(push: CrewPush, enqueued: list, change: dict) -> None:
    turn(push, **change)
    assert enqueued == []


def test_subagent_turns_are_muted(push: CrewPush, enqueued: list) -> None:
    push.subagent_start(parent_session_id=SESSION, child_session_id="child-1")
    turn(push, session_id="child-1")
    assert enqueued == []


AGENT_MESSAGES = [
    "Message from 🤖 Crew Test (@crew-test): The user is greeting you—please say hello back.",
    "Message from Ada (@ada@studio):\nMultiline\nbody",
    "[Message from agent 'scout'] Done.",
]


@pytest.mark.parametrize("message", AGENT_MESSAGES)
@pytest.mark.parametrize("end", [{}, {"completed": False, "failed": True}])
def test_turns_answering_another_bot_are_muted(push: CrewPush, enqueued: list, message: str, end: dict) -> None:
    turn(push, user_message=message, **end)
    assert enqueued == []


def test_turn_answering_another_bot_still_asks_the_user(push: CrewPush, enqueued: list) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui", user_message=AGENT_MESSAGES[0])
    push.pre_approval_request(command="ls", session_id=SESSION, session_key=SESSION, surface="gateway",
                              tool_call_id="call-1")
    push.pre_tool_call(tool_name="clarify", args={"question": "Which day?"}, session_id=SESSION, tool_call_id="c1")
    push.on_session_end(session_id=SESSION, turn_id="t1", completed=True, platform="tui")
    assert [p["crew"]["kind"] for _, _, p in enqueued] == ["approval", "clarify"]


def test_next_human_turn_pushes_again(push: CrewPush, enqueued: list) -> None:
    turn(push, user_message=AGENT_MESSAGES[0])
    turn(push, user_message="Message from the team was great", turn_id="t2")
    assert [p["crew"]["kind"] for _, _, p in enqueued] == ["reply"]


def test_smart_approvals_are_skipped(push: CrewPush, enqueued: list) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    push.pre_approval_request(command="ls", session_id=SESSION, surface="smart")
    assert enqueued == []


def test_unknown_session_fails_closed(push: CrewPush, enqueued: list) -> None:
    push.pre_approval_request(command="ls", session_id="never-seen", surface="gateway")
    push.pre_tool_call(tool_name="clarify", args={"question": "?"}, session_id="never-seen")
    assert enqueued == []


def test_same_event_is_sent_once(push: CrewPush, enqueued: list) -> None:
    push.pre_llm_call(session_id=SESSION, platform="tui")
    for _ in range(2):
        push.pre_tool_call(tool_name="clarify", args={"question": "?"}, session_id=SESSION, tool_call_id="c1")
    assert len(enqueued) == 1


def test_prefs_filter_devices(device, enqueued: list) -> None:
    device(replies=False)
    turn(CrewPush(profile="atlas"))
    assert enqueued == []


def test_markdown_flattening() -> None:
    text = "# Title\n- item one\n> quote\n[link](https://x) ![img](a.png)\n```py\nprint(1)\n```\nsnake_case 2*3"
    assert " ".join(plain(text).split()) == "Title item one quote link img print(1) snake_case 2*3"
