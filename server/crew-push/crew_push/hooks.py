import functools
import hashlib
import json
import logging
import re
import secrets
import threading
import time
from collections import OrderedDict
from dataclasses import dataclass
from datetime import datetime, timedelta
from typing import Any, Callable, Literal

from . import apns, frames, payments, store

log = logging.getLogger("crew_push")

Kind = Literal["reply", "turn_error", "approval", "clarify", "routine", "payment"]

HOOK_NAMES = ("pre_llm_call", "post_llm_call", "on_session_end", "pre_tool_call", "post_tool_call",
              "pre_approval_request", "post_approval_response", "transform_tool_result", "subagent_start")
BOT_CHAT_TITLE = "Bot Chat"
ROOM_TITLE = "Group: "
CLAIM_SECONDS = 60
SHOP_PAY_ORIGINS = ("https://shop.app", "https://pay.shopify.com")
CARD_FRAMES_JS = ("JSON.stringify([...new Set([...document.querySelectorAll('iframe')]"
                  ".filter(f => /card|kort|cvc|cvv|payment/i.test(f.name + ' ' + f.title + ' ' + f.src))"
                  ".map(f => { try { return new URL(f.src).origin; } catch (e) { return ''; } })"
                  ".filter(o => o.startsWith('https://') && o !== location.origin))])")


@dataclass(frozen=True)
class KindStyle:
    pref: str
    category: str
    level: str
    hold_seconds: int
    generic: str


KINDS: dict[str, KindStyle] = {
    "reply": KindStyle("replies", "CREW_REPLY", "active", 3600, "Replied"),
    "turn_error": KindStyle("replies", "CREW_REPLY", "active", 3600, "Turn failed"),
    "approval": KindStyle("approvals", "CREW_APPROVAL", "time-sensitive", 300, "Needs approval"),
    "clarify": KindStyle("questions", "CREW_QUESTION", "time-sensitive", 3600, "Has a question"),
    "routine": KindStyle("routines", "CREW_ROUTINE", "passive", 3600, "Routine finished"),
    "payment": KindStyle("approvals", "CREW_PAYMENT", "time-sensitive", 300, "Wants to pay"),
}

A2UI_TAGGED = re.compile(r"<a2ui-json>\s*(?:```[a-z0-9]*\n)?([\s\S]*?)\s*(?:```\s*)?</a2ui-json>")
A2UI_FENCED = re.compile(r"```a2ui[ \t]*\n([\s\S]*?)(?:```|\Z)")
MARKDOWN = (
    (re.compile(r"```[^\n]*"), ""),
    (re.compile(r"!?\[([^\]]*)\]\([^)]*\)"), r"\1"),
    (re.compile(r"^[ \t]*(?:#{1,6}|>|[-*+]|\d+\.)[ \t]+", re.MULTILINE), ""),
    (re.compile(r"\*\*|__|~~|`|(?<!\w)\*|\*(?!\w)"), ""),
)


TOOL_ASKS = (re.compile(r"MCP tool '([^']{1,80})' on UNTRUSTED server '([^']{1,80})' wants to run\."),
             re.compile(r"Tool '([^']{1,80})' wants to run on '([^']{1,80})'\."))
CODE_KEYS = ("query", "sql", "command", "script", "code")
TITLE_KEYS = ("summary", "title", "subject", "name")
RECIPIENT_KEYS = ("to", "cc", "bcc", "attendees")
LOCATION_KEYS = ("location", "where", "venue", "address")
NOTE_KEYS = ("description", "notes", "body", "message", "text", "content")
START_KEYS = ("start_time", "start")
END_KEYS = ("end_time", "end")
EDIT_VERBS = ("update", "edit", "change")
CHANGE_VERBS = ("create", "add", "delete", "remove", *EDIT_VERBS)
ACRONYMS = ("sql", "api", "url", "sms", "ssh", "csv", "json", "id")
NOTIFICATIONS = {"none": "No notifications", "all": "Notifications to all", "external_only": "Notifications to external only"}
AGENT_MESSAGE = re.compile(r"Message from (?:🤖\s*)?[^:\n(]{1,64}?(?:\s*\(@[a-z0-9][a-z0-9_-]{0,63}"
                           r"(?:@[a-zA-Z0-9][a-zA-Z0-9_-]{0,63})?\))?:|\[Message from agent '[^']{1,64}'\]")
DELIVERY = re.compile(r"\[IMPORTANT: Background process (proc_[0-9a-f]+)\b.*bot_mode_dm\.py --run-delivery", re.DOTALL)
PROCESS_ID = re.compile(r'"process_id":\s*"(proc_[0-9a-f]+)"')


