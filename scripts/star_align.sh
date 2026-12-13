#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --job-name=star_align
#SBATCH --time=02:00:00
#SBATCH --cpus-per-task=8
#SBATCH --mem=32G
#SBATCH --output=logs/star_align-%j.out

set -euo pipefail

# Align one trimmed single-end FASTQ and generate gene-level counts.
# Usage: sbatch scripts/star_align.sh <STAR index dir> <trimmed FASTQ> <sample output dir>

index_dir=${1:?Supply the STAR index directory}
reads=${2:?Supply one trimmed FASTQ}
outdir=${3:?Supply the sample output directory}

[[ -s "$index_dir/Genome" ]] || { echo "Missing STAR index: $index_dir" >&2; exit 1; }
[[ -s "$index_dir/geneInfo.tab" ]] || { echo "Missing gene annotation in index" >&2; exit 1; }
[[ -s "$reads" ]] || { echo "Missing or empty FASTQ: $reads" >&2; exit 1; }

if [[ -e "$outdir" ]]; then
    echo "Output already exists: $outdir. Inspect it before rerunning." >&2
    exit 1
fi

# Use the same STAR release for indexing and alignment.
module load star/2.7.10b
echo "STAR version: $(STAR --version)"
echo "Input FASTQ: $reads"
echo "Index: $index_dir"
echo "Started: $(date)"

# Keep an incomplete run separate from the final sample directory.
workdir="${outdir}.running-${SLURM_JOB_ID}"
mkdir -p "$(dirname "$outdir")"
mkdir "$workdir"

# Request gene counts without storing large alignment files.
STAR \
    --runMode alignReads \
    --runThreadN "$SLURM_CPUS_PER_TASK" \
    --genomeDir "$index_dir" \
    --readFilesIn "$reads" \
    --readFilesCommand zcat \
    --quantMode GeneCounts \
    --outSAMtype None \
    --outFileNamePrefix "$workdir/"

# Check for the final alignment summary and gene rows beyond the four summary rows.
test -s "$workdir/Log.final.out"
test -s "$workdir/ReadsPerGene.out.tab"
awk 'END {exit (NR <= 4)}' "$workdir/ReadsPerGene.out.tab"

# Publish only validated output and leave failed jobs separate for inspection.
mv -T "$workdir" "$outdir"
echo "Output: $outdir"
echo "Successfully finished star_align.sh at $(date)"
