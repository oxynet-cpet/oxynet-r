"""Does this package give what pyoxynet gives? Both models, on every test pyoxynet ships.

    uv run --no-project --python 3.13 --with pyoxynet==1.1.0 python data-raw/parity.py

Runs pyoxynet and this checkout's R code on the same files and compares the thresholds, the
domain outputs over time and the refusals. Exits 1 on any difference. Run it against the release
in pyoxynet.lock, or a newer one to see whether following it needs a change here.
"""
import contextlib
import io
import subprocess
import sys
import tempfile
import warnings
from importlib.metadata import version
from importlib.resources import files
from pathlib import Path

import pandas as pd
import pyoxynet

ROOT = Path(__file__).resolve().parents[1]
COLUMNS = {"time": "time", "p_md": "moderate", "p_hv": "heavy", "p_sv": "severe", "VO2": "VO2",
           "VCO2": "VCO2", "VE": "VE", "PetO2": "PetO2", "PetCO2": "PetCO2"}


def main() -> int:
    warnings.filterwarnings("ignore")
    tmp = Path(tempfile.mkdtemp())
    tests = sorted(p for p in files("pyoxynet").joinpath("data_test").iterdir()
                   if "_real_test_" in p.name or p.name == "data_test.csv")
    if not tests:
        sys.exit("pyoxynet ships no test files")
    models = {name: pyoxynet.load_model(name) for name in ("CNN", "LSTM")}
    rows = []
    for test in tests:
        (tmp / test.name).write_bytes(test.read_bytes())
        for name, model in models.items():
            row = {"file": test.name, "model": name, "refused": ""}
            try:
                with contextlib.redirect_stdout(io.StringIO()):
                    out, found = pyoxynet.test_pyoxynet(tf_model=model, input_df=pd.read_csv(tmp / test.name))
                out[list(COLUMNS)].rename(columns=COLUMNS).to_csv(
                    tmp / f"{name}.{test.name}.domains", index=False, float_format="%.9g")
                for vt in ("VT1", "VT2"):
                    row.update({f"{vt}_{k}": found[vt][k] for k in ("time", "VO2", "VE", "HR")})
            except ValueError as e:
                row["refused"] = str(e)
            rows.append(row)
    pd.DataFrame(rows).to_csv(tmp / "expected.csv", index=False, float_format="%.12g")
    print(f"pyoxynet {version('pyoxynet')}: {len(tests)} tests, {len(models)} models")
    return subprocess.run(["Rscript", "--vanilla", str(ROOT / "data-raw/parity.R"), str(tmp), str(ROOT)]).returncode


if __name__ == "__main__":
    sys.exit(main())