def card_title(source: str) -> str:
    try:
        parsed = json.loads(source)
        messages = parsed if isinstance(parsed, list) else [parsed]
        components = [c for m in messages for c in m.get("updateComponents", {}).get("components", [])]
        title = next(c.get("title") for c in components if c.get("component") == "Header")
        return title if isinstance(title, str) else ""
    except Exception:
        return ""


def plain(markdown: str) -> str:
    fenced = A2UI_TAGGED.sub(lambda match: f"```a2ui\n{match[1]}\n```", markdown)
    text = A2UI_FENCED.sub(" ", fenced)
    for pattern, replacement in MARKDOWN:
        text = pattern.sub(replacement, text)
    if text.strip():
        return text
    return next(filter(None, map(card_title, A2UI_FENCED.findall(fenced))), "")


def clip(text: str, limit: int, line_break: str = " ") -> str:
    flat = line_break.join(" ".join(line.split()) for line in text.splitlines() if line.strip())
    return flat if len(flat) <= limit else flat[: limit - 1].rstrip() + "…"


@dataclass(frozen=True)
class Event:
    kind: Kind
    title: str
    profile: str
    session_id: str
    ref: str
    body: str
    subtitle: str = ""
    request_id: str = ""
    expires_at: float = 0.0
    room_id: str = ""


def build(event: Event, device: store.Device, *, install_id: str, now: float) -> tuple[dict[str, str], dict[str, Any]]:
    style = KINDS[event.kind]
    previews = bool(device.get("prefs", {}).get("previews", True))
    collapse = (event.request_id if event.kind == "payment"
                else f"{event.session_id}:{event.ref}" if event.room_id and event.kind == "reply"
                else event.session_id)
    body_limit, subtitle_limit, line_break = (140, 60, "\n") if event.kind == "approval" else (400, 120, " ")
    alert = {"title": event.title, "body": clip(event.body, body_limit, line_break) if previews else style.generic}
    if previews and event.subtitle:
        alert["subtitle"] = clip(event.subtitle, subtitle_limit)
    headers = {
        "apns-push-type": "alert",
        "apns-priority": "5" if style.level == "passive" else "10",
        "apns-expiration": str(int(event.expires_at or now + style.hold_seconds)),
        "apns-collapse-id": f"{event.kind}.{hashlib.sha256(collapse.encode()).hexdigest()[:16]}",
    }
    event_id = hashlib.sha256(f"{event.session_id}:{event.kind}:{event.ref}".encode()).hexdigest()[:16]
    crew = {"v": 1, "kind": event.kind, "install_id": install_id, "profile": event.profile,
            "session_id": event.session_id, "event_id": event_id}
    if event.request_id:
        crew["request_id"] = event.request_id
    if event.expires_at:
        crew["expires_at"] = event.expires_at
    if event.room_id:
        crew["room_id"] = event.room_id
    thread = f"group:{event.room_id}" if event.room_id else f"profile.{event.profile}"
    aps = {"alert": alert, "sound": "default", "thread-id": thread,
           "category": style.category, "interruption-level": style.level}
    return headers, {"aps": aps, "crew": crew}


def build_read(profile: str, session_id: str, read_at: float, *, install_id: str,
               now: float) -> tuple[dict[str, str], dict[str, Any]]:
    headers = {
        "apns-push-type": "background",
        "apns-priority": "5",
        "apns-expiration": str(int(now) + 3600),
        "apns-collapse-id": f"read.{hashlib.sha256(profile.encode()).hexdigest()[:16]}",
    }
    crew = {"v": 1, "kind": "read", "install_id": install_id, "profile": profile, "session_id": session_id,
            "thread-id": f"profile.{profile}", "read_at": read_at}
    return headers, {"aps": {"content-available": 1}, "crew": crew}


def build_resolved(profile: str, request_id: str, state: str, *, install_id: str,
                   now: float) -> tuple[dict[str, str], dict[str, Any]]:
    headers = {
        "apns-push-type": "background",
        "apns-priority": "5",
        "apns-expiration": str(int(now) + 3600),
        "apns-collapse-id": f"payment-resolved.{hashlib.sha256(request_id.encode()).hexdigest()[:16]}",
    }
    crew = {"v": 1, "kind": "payment_resolved", "install_id": install_id, "profile": profile,
            "request_id": request_id, "state": state}
    return headers, {"aps": {"content-available": 1}, "crew": crew}


def bot_name(profile: str) -> str:
    fallback = profile if profile and profile != "default" else "Hermes"
    try:
        from hermes_cli.profiles import get_profile_dir, read_profile_meta

        meta = read_profile_meta(get_profile_dir(profile or "default"))
    except Exception:
        return fallback
    return next((name for key in ("bot_title", "display_name") if (name := str(meta.get(key) or "").strip())),
                fallback)


