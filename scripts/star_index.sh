#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --job-name=star_index
#SBATCH --time=04:00:00
#SBATCH --cpus-per-task=8
#SBATCH --mem=48G
#SBATCH --output=logs/star_index-%j.out

set -euo pipefail

# Build a STAR genome index for the 50-base single-end chicken RNA-seq data.
# Usage: sbatch scripts/star_index.sh <genome.fna> <annotation.gtf> <index_dir>

genome=${1:?Supply the genome FASTA}
annotation=${2:?Supply the matching GTF}
index_dir=${3:?Supply the output index directory}

[[ -s "$genome" ]] || { echo "Missing or empty FASTA: $genome" >&2; exit 1; }
[[ -s "$annotation" ]] || { echo "Missing or empty GTF: $annotation" >&2; exit 1; }

if [[ -e "$index_dir" ]]; then
    echo "Index directory already exists: $index_dir" >&2
    exit 1
fi

# Use the same STAR release for indexing and alignment.
module load star/2.7.10b
echo "STAR version: $(STAR --version)"
echo "Genome: $genome"
echo "Annotation: $annotation"
echo "Started: $(date)"

# Build in a job-specific directory so incomplete files stay separate.
build_dir="${index_dir}.building-${SLURM_JOB_ID}"
mkdir -p "$(dirname "$index_dir")"
mkdir "$build_dir"

# For 50-base reads, use a splice-junction overhang of 49 bases.
STAR \
    --runMode genomeGenerate \
    --runThreadN "$SLURM_CPUS_PER_TASK" \
    --genomeDir "$build_dir" \
    --genomeFastaFiles "$genome" \
    --sjdbGTFfile "$annotation" \
    --sjdbOverhang 49 \
    --outFileNamePrefix "logs/star_index-${SLURM_JOB_ID}."

# Confirm that STAR wrote the main index files and annotated splice junctions.
for file in Genome SA SAindex genomeParameters.txt geneInfo.tab sjdbList.fromGTF.out.tab; do
    if [[ ! -s "$build_dir/$file" ]]; then
        echo "Missing or empty STAR output: $file" >&2
        exit 1
    fi
done

# Publish only validated output and leave failed jobs separate for inspection.
mv -T "$build_dir" "$index_dir"
echo "Index saved in $index_dir"
echo "Successfully finished star_index.sh at $(date)"
