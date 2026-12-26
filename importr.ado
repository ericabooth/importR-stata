*! importr - Dual-bridge (R/Python) importer for R data files
*! Eric A. Booth, Sr Researcher, Texas 2036 <eric.a.booth@gmail.com>
*! Version 2.0.8 : 27dec2026
* Versions
*   2.0.8  27dec2026  when two R names give the same Stata name, the second gets _2;
*                     the message of a failed Python run is shown
*   2.0.7  27dec2026  integer64 columns are read; a matrix column gives one variable
*                     per matrix column; repeated R names become v and v_2
*   2.0.6  27dec2026  R names that Stata does not allow (Sepal.Length) become legal
*                     names, with a note; paths may contain an apostrophe; the
*                     message of a failed R run is shown
*   2.0.5  25dec2026  the "could not read" message has a link that shows the path
*                     Stata sees
*   2.0.4  14nov2026  install advice names pandas, which pyreadr needs
*   2.0.3  09nov2026  clear is needed when data in memory have changed; pip command
*                     printed for a terminal; both bridges take the same object
*                     from an .Rdata file with several objects (the first data
*                     frame by name, C-locale order) and return it in r(object)
*   2.0.2  Aug 2026   tries the R bridge and the Python bridge in turn; Windows
*                     paths
*   2.0.1  Aug 2026   checks that the file exists before trying either bridge
*   2.0.0  May 2026   R and Python bridges
*   1.0.0  May 2026   first version