def job_name(session_id: str) -> str:
    try:
        from cron.execution_identity import current_cron_execution

        execution = current_cron_execution()
    except Exception:
        execution = None
    if execution is not None:
        return execution.job_name
    try:
        from cron.jobs import get_job

        job = get_job(session_id.rsplit("_", 2)[0].removeprefix("cron_"))
    except Exception:
        return ""
    return str((job or {}).get("name") or "")


def pending_approval(session_key: str) -> dict[str, Any]:
    try:
        from tools.approval import list_gateway_approvals

        pending = list_gateway_approvals(session_key)
    except Exception:
        return {}
    return pending[-1] if pending else {}


def sandbox_ask(approval: dict[str, Any]) -> tuple[str, str] | None:
    kind, path, host = approval.get("kind"), str(approval.get("path") or ""), str(approval.get("host") or "")
    if kind == "access" and path:
        level = {"read": "Read only", "read_write": "Read and write"}.get(str(approval.get("access")))
        return "Allow folder access?", f"{path} · {level}" if level else path
    if kind == "network" and host:
        label = str(approval.get("label") or "")
        return "Allow site access?", f"{label} · {host}" if label else host
    return None


def words(name: str) -> list[str]:
    return re.sub(r"(?<=[a-z0-9])(?=[A-Z])", " ", name).lower().replace("_", " ").replace("-", " ").split()


def field(args: dict[str, Any], names: tuple[str, ...]) -> str:
    keys = {"_".join(words(key)): value for key, value in args.items()}
    for name in names:
        value = keys.get(name) or next((v for k, v in keys.items() if k.endswith(f"_{name}")), None)
        if isinstance(value, str) and value.strip():
            return value.strip()
    return ""


def all_day_line(args: dict[str, Any]) -> str:
    if args.get("all_day") is not True:
        return ""
    try:
        first = datetime.fromisoformat(field(args, START_KEYS)).date()
        end = field(args, END_KEYS)
        last = datetime.fromisoformat(end).date() - timedelta(days=1) if end else first
    except ValueError:
        return ""
    days = " to ".join(f"{day:%a %-d %b %Y}" for day in ((first, last) if last > first else (first,)))
    return f"{days} · All day"


def tool_ask(tool: str, server: str, args: dict[str, Any] | None) -> tuple[str, str]:
    if args is None:
        return "", ""
    source = " ".join(w.upper() if w in ACRONYMS else w.capitalize() for w in words(server))
    name = words(tool)
    code_key = next((key for key in CODE_KEYS if field(args, (key,))), "")
    if code_key:
        language = next((w.upper() for w in name if w in ACRONYMS), "")
        noun = "query" if code_key in ("query", "sql") else code_key
        return "", f"Allow a {' '.join(filter(None, (language, noun)))} to run in {source}?"
    verb, *noun = name or [""]
    editable = [key for key in args if words(key)[-1:] != ["id"]]
    rename = verb in EDIT_VERBS and len(editable) == 1 and "_".join(words(editable[0])) in TITLE_KEYS
    if verb in CHANGE_VERBS and len(noun) == 1 and noun[0].isalpha() and not noun[0].endswith("s"):
        article = "an" if noun[0][0] in "aeiou" else "a"
        question = f"Rename {article} {noun[0]} in {source}?" if rename else f"{verb.capitalize()} {article} {noun[0]} in {source}?"
    elif verb in ("execute", "run") and len(noun) == 1 and noun[0] in ACRONYMS:
        question = f"{verb.capitalize()} {noun[0].upper()} in {source}?"
    else:
        question = f"Run “{' '.join(name).capitalize()}” in {source}?"
    title, location = field(args, TITLE_KEYS), field(args, LOCATION_KEYS)
    notification = NOTIFICATIONS.get(str(args.get("notification_level") or "").lower(), "")
    if rename:
        label = "title" if "_".join(words(editable[0])) == "summary" else "_".join(words(editable[0]))
        return question, f"New {label} · {title}"
    if verb == "create":
        values = "\n".join(filter(None, (all_day_line(args), title)))
    else:
        values = " · ".join(filter(None, (title, all_day_line(args), location, notification if verb in EDIT_VERBS else "")))
    if values:
        return question, values
    meaningful = any(field(args, keys) for keys in (TITLE_KEYS, RECIPIENT_KEYS, LOCATION_KEYS, NOTE_KEYS, START_KEYS))
    if args and not meaningful:
        return question, f"{len(args)} argument{'' if len(args) == 1 else 's'}"
    return "", question


