{smcl}
{* *! version 2.0.8  27dec2026}{...}
{hline}
help for {hi:importr}
{hline}

{title:Import R data files into Stata via R or Python}

{p 4 8 2} 
{cmd:importr}
{cmd:using} {it:filename}
[{cmd:,} {cmd:clear} {cmd:rds}]

{title:Description}

{p 4 4 2}
{cmd:importr} (v2.0.8) imports R data files (.Rdata, .Rda, .Rds) into Stata.
R stores these as compressed binary objects in its own serialization format,
so something outside Stata has to do the decoding. {cmd:importr} uses R, or
Python when R does not return a dataset.

{title:How it Works}

{p 4 4 2}
{cmd:importr} tries each bridge in turn and keeps whichever one actually
returns a dataset. It reports the bridge that succeeded.

{p 4 8 2}
1. {cmd:R bridge}: writes a short R script and runs it with {cmd:Rscript},
converting the file through the {cmd:haven} package. If {cmd:haven} is not
installed, the script installs it from CRAN ({cmd:install.packages("haven")})
before converting, which needs an internet connection and writes to your R
library. {p_end}

{p 4 8 2}
2. {cmd:Python bridge}: if the R bridge does not produce a dataset,
{cmd:importr} falls back to Stata's {help python} integration, reading the
file with {cmd:pyreadr} and writing the .dta with {cmd:pyreadstat}. {p_end}

{p 4 4 2}
{it:Files with several objects.} An {cmd:.Rdata} or {cmd:.Rda} file can contain
more than one object. Both bridges read the same one: the first data frame by
name, in C-locale order (upper case sorts before lower case). Its name is
printed as {cmd:Object:} and stored in {cmd:r(object)}. An {cmd:.rds} file contains
a single object, so no name is reported.

{p 4 4 2}
{it:Note on R factors.} The two bridges do not encode factors identically.
The R bridge returns a factor as a numeric variable with a Stata value
label; the Python bridge returns it as a string variable. If your do-file
depends on a factor's storage type, check it after import.

{p 4 4 2}
{it:Variable names.} R allows names that Stata does not, such as
{cmd:Sepal.Length} or {cmd:2019}. {cmd:importr} replaces each character that Stata
does not allow with an underscore, puts an underscore in front of a digit or a
reserved word, and shortens names to 32 characters. When two columns have the
same name, {cmd:importr} adds {cmd:_2} to the second. When a converted name is the
same as a name that needs no change, the converted one gets {cmd:_2}. It prints the names it
changed and stores the R name as the variable label, unless the R
column has a label of its own.

{p 4 4 2}
{it:Values Stata cannot store.} {cmd:Inf}, {cmd:-Inf}, and {cmd:NaN} become missing.
With the R bridge, R integers outside the range of a Stata {cmd:long} are stored as
{cmd:double}. An {cmd:integer64} column, as {cmd:data.table::fread} creates for long
identifiers, is stored as {cmd:double} when every value is smaller than 2^53 in size and as
a string otherwise; R needs the {cmd:bit64} package to read one.

{p 4 4 2}
{it:Row names.} Stata has no row names, so {cmd:importr} does not read them. In R, copy
them to a column first if you need them, as with the car names in {cmd:mtcars}.

{p 4 4 2}
{it:Matrix columns.} With the R bridge, a matrix or data frame inside a data frame
becomes one variable for each of its columns.

{title:Requirements}

{p 4 4 2}
Stata 16 or newer, plus {it:one} of the following.

{p 4 4 2}
For the R bridge:{p_end}
{p 8 12 2} - R installed, with {cmd:Rscript} on the PATH that Stata sees. {p_end}
{p 8 12 2} - R package {cmd:haven}. {p_end}

{p 4 4 2}
For the Python bridge:{p_end}
{p 8 12 2} - Stata's Python integration configured ({stata python query}). {p_end}
{p 8 12 2} - Python libraries {cmd:pyreadr}, {cmd:pyreadstat} and {cmd:pandas}
({cmd:pyreadr} does not import without {cmd:pandas}). {p_end}
{p 8 12 2} - Install them into the Python that {cmd:python query} reports, from a
terminal (not from Stata), for example
{cmd:/path/to/python3 -m pip install pyreadr pyreadstat pandas}. When the Python
bridge cannot run, {cmd:importr} prints this command with the right path. {p_end}

