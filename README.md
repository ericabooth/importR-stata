# importr-stata (v2.0.8)

**A dual-bridge (R/Python) Stata command for importing R data files (.Rdata, .Rda, .Rds).**

[![Stata Version](https://img.shields.io/badge/Stata-16+-blue.svg)](https://www.stata.com)
[![License](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

---

## Overview

`importr` brings R datasets into Stata. `.Rdata` and `.Rds` files are compressed
binary objects in R's own serialization format, so a program outside Stata has to
read them. `importr` first runs R and the `haven` package. If that does not
return a dataset (no R on the PATH, or `haven` cannot be loaded), it uses Stata's
Python integration, with `pyreadr` to read the R file and `pyreadstat` to write
the `.dta`.

## Features

- **Dual-Bridge Architecture:**
  - **Primary (R):** Uses `Rscript` and the `haven` package.
  - **Secondary (Python):** Uses Stata's `python` integration with the `pyreadr` and `pyreadstat` libraries.
- **Format Support:** Works with `.Rdata`, `.Rda`, and `.Rds`.
- **Automatic Fallback:** Tries R first, and Python when the R bridge does not return a dataset.
- **Legal Names:** R names that Stata does not allow, such as `Sepal.Length` or `2019`, are converted (`Sepal_Length`, `_2019`). `importr` prints the names it changed and stores the R name as the variable label. Row names are not read; copy them to a column in R first if you need them.

---

## Installation & Requirements

```stata
ssc install importr
```

SSC can be a release behind this page; type `which importr` to see your version. To install the current version from GitHub:

```stata
net install importr, from("https://raw.githubusercontent.com/ericabooth/importR-stata/main/") replace
discard
which importr
help importr
```

To pull the example R datasets alongside the command, `net get` the ancillary files:

```stata
net get importr, from("https://raw.githubusercontent.com/ericabooth/importR-stata/main/")
importr using importr_example.rdata, clear
importr using importr_example.rds, clear
```

`net get` copies `importr_example.rdata` and `importr_example.rds` into the
current directory.

`importr` needs Stata 16 or newer and one of the bridges below on the machine.

### For the R Bridge (Default)
- **R** and **Rscript** must be in your system's PATH.
- The R package **`haven`**. If it is missing, the bridge installs it from CRAN
  (`install.packages("haven")`) before converting, which needs an internet
  connection and writes to your R library.

### For the Python Bridge (Fallback)
- The Python libraries **`pyreadr`**, **`pyreadstat`** and **`pandas`** (pyreadr
  will not import without pandas), installed into the
  Python that `python query` reports. `python pip` is not a Stata command, so
  run pip from a terminal:
  ```bash
  /path/to/that/python3 -m pip install pyreadr pyreadstat pandas
  ```
  When the Python bridge cannot run, `importr` prints this command with the
  right path.

---

## Quick Start

```stata
* Tries R first, then Python
importr using "data/my_results.Rdata", clear

* What was read
display r(nobs) " obs, " r(nvars) " vars from " r(filename) " (object " r(object) ")"
* Works with RDS files too (detected from the extension; the rds option forces it)
importr using "data/model_fit.rds", clear
importr using "data/model_fit.dat", clear rds
```

Options: `clear` replaces the data in memory (without it, changed data in
memory stop `importr` with `r(4)`); `rds` treats the file as an RDS file.

Stored results: `r(nobs)`, `r(nvars)`, `r(filename)`, and, for `.Rdata`/`.Rda`
files, `r(object)`, the name of the object read. A file with several objects
gives the first data frame by name (C-locale order), the same with either
bridge. `Inf`, `-Inf`, and `NaN` become missing. The R bridge returns a factor as a
labeled numeric variable, and the Python bridge returns it as a string.

## Bonus Utilities: Python Standalone Tools

While `importr` is designed for Stata users, this repository also includes standalone Python scripts for converting between Stata and R formats **outside of Stata**.

### Requirements
Ensure you have the required Python libraries:
```bash
pip install pyreadstat pyreadr pandas
```

### 1. `RtoStata.py` (R → Stata)
Convert R data files (.rds, .Rdata) to Stata .dta format:
```bash
# Convert to DTA (default)
python RtoStata.py mydata.rds

# Specify Stata version (e.g., version 13)
python RtoStata.py mydata.Rdata -v 13
```

### 2. `pythontoR.py` (Stata → R)
Convert Stata .dta files into R formats (.rds or .rdata):
```bash
# Convert to RDS (default)
python pythontoR.py mydata.dta

# Convert to RData
python pythontoR.py mydata.dta --format rdata
```

---

## Changelog

- **2.0.8** (2026-12-27): when two R names give the same Stata name, the second gets `_2`. When Python stops, its message is shown.
- **2.0.7** (2026-12-27): `integer64` columns are read. A matrix column gives one variable for each of its columns. Repeated R names become separate variables.
- **2.0.6** (2026-12-27): R variable names that Stata does not allow are converted, with a note. File paths may contain an apostrophe. When R stops, its message is shown.
- **2.0.5** (2026-12-25): the message for a file that could not be read has a link that shows the path Stata sees.
- **2.0.4** (2026-11-14): the install advice names `pandas`, which `pyreadr` needs.
- **2.0.3** (2026-11-09): `clear` is needed when the data in memory have changed. The install advice prints a pip command for a terminal. Both bridges take the same object from an `.Rdata` file with several objects and report its name in `r(object)`.
- **2.0.2** (August 2026): tries the R bridge and the Python bridge in turn, and accepts Windows paths.

## Companion book

`importr` is used in Chapter 4 of:

Booth, E. A., and E. Teas. January 2027. *Applied Program Evaluation Using Stata:
A Practical Workflow from Data to Deliverables*. Austin, TX: Applied Evidence Press.
<https://ericabooth.github.io/applied-evaluation-stata/>

## Author

**Eric A. Booth**
- 🏛️ Sr Researcher, Texas 2036
- 📧 [eric.a.booth@gmail.com](mailto:eric.a.booth@gmail.com)
- 🌐 [www.eric-booth.com](http://www.eric-booth.com)
- 💼 [GitHub Profile](https://github.com/ericabooth)

## License
This project is licensed under the MIT License.