program define importr, rclass
    version 16
    syntax using/ [, CLEAR RDS]

    * Both bridges finish with -use ..., clear-.  Check up front, so that a
    * changed dataset in memory is reported as such rather than surfacing as
    * a bridge failure.
    if "`clear'" == "" & c(changed) {
        error 4
    }

    *-- 0. Does the file actually exist?
    * Check here, so that a mistyped path is reported as a missing file and
    * not as a problem with R or Python.
    cap confirm file `"`using'"'
    if _rc {
        di as err `"importr: file not found -- `using'"'
        exit 601
    }

    *-- Extension Check
    * padded, because substr() returns "" when the name is shorter than 6
    loc ext = lower(substr(`"      `using'"', -6, .))
    loc is_rds = 0
    if strpos("`ext'", ".rds") | "`rds'" != "" loc is_rds = 1

    *-- 1. Try the R bridge.
    * -shell- reports success whenever the shell itself ran, so its return code
    * does not show whether R is installed.  Attempt each bridge and judge it by
    * whether a dataset arrived.
    * The attempt is -capture-d so a missing R stays silent and we can fall
    * through; that also hides the success report, so importr prints it here.
    cap _sv_run_r `"`using'"' `is_rds' `"`clear'"'
    if _rc == 0 {
        return add
        di as txt "Method: R bridge (Rscript)"
        _sv_report `"`using'"' `"`return(object)'"'
        if `"`macval(sv_ren)'"' != "" {
            di as txt "Renamed for Stata (R name in parentheses): " as res `"`macval(sv_ren)'"'
        }
        exit
    }
    if inlist(_rc, 1, 4) error _rc
    if "`sv_urc'" != "" {
        di as err "importr: R converted the file, but Stata could not open the result."
        error `sv_urc'
    }
    loc rmsg `"`macval(sv_rmsg)'"'
    loc eng "R"

    *-- 2. Fall back to Stata's Python integration.
    cap _sv_run_python `"`using'"' `is_rds' `"`clear'"'
    if _rc == 0 {
        return add
        di as txt "Method: Python bridge (pyreadr)"
        _sv_report `"`using'"' `"`return(object)'"'
        if `"`macval(sv_ren)'"' != "" {
            di as txt "Renamed for Stata (R name in parentheses): " as res `"`macval(sv_ren)'"'
        }
        exit
    }
    if inlist(_rc, 1, 4) error _rc
    if `"`macval(rmsg)'"' == "" & `"`macval(sv_pmsg)'"' != "" {
        loc rmsg `"`macval(sv_pmsg)'"'
        loc eng "Python"
    }

    *-- 3. Neither bridge worked.
    di as err `"importr: could not read `using'."'
    if `"`macval(rmsg)'"' != "" {
        di as txt "  `eng' ran and stopped with this message:"
        di as res `"  `macval(rmsg)'"'
        exit 198
    }
    di as txt "  importr needs one of:"
    di as txt "  - R on the system path, with the 'haven' package, or"
    di as txt "  - Stata's Python integration, with pyreadr, pyreadstat and pandas."
    _sv_pip_hint
    di as txt "  If R is installed but not found, check that Rscript is on the"
    * char(96) is the left single quote, so the link itself holds the macro
    * and reads PATH when it is clicked
    local lq = char(96)
    di as smcl `"{txt}  path Stata sees ({stata `"display "`macval(lq)': environment PATH'""':show it}; see {help shell})."'
    exit 198
end

program define _sv_run_r, rclass
    args using is_rds clear
    tempfile dtafile rscript objfile errfile renfile
    local given `"`macval(using)'"'

    * Both paths are pasted into R string literals below, and R treats a
    * backslash as an escape: 'C:\data\x.Rdata' fails to parse on Windows.  R
    * accepts forward slashes on every platform, so normalise both.
    local using   = subinstr(`"`macval(using)'"',   char(92), "/", .)
    local dtafile = subinstr(`"`macval(dtafile)'"', char(92), "/", .)
    local objfile = subinstr(`"`macval(objfile)'"', char(92), "/", .)
    local errfile = subinstr(`"`macval(errfile)'"', char(92), "/", .)
    local renfile = subinstr(`"`macval(renfile)'"', char(92), "/", .)
    * an apostrophe would end the R string
    local using   = subinstr(`"`macval(using)'"', char(39), char(92) + char(39), .)

    tempname fh
    qui file open `fh' using "`rscript'", write text replace
    file write `fh' "if (!require('haven')) install.packages('haven', repos='https://cloud.r-project.org/')" _n
    file write `fh' "tryCatch({" _n
    if `is_rds' file write `fh' `"df <- readRDS('`macval(using)'')"' _n
    else {
        * First data frame by name, in C-locale order (as Python sorts), so
        * both bridges choose the same object from a multi-object file.  The
        * objects are loaded into an environment of their own.
        file write `fh' "e <- new.env()" _n
        file write `fh' `"load('`macval(using)'', envir = e)"' _n
        file write `fh' "objs <- sort(enc2utf8(ls(e)), method = 'radix')" _n
        file write `fh' "dfs <- Filter(function(o) is.data.frame(get(o, envir = e)), objs)" _n
        file write `fh' "pick <- if (length(dfs)) dfs[1] else objs[1]" _n
        file write `fh' "df <- get(pick, envir = e)" _n
        file write `fh' "writeLines(pick, '`objfile'', useBytes = TRUE)" _n
    }
    file write `fh' "if (!is.data.frame(df)) df <- as.data.frame(df)" _n
    file write `fh' "if (!length(df)) stop('the object has no columns')" _n
    * a matrix inside a data frame becomes one variable per column
    file write `fh' "if (any(vapply(df, function(v) length(dim(v)) == 2, NA))) df <- do.call(data.frame, c(as.list(df), check.names = FALSE, stringsAsFactors = FALSE))" _n
    * names Stata does not allow (haven stops at them): other characters become
    * _, a leading digit or reserved word gets _ in front, 32 characters at most
    file write `fh' "old <- names(df)" _n
    file write `fh' "new <- gsub('[^\\p{L}\\p{N}_]', '_', enc2utf8(old), perl = TRUE)" _n
    file write `fh' "res <- c('_all','_b','byte','_coef','_cons','double','float','if','in','int','long','_n','_N','_pi','_pred','_rc','_skip','strL','using','with')" _n
    file write `fh' "bad <- !grepl('^[\\p{L}_]', new, perl = TRUE) | new %in% res | grepl('^str[0-9]+$', new)" _n
    file write `fh' "new[bad] <- paste0('_', new[bad])" _n
    file write `fh' "new <- substr(new, 1, 32)" _n
    file write `fh' "ok <- new == old & !duplicated(old)" _n
    file write `fh' "for (i in which(!ok)) { k <- 1; base <- new[i]; while (new[i] %in% c(new[seq_len(i - 1)], new[ok], res)) { k <- k + 1; new[i] <- paste0(substr(base, 1, 31 - nchar(k)), '_', k) } }" _n
    file write `fh' "for (i in which(!ok)) if (is.null(attr(df[[i]], 'label', exact = TRUE))) attr(df[[i]], 'label') <- substr(old[i], 1, 80)" _n
    file write `fh' "if (any(!ok)) writeLines(paste0(new[!ok], ' (', old[!ok], ')'), '`renfile'', useBytes = TRUE)" _n
    file write `fh' "names(df) <- new" _n
    * R integers beyond the range of a Stata long are written as double
    file write `fh' "for (i in seq_along(df)) if (is.integer(df[[i]]) && any(abs(df[[i]]) > 2147483620, na.rm = TRUE)) storage.mode(df[[i]]) <- 'double'" _n
    * integer64 (from bit64 and data.table): double when every value fits
    * exactly, otherwise a string
    file write `fh' "for (i in seq_along(df)) if (inherits(df[[i]], 'integer64')) {" _n
    file write `fh' "  if (!requireNamespace('bit64', quietly = TRUE)) stop('column ', old[i], ' is integer64; install the R package bit64 to read it')" _n
    file write `fh' "  lab <- attr(df[[i]], 'label', exact = TRUE); num <- suppressWarnings(as.double(df[[i]]))" _n
    file write `fh' "  df[[i]] <- if (any(abs(num) >= 2^53, na.rm = TRUE)) as.character(df[[i]]) else num" _n
    file write `fh' "  attr(df[[i]], 'label') <- lab" _n
    file write `fh' "}" _n
    * haven stops at NA in a column with a string of more than 2,045 bytes
    file write `fh' "for (i in seq_along(df)) if (is.character(df[[i]]) && anyNA(df[[i]])) df[[i]][is.na(df[[i]])] <- ''" _n
    file write `fh' "haven::write_dta(df, '`dtafile'', version = 14)" _n
    file write `fh' "}, error = function(err) writeLines(gsub('[[:space:]]+', ' ', conditionMessage(err)), '`errfile'', useBytes = TRUE))" _n
    file close `fh'

    qui shell Rscript "`rscript'"

    _sv_read_object `"`errfile'"'
    mata: st_local("rmsg", st_global("r(object)"))
    c_local sv_rmsg `"`macval(rmsg)'"'
    * after an error R can leave a file that it did not finish: do not open it
    cap confirm file "`dtafile'"
    if _rc | `"`macval(rmsg)'"' != "" {
        di as err "R conversion failed. Check that 'haven' is installed in R."
        exit 198
    }
    
    preserve
    cap use "`dtafile'", `clear'
    if _rc {
        c_local sv_urc = _rc
        exit _rc
    }
    restore, not
    * the data did not come from the temporary file as far as the user is
    * concerned: save and describe should not name it
    global S_FN ""
    global S_FNDATE ""
    _sv_read_object `"`objfile'"'
    if `"`r(object)'"' != "" return local object `"`r(object)'"'

    mata: st_local("ren", fileexists(st_local("renfile")) ? invtokens(cat(st_local("renfile"))', ", ") : "")
    c_local sv_ren `"`macval(ren)'"'
    return local filename `"`macval(given)'"'
    return scalar nobs = _N
    return scalar nvars = c(k)
end

program define _sv_run_python, rclass
    args using is_rds clear
    tempfile dtafile pystub objfile renfile errfile
    * forward slashes work on every platform, and an apostrophe is escaped
    local given `"`macval(using)'"'
    foreach m in using dtafile objfile renfile errfile {
        local `m' = subinstr(`"`macval(`m')'"', char(92), "/", .)
        local `m' = subinstr(`"`macval(`m')'"', char(39), char(92) + char(39), .)
    }
    local dtaq `"`macval(dtafile)'"'
    local dtafile = subinstr(`"`macval(dtafile)'"', char(92), "", .)

    * -python script- refuses any file whose name does not end in .py, and
    * -tempfile- hands back an extensionless name, so borrow the temp name and
    * add the suffix.  (Rscript has no such rule, hence only Python needs it.)
    local pyscript `"`pystub'.py"'

    * The Python is written to a temp .py and run with -python script-, because
    * a -python: ... end- block cannot be used inside a program.  pyreadr reads
    * the R file and pyreadstat writes the .dta.
    tempname fh
    qui file open `fh' using "`pyscript'", write text replace
    file write `fh' "import sys" _n
    file write `fh' "try:" _n
    file write `fh' "    import pyreadr, pyreadstat" _n
    file write `fh' "except ImportError as e:" _n
    file write `fh' "    print('importr: missing library -- ' + str(e))" _n
    file write `fh' "    sys.exit(0)" _n
    file write `fh' `"src = '`macval(using)''"' _n
    file write `fh' `"out = '`macval(dtaq)''"' _n
    file write `fh' "try:" _n
    if `is_rds' {
        file write `fh' "    df = pyreadr.read_r(src)[None]" _n
    }
    else {
        * First data frame by name, the same rule as the R bridge
        file write `fh' "    res = pyreadr.read_r(src)" _n
        file write `fh' "    pick = sorted(k for k in res.keys() if k is not None)[0]" _n
        file write `fh' "    df = res[pick]" _n
        file write `fh' `"    open('`macval(objfile)'', 'w', encoding='utf-8').write(pick)"' _n
    }
    * the same name rules as the R bridge
    file write `fh' "    import re" _n
    file write `fh' "    res = '_all _b byte _coef _cons double float if in int long _n _N _pi _pred _rc _skip strL using with'.split()" _n
    file write `fh' "    old = [str(c) for c in df.columns]" _n
    file write `fh' "    new = [re.sub(r'\W', '_', c) for c in old]" _n
    file write `fh' "    new = [('_' + c if (not c or c[0].isdigit() or c in res or re.fullmatch('str[0-9]+', c)) else c)[:32] for c in new]" _n
    file write `fh' "    kept = [n for i, n in enumerate(new) if n == old[i] and n not in old[:i]]" _n
    file write `fh' "    for i in range(len(new)):" _n
    file write `fh' "        k, base = 1, new[i]" _n
    file write `fh' "        while (new[i] != old[i] and new[i] in kept + res) or new[i] in new[:i]:" _n
    file write `fh' "            k += 1" _n
    file write `fh' "            new[i] = base[:31 - len(str(k))] + '_' + str(k)" _n
    file write `fh' "    df.columns = new" _n
    file write `fh' "    ren = [n + ' (' + o + ')' for n, o in zip(new, old) if n != o]" _n
    file write `fh' "    labs = [o[:80] if n != o else '' for n, o in zip(new, old)]" _n
    file write `fh' `"    if ren: open('`macval(renfile)'', 'w', encoding='utf-8').write('\n'.join(ren) + '\n')"' _n
    file write `fh' "    pyreadstat.write_dta(df, out, column_labels=labs)" _n
    file write `fh' "except Exception as e:" _n
    file write `fh' "    print('importr: conversion failed -- ' + str(e))" _n
    file write `fh' `"    open('`macval(errfile)'', 'w', encoding='utf-8').write(' '.join(str(e).split()) + '\n')"' _n
    file close `fh'

    cap noisily python script "`pyscript'"
    cap erase "`pyscript'"

    * after an error Python can leave a file that it did not finish
    local errfile = subinstr(`"`macval(errfile)'"', char(92), "", .)
    _sv_read_object `"`errfile'"'
    mata: st_local("pmsg", st_global("r(object)"))
    c_local sv_pmsg `"`macval(pmsg)'"'
    cap confirm file "`dtafile'"
    if _rc | `"`macval(pmsg)'"' != "" {
        di as err "importr: the Python bridge did not produce a dataset."
        di as txt "  It needs pyreadr (to read the R file), pandas (which pyreadr"
        di as txt "  requires), and pyreadstat (to write the .dta)."
        _sv_pip_hint
        exit 198
    }

    preserve
    use "`dtafile'", `clear'
    restore, not
    * the data did not come from the temporary file as far as the user is
    * concerned: save and describe should not name it
    global S_FN ""
    global S_FNDATE ""
    _sv_read_object `"`objfile'"'
    if `"`r(object)'"' != "" return local object `"`r(object)'"'

    local renfile = subinstr(`"`macval(renfile)'"', char(92), "", .)
    mata: st_local("ren", fileexists(st_local("renfile")) ? invtokens(cat(st_local("renfile"))', ", ") : "")
    c_local sv_ren `"`macval(ren)'"'
    return local filename `"`macval(given)'"'
    return scalar nobs = _N
    return scalar nvars = c(k)
end

program define _sv_report
    args file object
    di as smcl _n "{text}Successfully imported {res}`file'{text}."
    if `"`object'"' != "" di as txt "Object: " as res `"`object'"'
    di as txt "Obs: " as res _N "  Vars: " as res c(k)
end

* Read the object name a bridge wrote (empty when there is none, as for .rds).
program define _sv_read_object, rclass
    args fn
    capture confirm file `"`fn'"'
    if _rc exit
    tempname fh
    file open `fh' using `"`fn'"', read text
    file read `fh' line
    file close `fh'
    return local object `"`macval(line)'"'
end

* How to install the Python libraries.  -python pip- is not a Stata command,
* so show the pip command for the interpreter Stata uses, to run in a terminal.
program define _sv_pip_hint
    capture quietly python query
    local exe `"`r(execpath)'"'
    di as txt _n "  To install pyreadr, pyreadstat and pandas, run this in a terminal (not in Stata):"
    if `"`exe'"' != "" {
        di as txt `"    "`exe'" -m pip install pyreadr pyreadstat pandas"'
    }
    else {
        di as txt "    python3 -m pip install pyreadr pyreadstat pandas"
        di as smcl "  using the Python that Stata is set to use (see {help python})."
    }
end
