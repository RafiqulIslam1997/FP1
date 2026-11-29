#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=1
#SBATCH --output=logs/fastqc-%j.out
set -euo pipefail

# Assess one raw FASTQ. FastQC writes an HTML report and a ZIP of its data.
# Usage: sbatch scripts/fastqc.sh <reads.fastq.gz> <output_directory>
reads=${1:?Supply one FASTQ}
outdir=${2:?Supply the FastQC output directory}
[[ -s "$reads" ]] || { echo "Missing or empty FASTQ: $reads" >&2; exit 1; }
mkdir -p "$outdir"

image=docker://quay.io/biocontainers/fastqc:0.12.1--hdfd78af_0
echo "Starting raw FastQC on $reads at $(date)"
apptainer exec "$image" fastqc --version
apptainer exec "$image" fastqc --outdir "$outdir" "$reads"
sample=$(basename "$reads" .fastq.gz)
test -s "$outdir/${sample}_fastqc.html"
test -s "$outdir/${sample}_fastqc.zip"
echo "Successfully finished fastqc.sh at $(date)"
