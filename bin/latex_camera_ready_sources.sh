#!/usr/bin/env bash
# Build the camera-ready version of a LaTeX paper.
#
# Run it from the root of the paper, which holds main.tex, its bibliography
# (main_biblatex.bib, processed by biber, or main_bibtex.bib, by bibtex) and
# the tikz/, figures/, algs/ and tabs/ directories. The sources are copied to
# 98-processed/, redacted, flattened into a single file without comments and
# compiled, and the bibliography is cut down to the cited entries. The result
# goes to 99_CameraReady/:
#   src/  the flattened main.tex, the bibliography, and the local files the
#         compilation read (class and style files, figures), nothing else;
#   pdf/  main.pdf, compiled from a copy of src/ alone.
# The last step compiles that copy without the files of the paper, the
# personal and site-local TeX trees (TEXMFHOME, TEXMFLOCAL) and the search
# paths of the environment, as a machine with a stock TeX distribution would.
# It fails on undefined references or citations, on bibliography errors, and
# if a page looks different from the compilation of the flattened sources; it
# warns if a page looks different from the compilation of the original ones.
#
# Completing a step checkpoints it in $CHECKPOINT_FILE and drops the
# checkpoints of the later steps, so a rerun resumes after the last success.
# Use --list to see the status of the steps, --from STEP to redo the pipeline
# from STEP, --only STEP for a single step, --fresh to redo everything.
#
# The engine is pdflatex; set LATEX_ENGINE=lualatex or xelatex to change it.
set -o nounset   # Treat unset variables as an error
set -o errexit   # Abort on the first failing command
set -o pipefail  # A pipeline fails if any of its commands fail
shopt -s nullglob  # A glob that matches no file expands to nothing
shopt -s inherit_errexit  # errexit holds inside $(...) too

readonly MAIN="main"
readonly PROCESSED="98-processed"
readonly CR_SRC="99_CameraReady/src"
readonly CR_PDF="99_CameraReady/pdf"
readonly VERIFY="$PROCESSED/verify"
readonly STRIPPED="${MAIN}_stripped_squeezed"
readonly CHECKPOINT_FILE=".camera_ready_done"
readonly ENGINE="${LATEX_ENGINE:-pdflatex}"
# Directories whose .tex files the main file may \input
readonly TEX_DIRS=(algs tabs tikz)
# Directories copied whole, following symbolic links (e.g. to generated plots)
readonly ASSET_DIRS=(figures)
# Text that should not survive in the camera-ready PDF (a warning only)
readonly LEFTOVER_MARKERS='TODO|blind review|working draft'

# Pipeline in execution order; each entry has a matching step_<name> function
readonly STEPS=(
    copy_sources
    redact
    fix_sources
    flatten
    check_packages
    build
    check_bibliography
    reduce_bib
    final_copy
    verify
)

die()  { echo "ERROR: $*" >&2; exit 1; }
warn() { echo "WARNING: $*" >&2; }

# Optional tools: a missing one skips its check
have() {
    command -v "$1" >/dev/null && return 0
    warn "$1 not found: skipping it"
    return 1
}

