#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=1
#SBATCH --output=logs/download-%j.out

set -euo pipefail

# Download the single-end reads listed in the project sample sheet.
# Usage: sbatch scripts/download_reads.sh metadata/samples.tsv data/fastq

sheet=${1:?Supply the sample sheet}
outdir=${2:?Supply the FASTQ directory}

[[ -s "$sheet" ]] || { echo "Missing or empty sample sheet: $sheet" >&2; exit 1; }
mkdir -p "$outdir"

echo "Starting download from $sheet at $(date)"

# Stage each download separately so incomplete files never appear as final FASTQs.
partial=''
# On exit, delete only the unfinished temporary download. The empty value
# protects verified files when the loop skips a run or finishes normally.
trap 'if [[ -n "$partial" ]]; then rm -f -- "$partial"; fi' EXIT

# Skip the header and read the five tab-separated fields in sample-sheet order.
while IFS=$'\t' read -r run diet pool url checksum; do
    output="$outdir/$run.fastq.gz"

    # A previous download is reusable only if its contents match the ENA checksum.
    if [[ -f "$output" ]] && printf '%s  %s\n' "$checksum" "$output" | md5sum --check --status; then
        echo "Verified existing file for $run"
        continue
    fi

    echo "Downloading $run ($diet pool $pool)"

    # mktemp creates a unique file beside the destination so the final rename
    # stays on the same filesystem and never exposes a partial FASTQ.
    partial=$(mktemp "$output.part.XXXXXX")
    wget --no-verbose --tries=3 --timeout=60 -O "$partial" "$url"
    printf '%s  %s\n' "$checksum" "$partial" | md5sum --check

    # A failed download or checksum exits before this rename.
    mv -- "$partial" "$output"
    partial=''
done < <(tail -n +2 "$sheet")

echo "Successfully finished download_reads.sh at $(date)"
