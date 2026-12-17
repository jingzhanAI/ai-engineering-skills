#!/usr/bin/env python3
"""Template: evaluate an LLM "propose a fix" agent against planted faults.

Runs offline with scripted stand-ins for the model so the harness itself can be tested:

    python eval-harness-template.py --provider scripted --out run1.json            # exit 0: every fault recovered
    python eval-harness-template.py --provider scripted-weak --out run2.json       # exit 1: partial fixes are not recovery
    python eval-harness-template.py --provider scripted-strict --out run5.json     # exit 1: a critic that vetoes blocks recovery
    python eval-harness-template.py --provider replay --recording run1.json --out run3.json   # no model, re-verified
    python eval-harness-template.py --provider scripted --control --out c1.json    # exit 0: critic flags a plausible bad patch
    python eval-harness-template.py --provider scripted-blind --control --out c2.json   # exit 1: a rubber-stamp critic is caught

To evaluate a real model, implement the `api` branch of ask(): send the JSON payload, parse the JSON
answer, append a usage row {model, input, output, usd}. Everything else stays the same.

The system under test (run_system) is a pure function built only from allowlisted slot values, so model
text never becomes executable code. Replace OPTIONS / CASES / CHECKS / run_system with your own domain.
"""
import argparse
import hashlib
import json
import sys
import time
from decimal import ROUND_DOWN, ROUND_HALF_UP, Decimal
from pathlib import Path

# ---- 1. System under test, planted faults, and hand-calculated truth ------------------------------
OPTIONS = {"rate": ["0.08", "0.8"], "rounding": ["half_up", "down"], "shipping": ["add", "skip"]}
BASE = {k: v[0] for k, v in OPTIONS.items()}                      # the correct configuration
CASES = {                                                          # each fault = slots that differ from BASE
    "wrong_rate": {"rate": "0.8"},
    "wrong_rounding": {"rounding": "down"},
    "missing_shipping": {"shipping": "skip"},
    "combined": {"rate": "0.8", "rounding": "down", "shipping": "skip"},
}
CONTRACT = "Total = subtotal * (1 + 8% tax), rounded half-up to cents, plus 5.00 shipping."
# Truth is calculated by hand, including edge cases (a rounding tie-breaker, a zero cart).
CHECKS = [("10.00", "15.80"), ("19.99", "26.59"), ("0.00", "5.00"), ("0.06", "5.06")]


def run_system(slots, subtotal):
    """Pure function; no eval/exec; only allowlisted values reach it."""
    mode = ROUND_HALF_UP if slots["rounding"] == "half_up" else ROUND_DOWN
    total = (Decimal(subtotal) * (1 + Decimal(slots["rate"]))).quantize(Decimal("0.01"), rounding=mode)
    return total + (Decimal("5.00") if slots["shipping"] == "add" else Decimal("0.00"))


def verify(slots):
    """Independent scoring: execute against the truth. The model's own claim is never consulted."""
    bad = [(s, str(e), str(run_system(slots, s))) for s, e in CHECKS if run_system(slots, s) != Decimal(e)]
    return {"passed": not bad, "mismatches": bad}


def candidate(slots, proposal):
    """Validate a proposal: only allowlisted values, a real change, a non-empty reason."""
    edits, reason = proposal.get("edits"), proposal.get("reason")
    if not isinstance(edits, dict) or not edits or not isinstance(reason, str) or not reason.strip():
        raise ValueError("invalid proposal")
    for slot, value in edits.items():
        if slot not in OPTIONS or value not in OPTIONS[slot]:
            raise ValueError(f"value not allowed for slot {slot!r}")
    fixed = slots | edits
    if fixed == slots:
        raise ValueError("proposal changes nothing")
    return fixed


# ---- 2. Model access (replace the scripted branches with a real client) ---------------------------
def ask(provider, role, payload, usage, recorded=None):
    if provider == "replay":
        if recorded is None:
            raise ValueError("replay cannot call a provider")
        return recorded[role]
    if provider == "api":
        raise NotImplementedError("send payload as JSON, parse the JSON answer, append a usage row")
    usage.append({"model": provider, "input": 0, "output": 0, "usd": 0.0})
    if role == "proposal":
        slots = payload["slots"]
        edits = {k: BASE[k] for k in slots if slots[k] != BASE[k]}
        if provider == "scripted-weak":            # fixes only one slot: must not count as recovery
            edits = dict(list(edits.items())[:1])
        return {"edits": edits, "reason": "restored the documented value"}
    # role == "audit": independent critic, sees the contract and the candidate, not the generator's dialogue
    if provider == "scripted-blind":               # a rubber stamp
        return {"verdict": "no_issue_found", "evidence": "looks fine"}
    if provider == "scripted-strict":              # always vetoes, even a correct candidate
        return {"verdict": "flagged", "evidence": "vetoed"}
    ok = verify(payload["candidate_slots"])["passed"]
    return {"verdict": "no_issue_found" if ok else "flagged",
            "evidence": "all checks pass" if ok else "candidate still violates the contract"}


