"""Trains the XGBoost model that picks the next quiz difficulty.

The app runs the exported trees itself (lib/core/game/difficulty_model.dart),
so nothing here is needed at runtime.

    pip install xgboost numpy scikit-learn
    python tool/difficulty_model/train.py

Writes:
    assets/models/difficulty_xgb.json      trees used by the app
    test/fixtures/difficulty_xgb_cases.json  inputs + XGBoost outputs, so the
                                             Dart evaluator is tested against
                                             XGBoost itself

There are no saved matches yet, so the data is simulated: every player has a
hidden skill, answers better (and faster) on levels below their skill, and the
label is the level where they would get about 70% right, at most one step away
from the level they are on. Replace simulate() with real rounds from the
match_answers table once there are enough.
"""

import json
from pathlib import Path

import numpy as np
import xgboost as xgb
from sklearn.metrics import accuracy_score
from sklearn.model_selection import train_test_split

ROOT = Path(__file__).resolve().parents[2]
FEATURES = ["accuracy", "avg_time_s", "level", "rounds"]
LEVELS = ["easy", "medium", "hard"]
LEVEL_DIFFICULTY = np.array([0.5, 1.5, 2.5])
SECONDS_PER_QUESTION = 15


def simulate(count, rng):
    skill = rng.uniform(0, 3, count)
    level = rng.integers(0, 3, count)
    rounds = rng.integers(1, 4, count)
    questions = rounds * rng.integers(5, 21, count)

    gap = skill - LEVEL_DIFFICULTY[level]
    p_correct = 1 / (1 + np.exp(-(2.2 * gap + 0.85)))  # 70% when skill = level
    accuracy = rng.binomial(questions, p_correct) / questions
    avg_time = np.clip(
        rng.normal(9 - 2.5 * gap, 2.0 / np.sqrt(rounds)), 1, SECONDS_PER_QUESTION
    )

    best = np.abs(skill[:, None] - LEVEL_DIFFICULTY[None, :]).argmin(axis=1)
    label = np.clip(best, level - 1, level + 1)

    x = np.column_stack([accuracy, avg_time, level, rounds]).astype(np.float32)
    return x, label


def compact(node):
    """Shrinks one node of XGBoost's JSON dump to what the app needs."""
    if "leaf" in node:
        return {"v": node["leaf"]}
    children = {child["nodeid"]: child for child in node["children"]}
    return {
        "f": int(node["split"][1:]),
        "t": node["split_condition"],
        "y": compact(children[node["yes"]]),
        "n": compact(children[node["no"]]),
    }


def tree_sum(trees, x):
    """Leaf values summed per class, the way the app does it."""
    total = np.zeros(len(LEVELS))
    for i, node in enumerate(trees):
        while "v" not in node:
            go_yes = np.float32(x[node["f"]]) < np.float32(node["t"])
            node = node["y"] if go_yes else node["n"]
        total[i % len(LEVELS)] += node["v"]
    return total


def main():
    rng = np.random.default_rng(81)
    x, y = simulate(40000, rng)
    x_train, x_test, y_train, y_test = train_test_split(
        x, y, test_size=0.2, random_state=81
    )

    model = xgb.XGBClassifier(
        objective="multi:softprob",
        n_estimators=40,
        max_depth=3,
        learning_rate=0.3,
        random_state=81,
    )
    model.fit(x_train, y_train)
    print(f"test accuracy: {accuracy_score(y_test, model.predict(x_test)):.3f}")

    dump = model.get_booster().get_dump(dump_format="json")
    trees = [compact(json.loads(tree)) for tree in dump]

    # XGBoost 3 starts each class from its own prior: recover it as the
    # margin the trees do not explain
    cases_x = x_test[:30]
    margins = model.predict(cases_x, output_margin=True)
    base = np.mean([m - tree_sum(trees, x) for m, x in zip(margins, cases_x)], axis=0)

    exported = {
        "features": FEATURES,
        "classes": LEVELS,
        "seconds_per_question": SECONDS_PER_QUESTION,
        "base_margin": base.tolist(),
        "trees": trees,
    }
    out = ROOT / "assets" / "models" / "difficulty_xgb.json"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(exported, separators=(",", ":")))
    print(f"wrote {out.relative_to(ROOT)} ({len(trees)} trees, {out.stat().st_size // 1024} KB)")

    cases = {
        "inputs": cases_x.tolist(),
        "probabilities": model.predict_proba(cases_x).tolist(),
    }
    fixture = ROOT / "test" / "fixtures" / "difficulty_xgb_cases.json"
    fixture.parent.mkdir(parents=True, exist_ok=True)
    fixture.write_text(json.dumps(cases, indent=1))
    print(f"wrote {fixture.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
