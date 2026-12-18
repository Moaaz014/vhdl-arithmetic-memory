"""Run the seven VHDL testbenches with GHDL in a temporary work library."""

from pathlib import Path
import re
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parent
RTL = "full_adder Adder multiplier_opt mux_v Shift_Div Arithmetic ROM RAM Top_Module"
FLAGS = ["--std=08", "-fsynopsys"]  # ROM and RAM use std_logic_unsigned.

# A stopped clocked simulation can exit successfully even if the DUT stalled.
# Check the observed comparisons and the bench's completion message as well.
TESTS = {
    "Adder_tb":      ("PASS: A=", 25, ""),
    "multiplier_tb": ("PASS: A=", 65536, ""),
    "Shift_Div_tb":  ("PASS  in1=", 352, ""),
    "Arithmetic_tb": ("PASS Done:", 8, "All test vectors applied."),
    "ROM_tb":        ("PASS ROM ", 14, "All ROM checks finished."),
    "RAM_tb":        ("PASS RAM ", 6, "All RAM checks finished."),
    "Top_Module_tb": ("Write OK at idx=", 128, "All vectors processed"),
}


def run_suite(work):
    sources = [ROOT / "rtl" / (name + ".vhd") for name in RTL.split()]
    benches = [ROOT / "tb" / (name + ".vhd") for name in TESTS]
    subprocess.run(["ghdl", "-a", *FLAGS, *sources, *benches], cwd=work, check=True)
    for name, (marker, expected, finished) in TESTS.items():
        run = subprocess.run(
            ["ghdl", "-r", *FLAGS, name, "--assert-level=error", "--stop-time=1ms"],
            cwd=work, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True,
        )
        count = run.stdout.count(marker)
        if run.returncode or count != expected or finished not in run.stdout:
            print(run.stdout[-2000:])
            raise SystemExit(f"{name} failed ({count}/{expected} checks reported)")
        if name == "Top_Module_tb":
            addresses = re.findall(r"Write OK at idx=(\d+)", run.stdout)
            if list(map(int, addresses)) != list(range(expected)):
                raise SystemExit("RAM writes must visit addresses 0 through 127 in order")
        print(f"PASS  {name:<16} {count:>6,} comparisons")


if __name__ == "__main__":
    with tempfile.TemporaryDirectory() as workdir:
        run_suite(workdir)