{p 4 4 2}
If R is installed but {cmd:importr} does not find it, the usual cause is that
{cmd:Rscript} is not on the PATH Stata inherits, which need not match the PATH
in your terminal. On macOS an R installed under
{cmd:/Library/Frameworks/R.framework} is a common example.

{title:Example files}

{p 4 4 2}
The package includes the example files {cmd:importr_example.rdata} and
{cmd:importr_example.rds}. They are ancillary files, which {cmd:ssc install importr}
does not copy, so fetch them with the {cmd:net get} command at the start of the
Examples below.

{p 4 4 2}
For conversion outside Stata, the source repository also contains the Python
scripts {cmd:RtoStata.py} (R to Stata) and {cmd:pythontoR.py} (Stata to R):
{browse "https://github.com/ericabooth/importR-stata"}.

{title:Options}

{p 4 8 2}
{cmd:clear} clears any data currently in Stata's memory before importing.
Without it, if the data in memory have changed, {cmd:importr} stops with
r(4) before reading anything. {p_end}

{p 4 8 2}
{cmd:rds} specifies that the source file is an RDS file. The type is usually
detected automatically. {p_end}

{title:Stored results}

{p 4 4 2}
{cmd:importr} stores the following in {cmd:r()}:

{p 4 8 2}{cmd:r(nobs)}     number of observations imported {p_end}
{p 4 8 2}{cmd:r(nvars)}    number of variables imported {p_end}
{p 4 8 2}{cmd:r(filename)} the file that was read {p_end}
{p 4 8 2}{cmd:r(object)}   the object read from an {cmd:.Rdata}/{cmd:.Rda} file {p_end}

{title:Examples}

{p 4 4 2}
Copy the example files to the current folder first, then run the lines below
from the same folder:{p_end}
{p 8 12 2}{stata "net get importr, from(https://raw.githubusercontent.com/ericabooth/importR-stata/main/)"}{p_end}

{p 4 4 2}Import an R workspace file (tries R first, then Python):{p_end}
{p 8 12 2}{cmd:. importr using "importr_example.rdata", clear}{p_end}
{p 8 12 2}{cmd:. describe}{p_end}
{p 8 12 2}{cmd:. list}{p_end}

{p 4 4 2}Import an RDS file:{p_end}
{p 8 12 2}{cmd:. importr using "importr_example.rds", clear}{p_end}
{p 8 12 2}{cmd:. summarize revenue}{p_end}

{p 4 4 2}Check what was read, without looking at the data:{p_end}
{p 8 12 2}{cmd:. importr using "importr_example.rdata", clear}{p_end}
{p 8 12 2}{cmd:. display r(nobs) " obs, " r(nvars) " vars from " r(filename)}{p_end}

{p 4 4 2}
A file that does not exist is reported with return code 601:{p_end}
{p 8 12 2}{cmd:. importr using "nosuch.Rdata", clear}{p_end}

{title:Changes}

{p 4 4 2}2.0.8 (27dec2026): when two R names give the same Stata name, the second
gets {cmd:_2}. When Python stops, its message is shown.{p_end}
{p 4 4 2}2.0.7 (27dec2026): {cmd:integer64} columns are read. A matrix column gives
one variable for each of its columns. Repeated R names become separate
variables.{p_end}
{p 4 4 2}2.0.6 (27dec2026): R variable names that Stata does not allow are
converted, with a note. File paths may contain an apostrophe. When R stops, its
message is shown.{p_end}
{p 4 4 2}2.0.5 (25dec2026): the message for a file that could not be read has a link
that shows the path Stata sees.{p_end}
{p 4 4 2}2.0.4 (14nov2026): the install advice names {cmd:pandas}, which
{cmd:pyreadr} needs.

{p 4 4 2}2.0.3 (09nov2026): {cmd:clear} is needed when the data in memory have
changed. The install advice prints a pip command for a terminal. Both bridges take
the same object from an {cmd:.Rdata} file with several objects and report its name
in {cmd:r(object)}.

{p 4 4 2}2.0.2 (Aug 2026): tries the R bridge and the Python bridge in turn, and
accepts Windows paths.

{title:Author}

{p 4 4 2}Eric A. Booth, Sr Researcher, Texas 2036{break} 
         eric.a.booth@gmail.com{break}
         {browse "http://www.eric-booth.com"}

{title:Also see}

{p 4 8 2}On-line:  help for {help import}, {help python}, {help shell}
