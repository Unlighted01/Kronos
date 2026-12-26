"""Run isolated Godot suites on Windows and retain diagnostics under TEMP."""
import argparse
import json
import os
from pathlib import Path
import subprocess
import sys
import uuid


def run(args, suite, seed):
    root = Path(os.environ["TEMP"]) / ("kronos-test-" + uuid.uuid4().hex)
    log = root.with_suffix(".log")
    command = [args.godot, "--headless", "--path", str(Path(__file__).resolve().parents[1]),
               "--log-file", str(log), "--script", f"res://verification/Rpg{suite}Tests.gd",
               "--", f"--test-root={root}", f"--profile-root={root / 'profile'}", f"--seed={seed}"]
    if args.balance_only:
        command.append("--balance-only")
    if args.fault:
        command.append("--" + args.fault)
    print(suite, seed, log, flush=True)
    with root.with_suffix(".console").open("wb") as output:
        proc = subprocess.Popen(command, stdout=output, stderr=subprocess.STDOUT)
        try:
            code = proc.wait(timeout=args.timeout)
        except subprocess.TimeoutExpired:
            if proc.poll() is None:
                subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], check=True)
                proc.wait(timeout=10)
            sys.exit("TIMEOUT " + str(log))
    text = root.with_suffix(".console").read_text(encoding="utf8", errors="replace")
    print(text.strip(), flush=True)
    expected = {"Core": 240, "ProfileRecovery": 56, "Settlement": 78, "Suspension": 328, "Projectile": 314, "Integrity": 101, "Mana": 40, "Ability": 369, "Trigger": 335, "Status": 148, "Equipment": 7374, "Encounter": 88, "Tactics": 81, "Campaign": 217, "Reward": 360, "Economy": 465, "Gameplay": 14 if args.balance_only else 117}[suite]
    if code or "ERROR:" in text or f"RPG_{suite.upper()}_TESTS {expected}/{expected}" not in text.splitlines():
        sys.exit(1)
    if suite == "Gameplay":
        report = json.loads((root / "gameplay-results.json").read_text(encoding="utf8"))
        if (report["failed"] or report["skipped"] or report["seed"] != seed
                or report["passed"] != expected or len(report["checks"]) != expected or not report["trace"]):
            sys.exit("Incomplete gameplay report")
        return report["trace"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    parser.add_argument("--timeout", type=int, default=120)
    parser.add_argument("--repeat", type=int, default=1)
    parser.add_argument("--seed", type=int, default=20261218)
    parser.add_argument("--gameplay-only", action="store_true")
    parser.add_argument("--balance-only", action="store_true")
    parser.add_argument("--fault", choices=["empty-stock", "stall-fixture"])
    args = parser.parse_args()
    if min(args.repeat, args.timeout) < 1:
        parser.error("repeat and timeout must be positive")
    if not args.gameplay_only and not args.fault and not args.balance_only:
        run(args, "Core", args.seed)
        run(args, "ProfileRecovery", args.seed)
        run(args, "Settlement", args.seed)
        run(args, "Suspension", args.seed)
        run(args, "Projectile", args.seed)
        run(args, "Integrity", args.seed)
        run(args, "Mana", args.seed)
        run(args, "Ability", args.seed)
        run(args, "Trigger", args.seed)
        run(args, "Status", args.seed)
        run(args, "Equipment", args.seed)
        run(args, "Encounter", args.seed)
        run(args, "Tactics", args.seed)
        run(args, "Campaign", args.seed)
        run(args, "Reward", args.seed)
        run(args, "Economy", args.seed)
    baseline = None
    for index in range(args.repeat):
        trace = run(args, "Gameplay", args.seed)
        if baseline is not None and trace != baseline:
            sys.exit(f"Gameplay trace changed on repetition {index + 1}")
        baseline = trace