# cp FILES... into the directory $1; nothing to do when a glob matched nothing
cp_into() {
    local dest=$1
    shift
    (($#)) || return 0
    cp -- "$@" "$dest"
}

# No rc file, so that the result does not depend on this machine, and no
# prompt on an error
latexmk_build() {
    latexmk -norc "$LATEXMK_ENGINE" -recorder -interaction=nonstopmode \
        -halt-on-error -file-line-error "$@"
}

# Copy to $1 what the sources read besides their .tex files
copy_assets() {
    local dest=$1 dir
    mkdir -p "$dest/tikz"
    cp_into "$dest/tikz" tikz/*.pdf
    for dir in "${ASSET_DIRS[@]}"; do
        if [[ -d $dir ]]; then
            cp -RL -- "$dir" "$dest/"
        fi
    done
    # Local class and style files; the recorder file of the build tells
    # which ones are used
    cp_into "$dest" ./*.{cls,sty,clo,bst,bbx,cbx,lbx,dbx}
    cp -- "$BIB" "$dest/"
}

step_copy_sources() {
    # Start empty, so that no file of an earlier run survives
    rm -rf -- "$PROCESSED"
    copy_assets "$PROCESSED"
}

# latex_redacted.py drops \deleted{...} and keeps the text of \redacted{...}
# in the .tex files of one directory, not recursively
step_redact() {
    local dir
    latex_redacted.py -i "$PWD" -o "$PWD/$PROCESSED"
    for dir in "${TEX_DIRS[@]}"; do
        if [[ -d $dir ]]; then
            latex_redacted.py -i "$PWD/$dir" -o "$PWD/$PROCESSED/$dir"
        fi
    done
}

# Body in ( ) so the cd stays local to the step
step_fix_sources() (
    cd "$PROCESSED"
    echo "Removing BOM characters from source files"
    find . -type f -name "*.tex" -exec sed -i '1s/^\xEF\xBB\xBF//' {} +
    echo "Replacing custom input with plain input"
    find . -type f -name "*.tex" ! -name "cmds-main.tex" -exec sed -i \
        -e 's@\\includetab{\([^}]*\)}@\\input{\1}@g' \
        -e 's@\\includealg{\([^}]*\)}@\\input{\1}@g' {} +
)

step_flatten() (
    cd "$PROCESSED"
    echo "Removing comments, merging into single file, replacing standalone with graphics"
    latexpand --empty-comments "$MAIN.tex" \
        | sed -e '/^\s*%/d' \
              -e '/\\usepackage\[.*\]{standalone}/d' \
              -e 's|\\includestandalone|\\includegraphics|g' \
        | cat -s > "$STRIPPED.tex"
)

# Informational check: report problems but keep going
step_check_packages() (
    have LaTeXpkges.py || exit 0
    cd "$PROCESSED"
    LaTeXpkges.py --latex "$ENGINE" --bibtex "$BIB_ENGINE" --parallel \
        "$STRIPPED.tex" || true
)

step_build() (
    cd "$PROCESSED"
    latexmk -norc -C "$STRIPPED.tex"
    latexmk_build "$STRIPPED.tex"
)

# Informational checks: report problems but keep going
step_check_bibliography() (
    cd "$PROCESSED"
    if have checkcites; then
        echo "--------- Unused and undefined entries"
        checkcites --all --backend "$BIB_ENGINE" "$STRIPPED" || true
    fi
    if have biblatex_check.py; then
        echo "--------- Problems in the cited entries"
        # biblatex_check.py takes the cited keys from the \citation lines of
        # the .aux, which biblatex writes as \abx@aux@cite
        sed -n -e '/^\\citation{/p' \
               -e 's/^\\abx@aux@cite.*{\([^{}]*\)}$/\\citation{\1}/p' \
            "$STRIPPED.aux" > "$STRIPPED-citations.aux"
        biblatex_check.py -b "$BIB" -a "$STRIPPED-citations.aux" || true
    fi
)

# Keep the cited entries only; the verify step checks that no page of the PDF
# changes
step_reduce_bib() (
    local cited="$STRIPPED-cited.bib"
    cd "$PROCESSED"
    if [[ $BIB_ENGINE == biber ]]; then
        biber --output-format=bibtex --output-file="$cited" \
            --output-fieldcase=lower --output-indent=2 --output-align \
            "$STRIPPED.bcf"
    else
        bibexport -o "$cited" "$STRIPPED.aux"
    fi
    mv -- "$cited" "$BIB"
    echo "$BIB: $(grep -c '^@' "$BIB") entries"
)

# Print, relative to the build directory, the files under it that the build
# read according to the recorder file $1, except the files of the job itself
local_inputs() {
    awk -v job="$STRIPPED" '
        /^PWD / && dir == "" { dir = substr($0, 5) "/"; next }
        /^INPUT / {
            f = substr($0, 7)
            if (dir != "" && index(f, dir) == 1) f = substr(f, length(dir) + 1)
            sub(/^(\.\/)+/, "", f)
            if (f ~ /^\// || f ~ /^\.\.\// || index(f, job) == 1 || seen[f]++) next
            # latexpand inlined every \input; TeX also opens tikz/x.tex when
            # it looks for the graphics file tikz/x
            if (f ~ /\.tex$/) next
            print f
        }' "$1"
}

step_final_copy() {
    local fls="$PROCESSED/$STRIPPED.fls" f bst
    [[ -f $fls ]] || die "$fls not found: redo the build step"
    # Start empty, so that no file of an earlier run survives
    rm -rf -- "$CR_SRC"
    mkdir -p "$CR_SRC"
    cp -- "$PROCESSED/$STRIPPED.tex" "$CR_SRC/$MAIN.tex"
    cp -- "$PROCESSED/$BIB" "$CR_SRC/"
    while IFS= read -r f; do
        # A figure compiled from a source beside it (a standalone TikZ figure)
        if [[ $f == *.pdf && -f ${f%.pdf}.tex && ${f%.pdf}.tex -nt $f ]]; then
            die "$f is older than ${f%.pdf}.tex: rebuild it, then rerun with --fresh"
        fi
        mkdir -p -- "$CR_SRC/$(dirname -- "$f")"
        cp -- "$PROCESSED/$f" "$CR_SRC/$f"
    done < <(local_inputs "$fls")
    # bibtex does not appear in the recorder file: add its style if local
    if [[ $BIB_ENGINE == bibtex ]]; then
        bst=$(sed -n 's/^\\bibstyle{\(.*\)}$/\1/p' "$PROCESSED/$STRIPPED.aux" | head -n 1)
        if [[ -n $bst && -f $PROCESSED/$bst.bst ]]; then
            cp -- "$PROCESSED/$bst.bst" "$CR_SRC/"
        fi
    fi
    echo "Camera-ready sources in $CR_SRC:"
    (cd "$CR_SRC" && find . -type f | sed 's|^\./|  |' | sort)
}

# Fail on undefined references or citations, pending reruns and bibliography
# errors in the logs of the job $1; print the other warnings
check_logs() {
    local log=$1.log blg=$1.blg fatal
    fatal='undefined references|(Reference|Citation) .* undefined'
    fatal+='|reference format for label type .* undefined|Empty bibliography'
    fatal+='|Please \(re\)run|Please rerun|Rerun to get'
    echo "--------- Warnings in $log"
    grep -nE 'Warning|^Overfull' "$log" || echo "  none"
    if [[ -f $blg ]]; then
        echo "--------- Warnings in $blg"
        grep -nE 'WARN|ERROR|Warning--|error message' "$blg" || echo "  none"
    fi
    if grep -qE "$fatal" "$log" || grep -qsE 'ERROR|error message' "$blg"; then
        die "unresolved references or citations, or bibliography errors: see $log and $blg"
    fi
}

# Render the pages of the PDF $1 as $2/p-NN.pgm
render() {
    rm -rf -- "$2"
    mkdir -p "$2"
    pdftoppm -r 50 -gray "$1" "$2/p"
}

# Print the numbers of the pages whose renderings in $1 and $2 differ
differing_pages() {
    local -a a=("$1"/p-*) b=("$2"/p-*)
    local i
    if ((${#a[@]} != ${#b[@]})); then
        echo "all (${#a[@]} pages against ${#b[@]})"
        return
    fi
    for i in "${!a[@]}"; do
        cmp -s -- "${a[i]}" "${b[i]}" || printf '%s ' "$((i + 1))"
    done
}

step_verify() {
    local src="$VERIFY/src" orig="$VERIFY/original" pages="$VERIFY/pages"
    local empty="$PWD/$VERIFY/texmf-empty" ref="$PROCESSED/$STRIPPED.pdf"
    local dir diff hits count="?"
    [[ -f $ref ]] || die "$ref not found: redo the build step"
    rm -rf -- "$VERIFY" "$CR_PDF/$MAIN.pdf"
    mkdir -p "$empty"

    echo "--------- Compiling a copy of $CR_SRC alone"
    cp -R -- "$CR_SRC" "$src"
    (
        cd "$src"
        unset TEXINPUTS BIBINPUTS BSTINPUTS
        # max_print_line: no warning broken over two lines of the log
        export TEXMFHOME="$empty" TEXMFLOCAL="$empty" max_print_line=10000
        latexmk_build "$MAIN.tex" \
            || die "$CR_SRC does not compile on its own: see $src/$MAIN.log"
    )
    check_logs "$src/$MAIN"

    if have pdftoppm; then
        render "$ref" "$pages/processed"
        render "$src/$MAIN.pdf" "$pages/src"
        diff=$(differing_pages "$pages/processed" "$pages/src")
        [[ -z $diff ]] || die "pages of $src/$MAIN.pdf that differ from $ref: $diff"
        echo "Same pages as $ref"

        echo "--------- Compiling the original sources"
        copy_assets "$orig"
        cp_into "$orig" ./*.tex
        for dir in "${TEX_DIRS[@]}"; do
            if [[ -d $dir ]]; then
                cp -R -- "$dir" "$orig/"
            fi
        done
        (cd "$orig" && latexmk_build "$MAIN.tex")
        render "$orig/$MAIN.pdf" "$pages/original"
        diff=$(differing_pages "$pages/original" "$pages/src")
        if [[ -z $diff ]]; then
            echo "Same pages as the original sources"
        else
            warn "pages that differ from the original sources" \
                 "($orig/$MAIN.pdf): $diff"
            warn "expected where \\deleted, \\redacted or \\includestandalone" \
                 "apply; otherwise, look for an \\input{...} that ends a line" \
                 "inside a paragraph or a box: TeX adds two spaces there (the" \
                 "end of the file and the end of the line), latexpand one." \
                 "Ending that line with % makes the two agree."
        fi
    fi

    if have pdftotext; then
        hits=$(pdftotext -q "$src/$MAIN.pdf" - | grep -nE "$LEFTOVER_MARKERS") || true
        if [[ -n $hits ]]; then
            warn "text of the PDF that looks like a leftover:"
            printf '%s\n' "$hits" >&2
        fi
    fi

    mkdir -p "$CR_PDF"
    cp -- "$src/$MAIN.pdf" "$CR_PDF/"
    if command -v pdfinfo >/dev/null; then
        count=$(pdfinfo "$CR_PDF/$MAIN.pdf" | awk '/^Pages:/ {print $2}')
    fi
    echo "Camera-ready PDF: $CR_PDF/$MAIN.pdf ($count pages)"
}

usage() {
    cat <<EOF
Usage: ${0##*/} [OPTION]
Build the camera-ready sources and PDF of the paper in the current directory,
checkpointing each completed step in $CHECKPOINT_FILE so a rerun resumes after
the last success.

  -l, --list         list the steps in order with their checkpoint status
  -f, --from STEP    redo the pipeline starting at STEP (clears its
                     checkpoint and every later one)
  -o, --only STEP    run a single step, ignoring checkpoints (clears the
                     checkpoints of the later steps)
      --fresh        forget all checkpoints and run everything
  -h, --help         show this help
EOF
}

# Check the paper and the tools; set BIB, BIB_ENGINE and LATEXMK_ENGINE
setup() {
    local biblatex="${MAIN}_biblatex.bib" bibtex="${MAIN}_bibtex.bib" tool
    [[ -f $MAIN.tex ]] || die "no $MAIN.tex in $PWD: run ${0##*/} from the root of the paper"
    case $ENGINE in
        pdflatex) LATEXMK_ENGINE=-pdf ;;
        lualatex) LATEXMK_ENGINE=-lualatex ;;
        xelatex)  LATEXMK_ENGINE=-xelatex ;;
        *)        die "LATEX_ENGINE must be pdflatex, lualatex or xelatex, not $ENGINE" ;;
    esac
    # With both files, take the one the sources name
    if [[ -f $biblatex ]] && { [[ ! -f $bibtex ]] || grep -qs "${MAIN}_biblatex" ./*.tex; }; then
        BIB=$biblatex BIB_ENGINE=biber
    elif [[ -f $bibtex ]]; then
        BIB=$bibtex BIB_ENGINE=bibtex
    else
        die "found neither $biblatex nor $bibtex"
    fi
    echo "Bibliography: $BIB ($BIB_ENGINE)"
    for tool in latexpand latexmk latex_redacted.py "$ENGINE" "$BIB_ENGINE"; do
        command -v "$tool" >/dev/null || die "$tool not found"
    done
    if [[ $BIB_ENGINE == bibtex ]]; then
        command -v bibexport >/dev/null || die "bibexport not found"
    fi
}

is_done() {
    grep -qxF "$1" "$CHECKPOINT_FILE" 2>/dev/null
}

known_step() {
    local s
    for s in "${STEPS[@]}"; do
        [[ $s == "$1" ]] && return 0
    done
    echo "Unknown step: $1 (see --list)" >&2
    return 1
}

# Drop the checkpoints of $1 and every step after it
forget_from() {
    [[ -f $CHECKPOINT_FILE ]] || return 0
    local s keep=""
    for s in "${STEPS[@]}"; do
        [[ $s == "$1" ]] && break
        if is_done "$s"; then
            keep+="$s"$'\n'
        fi
    done
    printf '%s' "$keep" > "$CHECKPOINT_FILE"
}

# The later steps depend on the output of $1, so their checkpoints go
mark_done() {
    forget_from "$1"
    echo "$1" >> "$CHECKPOINT_FILE"
}

list_steps() {
    local s
    for s in "${STEPS[@]}"; do
        if is_done "$s"; then
            printf '[done] %s\n' "$s"
        else
            printf '[todo] %s\n' "$s"
        fi
    done
}

run_step() {
    echo "=========> $1"
    "step_$1"
}

from_step=""
only_step=""
while (($#)); do
    case $1 in
        -l|--list)  list_steps; exit 0 ;;
        -f|--from)  from_step=${2:?--from needs a step name}; shift ;;
        -o|--only)  only_step=${2:?--only needs a step name}; shift ;;
        --fresh)    rm -f "$CHECKPOINT_FILE" ;;
        -h|--help)  usage; exit 0 ;;
        *)          echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
    esac
    shift
done

setup

if [[ -n $only_step ]]; then
    known_step "$only_step"
    run_step "$only_step"
    mark_done "$only_step"
    exit 0
fi

if [[ -n $from_step ]]; then
    known_step "$from_step"
    forget_from "$from_step"
fi

for step in "${STEPS[@]}"; do
    if is_done "$step"; then
        echo "=========> $step (skipped: already done, redo with --from $step)"
        continue
    fi
    run_step "$step"
    mark_done "$step"
done

echo "All steps completed."
echo "A rerun now skips everything: use --fresh to redo all, --from STEP to redo part."
