import importlib.util
import json
import os
import shutil
import sys
import subprocess
from pathlib import Path

import pytest

from crew_push import frames

HERMES_SRC = os.environ.get("CREW_PUSH_HERMES_PINNED", "")
DOM_STUB = Path(__file__).parent / "dom_stub.js"
CARD_FIELDS = [{"id": "number", "autocomplete": "cc-number"}, {"id": "expiry", "autocomplete": "cc-exp"},
               {"id": "cvc", "autocomplete": "cc-csc"}, {"id": "name", "autocomplete": "cc-name"}]
FIRST, SECOND = "a1b2c3d4e5f60718", "0718f6e5d4c3b2a1"

pytestmark = [pytest.mark.skipif(not HERMES_SRC, reason="set CREW_PUSH_HERMES_PINNED to a Hermes source tree"),
              pytest.mark.skipif(not shutil.which("node"), reason="node is needed to run the page scripts")]


def run_in_page(*expressions: str) -> list:
    classifier = Path(HERMES_SRC) / "agent" / "vault_login_classifier.py"
    spec = importlib.util.spec_from_file_location("vault_login_classifier", classifier)
    module = importlib.util.module_from_spec(spec)
    sys.modules[spec.name] = module
    spec.loader.exec_module(module)
    page = [module.build_inspection_js(FIRST), module.build_inspection_js(SECOND), *expressions]
    ran = subprocess.run(["node", DOM_STUB, json.dumps(CARD_FIELDS), json.dumps(page)], capture_output=True, text=True)
    assert ran.returncode == 0, ran.stderr
    return json.loads(ran.stdout)[2:]


def test_discovery_lookup_and_cleanup_follow_the_hermes_marker() -> None:
    visible, other, looked_up, gone, cleared, left, after = run_in_page(
        frames.visible_js(FIRST), frames.visible_js(SECOND), frames.slot_js(FIRST, 2, "return el.id;"),
        frames.slot_js(FIRST, 9, "return el.id;"), frames.clear_js(FIRST), frames.visible_js(FIRST),
        frames.visible_js(SECOND))

    assert json.loads(visible) == [0, 1, 2, 3]
    assert json.loads(other) == [0, 1, 2, 3]
    assert looked_up == "cvc"
    assert gone == "gone"
    assert cleared == 0
    assert json.loads(left) == []
    assert json.loads(after) == [0, 1, 2, 3]
