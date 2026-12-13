#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=4
#SBATCH --output=logs/trimgalore-%j.out

set -euo pipefail

# Remove adapter sequence and low-quality ends, then assess the trimmed reads.
# Usage: sbatch scripts/trimgalore.sh <reads.fastq.gz> <output_directory>

# Validate the input before starting the container.
reads=${1:?Supply one single-end FASTQ}
outdir=${2:?Supply the trimming output directory}
[[ -s "$reads" ]] || { echo "Missing or empty FASTQ: $reads" >&2; exit 1; }
mkdir -p "$outdir"


# Record the tool version to make trimming settings traceable.
image=oras://community.wave.seqera.io/library/trim-galore:2.3.0--a56e49e832976df4

echo "Starting single-end trimming on $reads at $(date)"
apptainer exec "$image" trim_galore --version

# Each pool has one read file. The course's paired-end arguments do not apply.
apptainer exec "$image" trim_galore \
    --cores "${SLURM_CPUS_PER_TASK:-1}" \
    --fastqc \
    --output_dir "$outdir" \
    "$reads"


# Check the reports for this accession so another sample cannot mask a failure.
sample=$(basename "$reads" .fastq.gz)
test -s "$outdir/${sample}_trimmed.fq.gz"
test -s "$outdir/${sample}_trimmed_fastqc.html"
test -s "$outdir/${sample}_trimmed_fastqc.zip"
test -s "$outdir/${sample}.fastq.gz_trimming_report.json"

echo "Successfully finished trimgalore.sh at $(date)"