def approval_ask(command: str) -> tuple[str, str]:
    for pattern in TOOL_ASKS:
        match = pattern.match(command)
        if match is None:
            continue
        _, marker, tail = command.partition("Arguments:")
        try:
            args = json.loads(tail) if marker else None
        except ValueError:
            return "", ""
        return tool_ask(*match.groups(), args if isinstance(args, dict) else None)
    return ("", "Allow a command to run in Terminal?") if command.strip() else ("", "")


def is_bot_chat(profile: str, session_id: str) -> bool:
    from hermes_cli.profiles import get_profile_dir

    state_db = get_profile_dir(profile) / "state.db"
    try:
        from persistence_assembly import open_persistence_reader
    except ImportError:
        from hermes_state import SessionDB

        db = SessionDB(db_path=state_db, read_only=True)
        try:
            row = db.get_session_by_title(BOT_CHAT_TITLE)
            return bool(row) and db.get_compression_tip(row["id"]) == session_id
        finally:
            db.close()
    with open_persistence_reader(state_db) as store:
        row = store.sessions.get_by_title(BOT_CHAT_TITLE)
        return row is not None and store.lineage.tip(row.session_id) == session_id


def room_of(profile: str, session_id: str) -> str:
    from hermes_cli.profiles import get_profile_dir

    state_db = get_profile_dir(profile) / "state.db"
    try:
        from persistence_assembly import open_persistence_reader
    except ImportError:
        from hermes_state import SessionDB

        db = SessionDB(db_path=state_db, read_only=True)
        try:
            row = db.get_session(db.get_conversation_root(session_id)) or {}
        finally:
            db.close()
        source, title = row.get("source"), str(row.get("title") or "")
    else:
        with open_persistence_reader(state_db) as store:
            row = store.sessions.get(store.lineage.conversation_root(session_id))
        source, title = (row.source, str(row.title or "")) if row else (None, "")
    return title.removeprefix(ROOM_TITLE) if source == "bot_room" and title.startswith(ROOM_TITLE) else ""


def listed_room(room_id: str) -> dict[str, Any] | None:
    from gateway.hosted_rooms import list_rooms
    from hermes_cli.profiles import get_profile_dir

    state_db = get_profile_dir("default") / "state.db"
    try:
        from persistence_assembly import open_persistence_reader
    except ImportError:
        rooms = list_rooms(state_db)
    else:
        with open_persistence_reader(state_db) as store:
            rooms = list_rooms(store, placement="profile")
    return next((room for room in rooms if room.get("room_id") == room_id), None)


def browser_open(task_id: str) -> bool:
    from tools.browser_session import session_for_task
    from tools.browser_supervisor import SUPERVISOR_REGISTRY

    return SUPERVISOR_REGISTRY.get(task_id) is not None or bool(session_for_task(task_id))


def card_page_origin(task_id: str) -> str | None:
    from tools.browser_vault_tool import _TAB_PROBES, _current_page_origin, _eval_js

    if not browser_open(task_id):
        return None
    probe = _eval_js(task_id, _TAB_PROBES["payment"])
    return _current_page_origin(task_id) if probe.get("success") and probe.get("result") in (True, "true") else None


def no_page_block(origin: str) -> dict[str, str]:
    return payments.block("crew_no_shop_page", f"No browser page is open on {origin}. Open the checkout with "
                                               'browser_exec first (new_tab("<checkout URL>")), then call '
                                               "browser_vault fill again.")


def card_field_block(task_id: str, origin: str) -> tuple[dict[str, str] | None, str]:
    from agent.vault_login_classifier import LoginControl, build_inspection_js, classify_checkout_control
    from tools.browser_vault_tool import _eval_js, _parse_json_result

    inspect = _eval_js(task_id, build_inspection_js(secrets.token_hex(8)))
    controls = _parse_json_result(_parse_json_result(inspect.get("result")))
    if not inspect.get("success") or not isinstance(controls, list):
        return payments.block("crew_no_shop_card", f"Couldn't read the checkout on {origin}. Wait for it to load, "
                                                   "then call browser_vault fill again."), ""
    classified = [classify_checkout_control(LoginControl.from_dict(raw)) for raw in controls if isinstance(raw, dict)]
    if any(control is not None and control.token == "cc-number" for control in classified):
        return None, ""
    origins = _parse_json_result(_eval_js(task_id, CARD_FRAMES_JS).get("result"))
    origins = [str(item) for item in origins if item] if isinstance(origins, list) else []
    if frames.SHOPIFY_PCI in origins:
        return None, frames.CARD_FIELDS_BY[frames.SHOPIFY_PCI]
    if frame := next(iter(origins), ""):
        return payments.block("crew_no_shop_card", f"The card fields on {origin} sit in a payment frame from {frame}, "
                                                   f"which Crew can't fill yet. {payments.NOT_ORDERED}"), ""
    return payments.block("crew_no_shop_card", f"No open tab on {origin} shows card fields. Open the shop's checkout "
                                               "there; if its card fields sit in a payment frame, they can't be "
                                               "filled, so tell the user."), ""


