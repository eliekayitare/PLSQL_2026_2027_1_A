"""Executes analysis.ipynb in place (works even when nbconvert plugins are broken)."""
import nbformat
from nbclient import NotebookClient
from pathlib import Path
p = Path(__file__).with_name("analysis.ipynb")
nb = nbformat.read(p, as_version=4)
NotebookClient(nb, timeout=600, kernel_name="python3", resources={"metadata": {"path": str(p.parent)}}).execute()
nbformat.write(nb, p)
print("executed", p)
