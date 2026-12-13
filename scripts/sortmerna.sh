#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --job-name=sortmerna
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=8
#SBATCH --mem=16G
#SBATCH --output=logs/sortmerna-%j.out

set -euo pipefail

# Submit from the project root after creating logs/.
# Usage: sbatch scripts/sortmerna.sh <run> <trimmed.fq.gz> <reference.fasta> <output_root>
# Each invocation processes one single-end library and preserves both read sets.
run=${1:?Supply the run accession}
reads=${2:?Supply the trimmed FASTQ.gz}
ref=${3:?Supply the rRNA reference FASTA}
root=${4:?Supply the output root}
image=oras://community.wave.seqera.io/library/sortmerna:4.3.7--89261459d04fce50
threads=${SLURM_CPUS_PER_TASK:?Submit this script with sbatch}

fail() {
    echo "ERROR: $*" >&2
    exit 1
}

[[ "$run" =~ ^SRR[0-9]+$ ]] || fail "Invalid accession: $run"
[[ -s "$reads" && "${reads##*/}" == "${run}_trimmed.fq.gz" ]] ||
    fail "Check input name, accession and file size: $reads"
[[ -s "$ref" ]] || fail "Missing reference: $ref"

# Use a separate workspace per job so concurrent runs cannot share read databases.
# Keep failed work for diagnosis and publish only validated results.
mkdir -p "$root"
final="$root/$run"
[[ ! -e "$final" ]] || fail "Output already exists: $final"
stage=$(mktemp -d "$root/.${run}.${SLURM_JOB_ID}.XXXXXX")
echo "Run: $run | Temporary directory: $stage | Threads: $threads"
echo "Image: $image"
echo "Reference: $ref"
apptainer exec "$image" sortmerna --version

# The input is gzipped, so SortMeRNA 4.3.7 compresses FASTQ outputs by default.
# Use distinct prefixes for reference matches and reads retained for STAR.
apptainer exec "$image" sortmerna \
    --ref "$ref" \
    --reads "$reads" \
    --workdir "$stage/work" \
    --threads "$threads" \
    --fastx \
    --aligned "$stage/rrna" \
    --other "$stage/retained"

# Allow either FASTQ suffix, but require exactly one file per category.
shopt -s nullglob
matches=("$stage"/rrna*.{fq,fastq}.gz)
others=("$stage"/retained*.{fq,fastq}.gz)
(( ${#matches[@]} == 1 && ${#others[@]} == 1 )) ||
    fail "Expected two compressed FASTQs. Inspect $stage"

# These Illumina FASTQs have four lines per record. Reading to EOF also
# checks gzip integrity. pipefail propagates decompression failures.
count_reads() {
    gzip -dc -- "$1" | LC_ALL=C awk '
        NR % 4 == 1 && substr($0,1,1) != "@" {exit 1}
        NR % 4 == 2 {n = length($0)}
        NR % 4 == 3 && substr($0,1,1) != "+" {exit 1}
        NR % 4 == 0 && length($0) != n {exit 1}
        END {if (NR % 4) exit 1; printf "%.0f\n", NR/4}
    '
}

input=$(count_reads "$reads")
hit=$(count_reads "${matches[0]}")
kept=$(count_reads "${others[0]}")
(( input > 0 && hit + kept == input )) ||
    fail "Read totals disagree: input=$input matched=$hit retained=$kept"

# Standard names let the next alignment step use the retained FASTQ directly.
mv -- "${matches[0]}" "$stage/${run}_rrna.fq.gz"
mv -- "${others[0]}" "$stage/${run}_retained.fq.gz"
awk -v run="$run" -v n="$input" -v h="$hit" -v k="$kept" 'BEGIN {
    print "run\tinput_reads\trRNA_matches\tretained_reads\trRNA_pct"
    printf "%s\t%d\t%d\t%d\t%.3f\n", run, n, h, k, 100*h/n
}' > "$stage/summary.tsv"

cat "$stage/summary.tsv"
mv -Tn -- "$stage" "$final"
[[ ! -d "$stage" ]] || fail "Destination already created by another job"
echo "Successfully finished sortmerna.sh for $run at $(date)"