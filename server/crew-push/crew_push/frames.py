import contextvars
import json
import secrets
import threading
from contextlib import suppress
from typing import Any

SHOPIFY_PCI = "https://checkout.pci.shopifyinc.com"
CARD_FIELDS_BY = {SHOPIFY_PCI: "Card fields by Shopify"}
SLOT = "data-hermes-vault-slot"
CHECKOUT_SECONDS = 15 * 60
checkouts: dict[str, tuple[list[str], threading.Timer]] = {}
checkouts_lock = threading.Lock()


def visible_js(nonce: str) -> str:
    return (f"JSON.stringify([...document.querySelectorAll('[{SLOT}-{nonce}]')].filter(el => {{"
            "const r = el.getBoundingClientRect(); return el.tabIndex >= 0 && r.width >= 8 && r.height >= 8; })"
            f".map(el => Number(el.getAttribute('{SLOT}-{nonce}'))))")


def clear_js(nonce: str) -> str:
    return f"document.querySelectorAll('[{SLOT}-{nonce}]').forEach(n => n.removeAttribute('{SLOT}-{nonce}')); 0"


class FrameFillError(RuntimeError):
    def __init__(self, code: str, filled: tuple[str, ...] = (), token: str = "") -> None:
        super().__init__(code)
        self.code = code
        self.filled = filled
        self.token = token


FOCUS = "el.focus(); if (document.activeElement !== el || !document.hasFocus()) return 'focus'; el.select(); return 'ok';"


def slot_js(nonce: str, index: int, body: str) -> str:
    target = json.dumps(f'[{SLOT}-{nonce}="{index}"]')
    return (f"(() => {{ if (location.origin !== {json.dumps(SHOPIFY_PCI)}) return 'origin'; "
            f"const el = document.querySelector({target}); if (!el) return 'gone'; {body} }})()")


def evaluate(cdp: Any, session_id: str, expression: str) -> Any:
    reply = cdp.call("Runtime.evaluate", {"expression": expression, "returnByValue": True, "userGesture": True},
                     session_id=session_id)
    result = reply.get("result") or {}
    if result.get("exceptionDetails"):
        raise FrameFillError("eval_failed")
    return (result.get("result") or {}).get("value")


def top_frame(cdp: Any, session_id: str) -> dict[str, Any]:
    return cdp.call("Page.getFrameTree", session_id=session_id)["result"]["frameTree"]["frame"]


def identifying_values(secret: dict[str, Any]) -> list[str]:
    number = str(secret.get("card_number") or "")
    grouped = " ".join(number[i:i + 4] for i in range(0, len(number), 4))
    amex = f"{number[:4]} {number[4:10]} {number[10:]}"
    return [value for value in (number, grouped, amex, str(secret.get("cardholder_name") or "")) if value.strip()]


def page_values(secret: dict[str, Any]) -> list[str]:
    month, year = str(secret.get("exp_month") or "").zfill(2), str(secret.get("exp_year") or "")[-2:]
    return [str(value) for value in secret.values() if value] + identifying_values(secret)[1:3] + [
        f"{month}{year}", f"{month}/{year}", f"{month} / {year}"]


def hold_checkout(session_id: str, values: list[str]) -> None:
    from agent.redact import register_vault_redaction_value

    timer = threading.Timer(CHECKOUT_SECONDS, contextvars.copy_context().run, [release_checkout, session_id])
    timer.daemon = True
    with checkouts_lock:
        previous = checkouts.pop(session_id, None)
        checkouts[session_id] = (values, timer)
    if previous:
        previous[1].cancel()
    for value in values:
        register_vault_redaction_value(value)
    timer.start()


def release_checkout(session_id: str) -> None:
    with checkouts_lock:
        released = checkouts.pop(session_id, None)
        if released is None:
            return
        from agent.redact import clear_vault_redaction_values, register_vault_redaction_value
        from agent.redact_vault_values import vault_scope, vault_values

        released[1].cancel()
        held = {value for values, _ in checkouts.values() for value in values}
        keep = [value for value in vault_values(vault_scope()) if value in held or value not in released[0]]
        clear_vault_redaction_values()
        for value in keep:
            register_vault_redaction_value(value)


def attach_card_frames(cdp: Any, top_id: str, sessions: list[str]) -> None:
    targets = cdp.call("Target.getTargets")["result"]["targetInfos"]
    for target in targets:
        if target.get("type") != "iframe" or not str(target.get("url") or "").startswith(f"{SHOPIFY_PCI}/"):
            continue
        attached = cdp.call("Target.attachToTarget", {"targetId": target["targetId"], "flatten": True})
        session_id = attached["result"]["sessionId"]
        sessions.append(session_id)
        frame = top_frame(cdp, session_id)
        if frame.get("parentId") != top_id or frame.get("securityOrigin") != SHOPIFY_PCI:
            sessions.remove(session_id)
            cdp.call("Target.detachFromTarget", {"sessionId": session_id})
            continue
        # A card frame in a background tab reports document.hasFocus() false, which the focus probe refuses.
        cdp.call("Emulation.setFocusEmulationEnabled", {"enabled": True}, session_id=session_id)


