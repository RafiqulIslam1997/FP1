#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --time=01:00:00
#SBATCH --cpus-per-task=1
#SBATCH --output=logs/prepare_reference-%j.out

set -euo pipefail

# Download and verify the chicken GRCg7b genome and its matching GTF.
# Usage: sbatch scripts/prepare_reference.sh data/ref

outdir=${1:?Supply the reference output directory}
mkdir -p "$outdir"
cd "$outdir"

# Pin the genome and annotation to the same RefSeq assembly.
assembly="GCF_016699485.2_bGalGal1.mat.broiler.GRCg7b"
base_url="https://ftp.ncbi.nlm.nih.gov/genomes/all/GCF/016/699/485/$assembly"

genome="${assembly}_genomic.fna.gz"
annotation="${assembly}_genomic.gtf.gz"

echo "Preparing reference $assembly"
date

# Save NCBI's checksums and select the two exact files used in this project.
wget -nv -O md5checksums.txt.part "$base_url/md5checksums.txt"
mv md5checksums.txt.part md5checksums.txt

awk -v fasta="./$genome" -v gtf="./$annotation" \
    '$2 == fasta || $2 == gtf' md5checksums.txt > reference_checksums.md5

if [[ $(wc -l < reference_checksums.md5) -ne 2 ]]; then
    echo "Could not find both reference files in the NCBI checksum list." >&2
    exit 1
fi

# Keep an existing download if it already matches its published checksum.
for file in "$genome" "$annotation"; do
    checksum=$(awk -v name="./$file" '$2 == name {print $1}' reference_checksums.md5)


    if [[ -f "$file" ]] && printf '%s  %s\n' "$checksum" "$file" | md5sum --check --status; then
        echo "Verified existing file: $file"
    else
        echo "Downloading $file"
        wget -nv --tries=3 -O "$file.part" "$base_url/$file"
        printf '%s  %s\n' "$checksum" "$file.part" | md5sum --check
        mv "$file.part" "$file"
    fi
done

# Verify both compressed files together before preparing STAR's inputs.
md5sum --check reference_checksums.md5

# Write each uncompressed file to a temporary name until it is complete.
for file in "$genome" "$annotation"; do
    uncompressed="${file%.gz}"
    gzip -dc "$file" > "$uncompressed.part"
    test -s "$uncompressed.part"
    mv "$uncompressed.part" "$uncompressed"
done

# Record the assembly and annotation release in the Slurm log.
head -n 4 "${annotation%.gz}"
echo "Successfully finished prepare_reference.sh"
date
