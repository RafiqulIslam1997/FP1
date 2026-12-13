#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=1
#SBATCH --output=logs/fastqc-%j.out

set -euo pipefail

# Assess one raw FASTQ. FastQC writes an HTML report and a ZIP of its data.
# Usage: sbatch scripts/fastqc.sh <reads.fastq.gz> <output_directory>

# Validate the input before starting the container.
reads=${1:?Supply one FASTQ}
outdir=${2:?Supply the FastQC output directory}
[[ -s "$reads" ]] || { echo "Missing or empty FASTQ: $reads" >&2; exit 1; }
mkdir -p "$outdir"

# Use the dedicated FastQC 0.12.1 Singularity image obtained from Seqera Containers.
image=oras://community.wave.seqera.io/library/fastqc:0.12.1--a74c1c66ecc610d5

# Confirm that standalone FastQC is available and record its version.
echo "Starting raw FastQC on $reads at $(date)"
apptainer exec "$image" fastqc --version

# Keep raw reports separate from the reports generated during trimming.
apptainer exec "$image" fastqc --outdir "$outdir" "$reads"

# Check the reports for this accession so another sample cannot mask a failure.
sample=$(basename "$reads" .fastq.gz)
test -s "$outdir/${sample}_fastqc.html"
test -s "$outdir/${sample}_fastqc.zip"

echo "Successfully finished fastqc.sh at $(date)"