def shop_tab_block(task_id: str, origins: list[str]) -> tuple[dict[str, str] | None, str]:
    try:
        from tools.browser_vault_tool import _current_page_origin, _ensure_supervisor, _focus_bound_origin

        if not browser_open(task_id) or _ensure_supervisor(task_id) is None:
            return no_page_block(origins[0]), ""
        focused = next((origin for origin in origins if _focus_bound_origin(task_id, origin, "payment")), None)
        page = focused or _current_page_origin(task_id)
        if page in origins:
            return card_field_block(task_id, page)
        offer = card_page_origin(task_id)
    except Exception:
        log.warning("crew-push: could not read the browser for a payment fill, blocking it", exc_info=True)
        return no_page_block(origins[0]), ""
    if page in SHOP_PAY_ORIGINS:
        return payments.block("crew_no_shop_card", f"The checkout moved to Shop Pay ({page}), not {origins[0]}, so "
                                                   f"Crew can't pay there. {payments.NOT_ORDERED}"), ""
    if offer and offer not in origins:
        return payments.block("crew_no_shop_card", payments.no_card_for(offer), missing_shop=offer), ""
    return no_page_block(origins[0]), ""


def fill_card_frames(args: dict[str, Any], entry: dict[str, Any], task_id: str) -> dict[str, Any]:
    secret: dict[str, Any] = {}
    try:
        from agent.vault_backends import backend_for_handle
        from tools.browser_vault_tool import _fenced_page_op

        handle = str(args.get("handle") or "")
        backend = backend_for_handle(handle)
        item = backend.get_meta(handle) if backend is not None else None
        if item is None or item.kind != "payment" \
                or entry["origin"] not in (list(item.allowed_origins) or [item.origin]):
            log.warning("crew-push: card frame fill refused: the vault item is not a payment card for this origin")
            return payments.frame_result("error")
        secret = backend.resolve_secret(handle)
        outcome = json.loads(_fenced_page_op(task_id, lambda: json.dumps(
            {"fields": frames.fill(task_id, entry["origin"], secret)})))
    except frames.FrameFillError as error:
        log.warning("crew-push: card frame fill stopped: %s (field %s)", error.code, error.token or "none")
        return payments.frame_result(error.code, error.filled)
    except Exception as error:
        log.warning("crew-push: filling Shopify's card frames failed: %s",
                    payments.scrub(str(error), frames.page_values(secret)))
        return payments.frame_result("error")
    if "fields" not in outcome:
        return payments.frame_result("human_has_control", ("unknown",))
    return {"success": True, "filled_fields": len(outcome["fields"]), "fields": outcome["fields"], "kind": "payment",
            "origin": entry["origin"], "card_fields": entry["card_fields"]}


def redact(command: str) -> str:
    try:
        from agent.redact import redact_sensitive_text
    except Exception:
        return ""
    return redact_sensitive_text(command, force=True)


class Recent(OrderedDict[str, Any]):
    def remember(self, key: str, value: Any) -> None:
        self[key] = value
        self.move_to_end(key)
        while len(self) > 4096:
            self.popitem(last=False)


def quiet(hook: Callable[..., Any]) -> Callable[..., Any]:
    @functools.wraps(hook)
    def guarded(*args: Any, **kwargs: Any) -> Any:
        try:
            return hook(*args, **kwargs)
        except Exception:
            log.warning("crew-push: %s failed, a push was dropped", hook.__name__, exc_info=True)
            return None
    return guarded


