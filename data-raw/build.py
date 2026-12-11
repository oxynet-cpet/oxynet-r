"""Take the models, the example test and the reference thresholds from a pyoxynet release.

    uv run --no-project --python 3.13 --with pyoxynet==1.1.0 python data-raw/build.py

Writes R/sysdata.rda, data/ramp_test.rda, tests/reference.csv and pyoxynet.lock, from the
release installed. The models are frozen, so each file's SHA-256 is checked against the one
whose tensors are listed below: a different file is a different model, and needs its own list.
"""
import contextlib
import hashlib
import io
import subprocess
import sys
import tempfile
from importlib.metadata import version
from importlib.resources import files
from pathlib import Path

import numpy as np
import pandas as pd
import pyoxynet
from ai_edge_litert.interpreter import Interpreter

ROOT = Path(__file__).resolve().parents[1]

# Each weight and the number its tensor has in the .tflite file
MODELS = {
    "CNN": ("cnn.tflite", "6e867a4031a8759b42553e195ae84a7497af3874c07f76c6dd53cb4865d58bc8", {
        "conv1_kernel": 11, "conv1_bias": 1, "conv1_scale": 14, "conv1_shift": 13,
        "conv2_kernel": 12, "conv2_bias": 2, "conv2_scale": 16, "conv2_shift": 15,
        "dense1_kernel": 22, "dense1_bias": 17, "dense2_kernel": 6, "dense2_bias": 5,
        "dense3_kernel": 8, "dense3_bias": 7, "output_kernel": 10, "output_bias": 9}),
    "LSTM": ("lstm.tflite", "396954dd9e01c005f747a537b8dfbb6c196c30f35a1511d167d75c4a04ad9b1a", {
        "lstm_kernel": 15, "lstm_bias": 8, "lstm_state_kernel": 16,
        "gru_kernel": 17, "gru_bias": 7, "gru_state_kernel": 18, "gru_state_bias": 6,
        "output_kernel": 19, "output_bias": 9}),
}
EXAMPLE = {"time": "time", "VO2_I": "VO2", "VCO2_I": "VCO2", "VE_I": "VE",
           "PetO2_I": "PetO2", "PetCO2_I": "PetCO2", "HR_I": "HR"}     # never age, height, weight or sex


def main() -> None:
    tmp = Path(tempfile.mkdtemp())
    index = []
    for model, (name, sha, tensors) in MODELS.items():
        content = files("pyoxynet").joinpath("models", name).read_bytes()
        if hashlib.sha256(content).hexdigest() != sha:
            sys.exit(f"{name} is not the file these tensors were listed from: pyoxynet ships another model")
        it = Interpreter(model_content=content, experimental_preserve_all_tensors=True)
        it.allocate_tensors()
        it.invoke()
        for weight, number in tensors.items():
            values = np.squeeze(it.get_tensor(number)).astype("<f4")
            values.ravel(order="F").tofile(tmp / f"{model}.{weight}")       # column-major, as R holds them
            index.append({"model": model, "weight": weight, "dim": "x".join(map(str, values.shape))})
    pd.DataFrame(index).to_csv(tmp / "weights.csv", index=False)

    example = pyoxynet.load_csv_data()
    example[list(EXAMPLE)].rename(columns=EXAMPLE).to_csv(tmp / "ramp_test.csv", index=False)

    rows = []
    for model in MODELS:
        with contextlib.redirect_stdout(io.StringIO()):
            _, found = pyoxynet.test_pyoxynet(input_df=example, model=model)
        rows += [{"model": model, "threshold": vt, **{k: found[vt][k] for k in ("time", "VO2", "VE", "HR")}}
                 for vt in ("VT1", "VT2")]
    pd.DataFrame(rows).to_csv(ROOT / "tests/reference.csv", index=False)

    subprocess.run(["Rscript", "--vanilla", str(ROOT / "data-raw/build.R"), str(tmp), str(ROOT)], check=True)
    release = version("pyoxynet")
    (ROOT / "pyoxynet.lock").write_text(
        "# The pyoxynet release this package reproduces. Written by data-raw/build.py; never edit it.\n"
        f'version = "{release}"\n\n[models]\n'
        + "".join(f'"{name}" = "{sha}"\n' for name, sha, _ in MODELS.values()))
    print(f"built from pyoxynet {release}")


if __name__ == "__main__":
    main()