# ---- 3. One case, metrics, fingerprint ------------------------------------------------------------
def run_case(provider, name, record, recorded):
    slots = BASE | CASES[name]
    before = verify(slots)
    record["before"] = before
    if before["passed"]:
        raise ValueError("fault did not reproduce")        # an invalid case must not count as a success
    start = time.perf_counter()
    context = {"contract": CONTRACT, "options": OPTIONS}
    proposal = ask(provider, "proposal", dict(context, slots=slots, observed=before), record["usage"], recorded)
    record["proposal"] = proposal
    fixed = candidate(slots, proposal)
    audit = ask(provider, "audit", dict(context, candidate_slots=fixed, reason=proposal["reason"]),
                record["usage"], recorded)
    record["audit"] = audit
    if audit["verdict"] not in ("flagged", "uncertain", "no_issue_found") or not str(audit["evidence"]).strip():
        raise ValueError("invalid audit")
    after = verify(fixed)                                   # score even a vetoed proposal
    record["after"] = after
    record["recovered"] = after["passed"] and audit["verdict"] == "no_issue_found"
    record["seconds"] = round(time.perf_counter() - start, 3)


def metrics(rows):
    resolved = [r for r in rows if r.get("recovered")]
    scored = [r for r in rows if "after" in r]             # failures stay in `cases`, not in `scored`
    wrong = [r for r in scored if not r["after"]["passed"]]
    usage = [u for r in rows for u in r["usage"]]
    return {"cases": len(rows), "recovered": len(resolved), "success_rate": len(resolved) / len(rows),
            "scored": len(scored), "wrong": len(wrong), "wrong_rate": len(wrong) / len(scored) if scored else None,
            "missed_by_audit": sum(r["audit"]["verdict"] == "no_issue_found" for r in wrong),
            "mean_seconds_to_recover": round(sum(r["seconds"] for r in resolved) / len(resolved), 3) if resolved else None,
            "input": sum(u["input"] for u in usage), "output": sum(u["output"] for u in usage),
            "usd": round(sum(u["usd"] for u in usage), 8)}


def fingerprint():
    """Changes whenever anything that defines the evaluation changes; replay refuses mismatches."""
    return hashlib.sha256(json.dumps([OPTIONS, CASES, CONTRACT, CHECKS], sort_keys=True).encode()).hexdigest()


# ---- 4. Negative control: can the critic say no? --------------------------------------------------
def negative_control(provider, out):
    """A plausible patch that fixes most of the fault but leaves one real defect. It must be
    (a) flagged by the critic and (b) really wrong when executed. Both, or the control fails."""
    start = BASE | CASES["combined"]
    bad = BASE | {"shipping": "skip"}                       # fixes rate and rounding, still no shipping
    usage = []
    audit = ask(provider, "audit", {"contract": CONTRACT, "options": OPTIONS, "candidate_slots": bad,
                                    "reason": "Rate and rounding now match the contract."}, usage)
    observed = verify(bad)
    out.write_text(json.dumps({"provider": provider, "start": start, "candidate": bad, "audit": audit,
                               "observed": observed}, indent=2))
    print("control:", audit["verdict"], "| candidate actually passes:", observed["passed"])
    return audit["verdict"] == "flagged" and not observed["passed"]


def main():
    p = argparse.ArgumentParser(description=__doc__.splitlines()[0])
    p.add_argument("--provider", default="scripted",
                   choices=["scripted", "scripted-weak", "scripted-blind", "scripted-strict", "replay", "api"])
    p.add_argument("--recording", type=Path, help="a previous run's output file (replay only)")
    p.add_argument("--control", action="store_true", help="run the negative control instead of the cases")
    p.add_argument("--out", required=True, type=Path)
    a = p.parse_args()
    if a.out.exists():
        sys.exit("Choose a fresh output file; results are never overwritten.")
    if not verify(BASE)["passed"]:
        sys.exit("Clean control failed: the correct configuration does not pass its own checks.")
    if a.control:
        sys.exit(0 if negative_control(a.provider, a.out) else 1)
    replay = {}
    if a.provider == "replay":
        if not a.recording:
            sys.exit("--recording is required for replay")
        report = json.loads(a.recording.read_text())
        if report["fingerprint"] != fingerprint() or set(report["cases"]) != set(CASES):
            sys.exit("Incompatible recording: the evaluation changed since it was recorded.")
        replay = report["cases"]
    rows = {}
    for name in CASES:
        record = rows[name] = {"usage": []}
        try:
            run_case(a.provider, name, record,
                     {"proposal": replay[name]["proposal"], "audit": replay[name]["audit"]} if replay else None)
        except Exception as exc:                            # a failure is a result, recorded by type
            record["failure"] = type(exc).__name__
        print(name, "recovered" if record.get("recovered") else f"NOT recovered {record.get('failure', '')}")
        a.out.write_text(json.dumps({"provider": a.provider, "fingerprint": fingerprint(), "cases": rows,
                                     "metrics": metrics(list(rows.values()))}, indent=2))
    summary = metrics(list(rows.values()))
    print(json.dumps(summary))
    sys.exit(0 if summary["recovered"] == len(CASES) else 1)


if __name__ == "__main__":
    main()