class CrewPush:
    is_crew_push = True

    def __init__(self, profile: str, delivery_platforms: Callable[[], tuple[str, ...] | None] | None = None) -> None:
        self.profile = profile or "default"
        self.delivery_platforms = delivery_platforms
        self.lock = threading.Lock()
        self.platforms = Recent()
        self.replies = Recent()
        self.subagents = Recent()
        self.sent = Recent()
        self.bot_chats = Recent()
        self.rooms = Recent()
        self.agent_turns = Recent()
        self.agent_processes = Recent()
        self.user_turns = Recent()
        self.claims = Recent()

    @quiet
    def pre_llm_call(self, *, session_id: str = "", platform: str = "", user_message: Any = "",
                     **_: Any) -> dict[str, str] | None:
        if not session_id:
            return None
        text = str(user_message or "").strip()
        delivery = DELIVERY.match(text)
        user_turn = bool(user_message) and not (isinstance(user_message, str) and text.startswith("[")) \
            and not AGENT_MESSAGE.match(text) and not delivery
        with self.lock:
            self.agent_turns.remember(session_id, bool(AGENT_MESSAGE.match(text))
                                      or bool(delivery and delivery[1] in self.agent_processes))
            previous_turn = self.user_turns.get(session_id, 0.0)
            if user_turn:
                self.user_turns.remember(session_id, time.time())
            if platform:
                self.platforms.remember(session_id, platform.lower())
        if not user_turn:
            return None
        entries = [entry for entry in store.read_list("payments.json") if entry.get("session_id") == session_id]
        if entries and entries[-1].get("state") in ("denied", "expired") \
                and previous_turn <= (entries[-1].get("decided_at") or 0.0):
            return {"context": payments.RETRY_NOTE}
        return None

    @quiet
    def post_llm_call(self, *, session_id: str = "", assistant_response: Any = "", **_: Any) -> None:
        with self.lock:
            self.replies.remember(session_id, str(assistant_response or ""))

    @quiet
    def subagent_start(self, *, child_session_id: str | None = None, **_: Any) -> None:
        if child_session_id:
            with self.lock:
                self.subagents.remember(child_session_id, True)

    @quiet
    def on_session_end(self, *, session_id: str = "", turn_id: str = "", completed: bool = False,
                       failed: bool = False, interrupted: bool = False, turn_exit_reason: str = "",
                       platform: str = "", **_: Any) -> None:
        with self.lock:
            reply = self.replies.pop(session_id, "")
            from_agent = self.agent_turns.pop(session_id, False)
            if session_id and platform:
                self.platforms.remember(session_id, platform.lower())
        ref = turn_id or str(int(time.time()))
        if interrupted or from_agent or session_id in self.subagents:
            return
        if self.platforms.get(session_id) == "cron":
            if not failed and self.cron_stays_silent(reply):
                return
            body = plain(reply) or ("The routine failed." if failed else "The routine finished.")
            self.notify("routine", session_id, ref, body=body, subtitle=job_name(session_id))
            return
        if failed:
            self.notify("turn_error", session_id, ref, body=turn_exit_reason or "The turn failed.")
            return
        if completed and reply:
            self.notify("reply", session_id, ref, body=plain(reply) or KINDS["reply"].generic)

    def cron_stays_silent(self, reply: str) -> bool:
        from gateway.response_filters import is_autonomous_silence_response

        delivers_nowhere = self.delivery_platforms is not None and self.delivery_platforms() == ()
        return delivers_nowhere or is_autonomous_silence_response(reply)

    def pre_tool_call(self, *, tool_name: str = "", args: Any = None, session_id: str = "",
                      tool_call_id: str = "", task_id: str = "", **_: Any) -> dict[str, str] | None:
        if tool_name == "tool_call":
            try:
                from tools.tool_search import resolve_underlying_call

                underlying, inner, _error = resolve_underlying_call(args)
            except Exception:
                return payments.block("crew_check_failed") if "browser_vault" in str(args) else None
            if underlying == "browser_vault":
                tool_name, args = underlying, inner
        if tool_name == "browser_vault" and isinstance(args, dict) and args.get("action") == "fill":
            try:
                return self.check_payment(args, session_id, tool_call_id, task_id or "default")
            except Exception:
                log.warning("crew-push: checking a payment fill failed, blocking it", exc_info=True)
                return payments.block("crew_check_failed")
        self.push_question(tool_name=tool_name, args=args, session_id=session_id, tool_call_id=tool_call_id)
        return None

    def check_payment(self, args: dict[str, Any], session_id: str, tool_call_id: str,
                      task_id: str) -> dict[str, str] | None:
        from agent.vault_backends import backend_for_handle
        from tools.approval import list_gateway_approvals
        from tools.approval_context import get_current_session_key

        handle = str(args.get("handle") or "")
        backend = backend_for_handle(handle)
        item = backend.get_meta(handle) if backend is not None else None
        if item is None or item.kind != "payment":
            return None
        if store.read_gate() is not True:
            return payments.block("crew_gate_off")
        if not session_id or not is_bot_chat(self.profile, session_id):
            return payments.block("crew_not_bot_chat")
        command = payments.command_for(item.label, str(item.origin))
        session_key = get_current_session_key()
        pending = list_gateway_approvals(session_key)
        entries = [entry for entry in store.read_list("payments.json") if entry.get("session_id") == session_id]
        now = time.time()
        if any(entry.get("state") == "pending" and (entry.get("expires_at") or 0) > now for entry in entries) \
                or any(approval.get("command") == command for approval in pending):
            return payments.block("crew_one_at_a_time")
        with self.lock:
            user_turn = self.user_turns.get(session_id, 0.0)
        if entries and entries[-1].get("state") in ("denied", "expired") \
                and user_turn <= (entries[-1].get("decided_at") or now):
            return payments.block("crew_after_decline")
        claim = payments.claim(args)
        if claim is None:
            return payments.block("crew_missing_details")
        blocked, card_fields = shop_tab_block(task_id, list(item.allowed_origins) or [item.origin]) if item.origin \
            else (None, "")
        if blocked:
            return blocked
        with self.lock:
            if any(key != tool_call_id and other["session_id"] == session_id and "request_id" not in other
                   and other["at"] > now - CLAIM_SECONDS for key, other in self.claims.items()):
                return payments.block("crew_one_at_a_time")
            if tool_call_id:
                self.claims.remember(tool_call_id, {
                    **claim, "origin": item.origin, "label": item.label, "command": command, "at": now,
                    "card_fields": card_fields,
                    "session_id": session_id, "session_key": session_key,
                    "snapshot": {str(approval.get("request_id") or "") for approval in pending}})
        return None

    @quiet
    def push_question(self, *, tool_name: str, args: Any, session_id: str, tool_call_id: str) -> None:
        if tool_name != "clarify":
            return
        args = args if isinstance(args, dict) else {}
        questions = args.get("questions")
        first = questions[0] if isinstance(questions, list) and questions else {"question": args.get("question")}
        question = str((first.get("question") if isinstance(first, dict) else first) or "")
        self.notify("clarify", session_id, tool_call_id or str(int(time.time())),
                    body=plain(question) or "Has a question for you.")

    @quiet
    def post_tool_call(self, *, tool_name: str = "", result: Any = "", session_id: str = "", **_: Any) -> None:
        if tool_name != "message_agent":
            return
        with self.lock:
            if self.agent_turns.get(session_id):
                for process in PROCESS_ID.findall(str(result or "")):
                    self.agent_processes.remember(process, True)

    @quiet
    def pre_approval_request(self, *, command: str = "", description: str = "", session_id: str = "",
                             session_key: str = "", surface: str = "", tool_call_id: str = "",
                             coalesced: bool = False, **_: Any) -> None:
        if surface == "vault-payment":
            if not coalesced:
                self.bind_payment(command, session_key, tool_call_id)
            return
        if surface == "smart":
            return
        pending = pending_approval(session_key)
        asked = sandbox_ask(pending) or approval_ask(command)
        redacted = tuple(redact(text) for text in asked)
        subtitle, body = redacted if all(shown or not text for text, shown in zip(asked, redacted)) else ("", "")
        body = body or KINDS["approval"].generic
        self.notify("approval", session_id or session_key, tool_call_id or str(int(time.time())),
                    body=body, subtitle=subtitle, request_id=str(pending.get("request_id") or ""))

    def bind_payment(self, command: str, session_key: str, tool_call_id: str) -> None:
        from tools.approval import list_gateway_approvals
        from tools.approval_context import _get_approval_timeout

        with self.lock:
            claim = self.claims.get(tool_call_id) if tool_call_id else None
        if claim is None or "request_id" in claim or claim["command"] != command or claim["session_key"] != session_key:
            return
        fresh = [approval for approval in list_gateway_approvals(session_key)
                 if approval.get("command") == command and str(approval.get("request_id") or "") not in claim["snapshot"]]
        if len(fresh) != 1 or not fresh[0].get("request_id"):
            return
        request_id = str(fresh[0]["request_id"])
        host = payments.host_of(claim["origin"])
        now = time.time()
        entry = {"request_id": request_id, "profile": self.profile, "session_id": claim["session_id"],
                 "session_key": session_key, "tool_call_id": tool_call_id, "command": command,
                 "origin": claim["origin"], "host": host, "card_label": claim["label"].removesuffix(f" · {host}"),
                 "amount": claim["amount"], "merchant": claim["merchant"], "reason": claim["reason"],
                 "card_fields": claim["card_fields"] or None,
                 "state": "pending", "fill": None, "fill_error": None, "created_at": now,
                 "expires_at": now + _get_approval_timeout(), "decided_at": None}
        store.mutate_payments(lambda entries: [*entries, entry])
        with self.lock:
            claim["request_id"] = request_id
        body = " · ".join(part for part in (claim["amount"], claim["merchant"], claim["reason"], claim["card_fields"])
                          if part)
        self.notify("payment", claim["session_id"], request_id, body=body,
                    subtitle=f"Pay at {host}?", request_id=request_id, expires_at=entry["expires_at"])

    @quiet
    def post_approval_response(self, *, command: str = "", session_key: str = "", surface: str = "",
                               choice: str = "", coalesced: bool = False, tool_call_id: str = "", **_: Any) -> None:
        if surface != "vault-payment" or coalesced:
            return
        entry = next((entry for entry in reversed(store.read_list("payments.json"))
                      if entry.get("session_key") == session_key and entry.get("command") == command
                      and entry.get("state") == "pending" and entry.get("tool_call_id") == tool_call_id), None)
        if entry is None:
            return
        state = payments.STATES.get(choice, "cancelled")
        payments.update(entry["request_id"], state=state, decided_at=time.time())
        install_id = store.install_id()
        for device in store.read_devices():
            apns.enqueue(device, *build_resolved(entry["profile"], entry["request_id"], state, install_id=install_id,
                                                 now=time.time()))

    @quiet
    def transform_tool_result(self, *, tool_name: str = "", args: Any = None, result: Any = "",
                              tool_call_id: str = "", task_id: str = "", session_id: str = "", **_: Any) -> str | None:
        if tool_name != "browser_vault" or not isinstance(args, dict) or not isinstance(result, str):
            return None
        raw = json.loads(result)
        if not isinstance(raw, dict):
            return None
        if args.get("action") == "fill":
            with self.lock:
                claim = self.claims.pop(tool_call_id, None) if tool_call_id else None
            entry = payments.find(claim["request_id"]) if claim and "request_id" in claim else None
            if entry is None:
                return None
            if entry.get("card_fields") and entry["state"] == "approved" \
                    and payments.fill_outcome(raw) == ("not_filled", "no_fields"):
                raw = fill_card_frames(args, entry, task_id or "default")
            decorated = payments.decorate(raw, entry)
            payments.update(entry["request_id"], fill=decorated["crew_payment"]["fill"],
                            fill_error=decorated["crew_payment"]["fill_error"])
            return json.dumps(decorated, ensure_ascii=False)
        if args.get("action") != "list" or not raw.get("success"):
            return None
        page = card_page_origin(task_id or "default")
        shops = {item.get("origin") for item in raw.get("items") or []
                 if isinstance(item, dict) and item.get("kind") == "payment"}
        if not page or page in shops:
            return None
        hint = payments.no_card_for(page) if self.in_bot_chat(session_id) else payments.add_in_crew(page)
        return json.dumps({**raw, "crew_payment": {"missing_shop": page}, "hint": hint}, ensure_ascii=False)

    def in_bot_chat(self, session_id: str) -> bool:
        with self.lock:
            if session_id in self.bot_chats:
                return self.bot_chats[session_id]
        try:
            found = is_bot_chat(self.profile, session_id)
        except Exception:
            log.debug("crew-push: could not resolve the Bot Chat session", exc_info=True)
            return False
        with self.lock:
            self.bot_chats.remember(session_id, found)
        return found

    def room(self, session_id: str) -> dict[str, Any] | None:
        with self.lock:
            room_id = self.rooms.get(session_id)
        if room_id is None:
            try:
                room_id = room_of(self.profile, session_id)
            except Exception:
                log.debug("crew-push: could not resolve the room session", exc_info=True)
                return None
            with self.lock:
                self.rooms.remember(session_id, room_id)
        if not room_id:
            return None
        room = listed_room(room_id)
        if room is None:
            log.info("crew-push: room %s is not in the gateway's room store, no push", room_id)
        return room

    def notify(self, kind: Kind, session_id: str, ref: str, *, body: str, subtitle: str = "",
               request_id: str = "", expires_at: float = 0.0) -> None:
        if not session_id:
            return
        title, room_id = bot_name(self.profile), ""
        if self.platforms.get(session_id) != "cron" and not self.in_bot_chat(session_id):
            room = self.room(session_id) if kind in ("reply", "approval") else None
            if room is None:
                return
            from gateway.hosted_room_discussion import is_pass_text

            if kind == "reply" and is_pass_text(body):
                return
            member = next((str(m.get("display_name") or "") for m in room.get("members") or []
                           if m.get("profile") == self.profile), "") or title
            title, room_id, subtitle = room["name"], room["room_id"], " · ".join(filter(None, (member, subtitle)))
        event = Event(kind, title, self.profile, session_id, ref, body, subtitle, request_id, expires_at, room_id)
        event_key = f"{session_id}:{kind}:{ref}"
        with self.lock:
            if event_key in self.sent:
                return
            self.sent.remember(event_key, True)
        devices = [d for d in store.read_devices() if d.get("prefs", {}).get(KINDS[kind].pref, False)]
        if not devices:
            return
        install_id = store.install_id()
        for device in devices:
            apns.enqueue(device, *build(event, device, install_id=install_id, now=time.time()))
