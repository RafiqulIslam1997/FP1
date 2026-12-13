#!/bin/bash
#SBATCH --account=PAS3493
#SBATCH --job-name=rrna_reference
#SBATCH --time=00:30:00
#SBATCH --cpus-per-task=1
#SBATCH --mem=4G
#SBATCH --output=logs/rrna_reference-%j.out

set -euo pipefail

# Download the SortMeRNA reference database collection
# and extract the default rRNA reference FASTA file.
#
# Usage:
# sbatch scripts/prepare_rrna_reference.sh data/ref/rrna

# Obtain the output directory from the command-line argument.
outdir=${1:?Supply the rRNA reference directory}

# Define the database source and reference filename.
url="https://github.com/biocore/sortmerna/releases/download/v4.3.4/database.tar.gz"
reference="smr_v4.3_default_db.fasta"

# Keep the rRNA reference separate from the chicken genome.
mkdir -p "$outdir"
cd "$outdir"

echo "Starting rRNA reference preparation at $(date)"

# Download to a temporary file so an interrupted download
# is not mistaken for a complete database archive.
if [[ ! -s database.tar.gz ]]; then

    echo "Downloading SortMeRNA reference databases"

    wget --no-verbose --tries=3 --timeout=60 \
        -O database.tar.gz.part "$url"

    # Check archive integrity before assigning its final name.
    gzip -t database.tar.gz.part

    mv database.tar.gz.part database.tar.gz

else

    echo "Existing database archive found"

fi

# Confirm that the archive is readable.
tar -tzf database.tar.gz > database_contents.txt

# Identify the exact location of the default reference
# inside the downloaded archive.
member=$(awk -F '/' -v ref="$reference" \
    '$NF == ref {print}' database_contents.txt)

# Stop if the expected database is missing or duplicated.
if [[ -z "$member" || "$member" == *$'\n'* ]]; then
    echo "Expected one default rRNA database in archive" >&2
    exit 1
fi

# Extract only the default reference to avoid storing
# unnecessary copies of alternative databases.
tar -xOzf database.tar.gz "$member" > "$reference.part"

# Verify that the extracted file contains FASTA sequences.
test -s "$reference.part"
grep -q '^>' "$reference.part"

mv "$reference.part" "$reference"

# Record the number of reference sequences and file size.
echo "Number of rRNA reference sequences:"
grep -c '^>' "$reference"

echo "Reference file size:"
ls -lh "$reference"

# Record a checksum for future reproducibility checks.
sha256sum "$reference" > reference.sha256

echo "Successfully finished prepare_rrna_reference.sh at $(date)"