def plan(cdp: Any, sessions: list[str], nonce: str, secret: dict[str, Any]) -> list[tuple[str, dict[str, Any]]]:
    from agent.vault_login_classifier import (LoginControl, build_inspection_js, classify_checkout_control,
                                              select_checkout_fills)
    from agent.vault_store import PAYMENT_FIELDS

    fills: dict[str, tuple[str, dict[str, Any]]] = {}
    for session_id in sessions:
        controls = json.loads(evaluate(cdp, session_id, build_inspection_js(nonce)) or "[]")
        visible = set(json.loads(evaluate(cdp, session_id, visible_js(nonce)) or "[]"))
        shown = [raw for raw in controls if isinstance(raw, dict) and raw.get("index") in visible]
        classified = [control for control in map(classify_checkout_control, map(LoginControl.from_dict, shown))
                      if control is not None]
        for fill in select_checkout_fills(classified, secret, PAYMENT_FIELDS):
            fills.setdefault(fill["token"], (session_id, fill))
    if "cc-exp" in fills:
        fills = {token: fill for token, fill in fills.items() if token not in ("cc-exp-month", "cc-exp-year")}
    wanted = {token for name, token in (("card_number", "cc-number"), ("cvc", "cc-csc"), ("cardholder_name", "cc-name"))
              if secret.get(name)}
    expiry = "cc-exp" in fills or {"cc-exp-month", "cc-exp-year"} <= fills.keys()
    if not wanted <= fills.keys() or (secret.get("exp_month") and not expiry):
        raise FrameFillError("no_fields")
    return list(fills.values())


def type_into(cdp: Any, session_id: str, nonce: str, fill: dict[str, Any]) -> None:
    from tools.browser_vault_tool import _bot_desktop_browser_session

    if _bot_desktop_browser_session(cdp.task_id):
        from tools.bot_desktop import lease

        try:
            lease.assert_agent_may_act()
        except lease.HumanHasControl:
            raise FrameFillError("human_has_control") from None
    focused = evaluate(cdp, session_id, slot_js(nonce, fill["index"], FOCUS))
    if focused != "ok":
        raise FrameFillError("origin_changed" if focused == "origin" else "error")
    # Shopify's expiry field formats bare MMYY digits itself; a typed slash is rejected as invalid.
    text = fill["value"].replace("/", "") if fill["token"] == "cc-exp" else fill["value"]
    cdp.call("Input.insertText", {"text": text}, session_id=session_id)
    shown = "el.value.length" if fill["token"] == "cc-name" else "el.value.replace(/[^0-9]/g, '').length"
    landed = slot_js(nonce, fill["index"], f"return {shown} === {len(text)} ? 'ok' : 'short';")
    if evaluate(cdp, session_id, landed) != "ok":
        raise FrameFillError("error")


def fill(task_id: str, origin: str, secret: dict[str, Any], session_id: str = "") -> list[str]:
    from agent.redact import register_vault_redaction_value
    from agent.vault_store import normalize_origin
    from tools.browser_supervisor import SUPERVISOR_REGISTRY
    from tools.browser_vault_tool import _focus_bound_origin

    if not _focus_bound_origin(task_id, origin, "payment"):
        raise FrameFillError("origin_mismatch")
    cdp = SUPERVISOR_REGISTRY.capture(task_id)
    top = top_frame(cdp, cdp.page_session_id)
    if normalize_origin(str(top.get("url") or "")) != origin:
        raise FrameFillError("origin_changed")
    nonce = secrets.token_hex(8)
    sessions: list[str] = []
    filled: list[str] = []
    try:
        attach_card_frames(cdp, str(top.get("id") or ""), sessions)
        fills = plan(cdp, sessions, nonce, secret)
        identifying = identifying_values(secret)
        for value in identifying:
            register_vault_redaction_value(value)
        hold_checkout(session_id, [value for value in page_values(secret) if value not in identifying])
        for session_id, planned in fills:
            try:
                type_into(cdp, session_id, nonce, planned)
            except FrameFillError as error:
                raise FrameFillError(error.code, tuple(filled), planned["token"]) from None
            filled.append(planned["token"])
        return sorted(filled)
    finally:
        for session_id in sessions:
            with suppress(Exception):
                evaluate(cdp, session_id, clear_js(nonce))
                cdp.call("Emulation.setFocusEmulationEnabled", {"enabled": False}, session_id=session_id)
                cdp.call("Target.detachFromTarget", {"sessionId": session_id})
