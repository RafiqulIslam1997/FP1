#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --job-name=multiqc
#SBATCH --time=00:30:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --output=logs/multiqc-%j.out

set -euo pipefail

# Summarize raw FastQC, trimmed FastQC, Trim Galore, and STAR for eight pools.
# Usage: sbatch scripts/multiqc.sh results results/multiqc metadata/samples.tsv

indir=${1:?Supply the results directory}
outdir=${2:?Supply the MultiQC output directory}

sheet=${3:-metadata/samples.tsv}
# Optional fourth argument selects the STAR run without changing the original default.
star_dir=${4:-$indir/star}
echo "STAR directory: $star_dir"
# Filtered example: sbatch scripts/multiqc.sh results results/multiqc_rrna_filtered metadata/samples.tsv results/star_rrna_filtered
[[ -s "$sheet" ]] || { echo "Missing sample sheet: $sheet" >&2; exit 1; }

MULTIQC_CONTAINER=oras://community.wave.seqera.io/library/multiqc:1.35--562c547b518ebe20

echo "Starting MultiQC at $(date)"
echo "Input directory: $indir"
echo "Output directory: $outdir"
mkdir -p "$outdir"

# Build a list of the four expected reports for each sample.
reports=()

# Use the same accessions as the download step. Reject duplicates so each
# pool contributes exactly once to the combined QC report.
runs=$(awk -F '\t' '
    NR == 1 {if ($1 != "run") exit 1; next}
    NF {if ($1 !~ /^SRR[0-9]+$/ || seen[$1]++) exit 1; print $1; n++}
    END {if (!n) exit 1}
' "$sheet") || { echo "Check run IDs and header in $sheet" >&2; exit 1; }

while read -r run; do
    for file in \
        "$indir/fastqc_raw/${run}_fastqc.zip" \
        "$indir/trimmed/${run}_trimmed_fastqc.zip" \
        "$indir/trimmed/${run}.fastq.gz_trimming_report.json" \
        "$star_dir/${run}/Log.final.out"
    do
        if [[ ! -s "$file" ]]; then
            echo "Missing or empty input: $file" >&2
            exit 1
        fi
        reports+=("$file")
    done
done <<< "$runs"

echo "Input files: ${#reports[@]}"
apptainer exec "$MULTIQC_CONTAINER" multiqc --version

# Include parent directories to distinguish sample-specific STAR logs.
apptainer exec "$MULTIQC_CONTAINER" multiqc \
    --module fastqc \
    --module trim_galore \
    --module star \
    --require-logs \
    --dirs --dirs-depth 1 --outdir "$outdir" \
    --filename multiqc_report.html \
    --force \
    "${reports[@]}"

# Verify both the readable report and its source inventory.
test -s "$outdir/multiqc_report.html"
test -s "$outdir/multiqc_report_data/multiqc_sources.txt"

echo "Successfully finished multiqc.sh at $(date)"
