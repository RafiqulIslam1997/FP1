# Reanalyzing broiler jejunum RNA-seq on OSC

Author: Md. Rafiqul Islam  
Checkpoint draft: November 28, 2026  
Working directory: `/fs/ess/PAS3493/people/islam300/FP`

This protocol covers the workflow through the Quarto report. Use Bash on OSC with access to PAS3493, Slurm, Apptainer, the STAR module, wget and standard GNU utilities. Run the blocks in order from the same terminal. Wait for each stage to finish successfully before checking outputs or starting dependent jobs. Stop if a check fails.

For optional monitoring, use `squeue -u "$USER"` while jobs run and `sacct -j JOB_ID --format=JobID,State,ExitCode` afterward. Expect COMPLETED and 0:0. Inspect the matching job ID in `logs/` if a job fails. Each job records its own output. Keep these checks separate from the analysis.

## 1. Start from a fresh clone

Use an unused test directory. If already in a fresh clone, skip this first block.

```bash
cd "/fs/ess/PAS3493/people/$USER" &&
    git clone https://github.com/RafiqulIslam1997/FP1.git FP_test &&
    cd FP_test
```

Confirm the working directory is the intended clone. The original raw data are in `/fs/ess/PAS3493/people/islam300/FP/data/fastq/`. The commands below download a separate verified copy. All paths below are relative to the clone.

```bash
pwd
mkdir -p data/fastq data/ref results logs
sheet=metadata/samples.tsv
fastq_dir=data/fastq
cut -f1-3 "$sheet"
mapfile -t runs < <(awk -F '\t' 'NR > 1 && NF {print $1}' "$sheet")
test "${#runs[@]}" -eq 8
printf '%s\n' "${runs[@]}" | sort -u | wc -l
```

Expect eight distinct runs with pools 1–4 in each diet. If you reconnect, return to the clone root and repeat the setup block to restore the variables.

## 2. Download and verify reads

```bash
sbatch scripts/download_reads.sh "$sheet" "$fastq_dir"
```

After completion, expect eight lines ending in OK.

```bash
awk -F '\t' -v dir="$fastq_dir" 'NR > 1 && NF {print $5 "  " dir "/" $1 ".fastq.gz"}' "$sheet" | md5sum --check
```

## 3. Assess raw read quality

Test the first run separately. The script uses the dedicated FastQC 0.12.1 Seqera image. Confirm the job log shows a FastQC version and both files below are nonempty before proceeding.

```bash
sbatch scripts/fastqc.sh "$fastq_dir/${runs[0]}.fastq.gz" results/fastqc_raw
```

After the pilot finishes, check its outputs.

```bash
ls -lh results/fastqc_raw/"${runs[0]}"_fastqc.{html,zip}
```


```bash
for run in "${runs[@]:1}"; do
    sbatch scripts/fastqc.sh "$fastq_dir/$run.fastq.gz" results/fastqc_raw
done
```

After completion, expect eight HTML reports and eight ZIP files.

```bash
ls results/fastqc_raw/*_fastqc.html | wc -l
ls results/fastqc_raw/*_fastqc.zip | wc -l
```

## 4. Trim reads and repeat FastQC

```bash
for run in "${runs[@]}"; do
    sbatch scripts/trimgalore.sh "$fastq_dir/$run.fastq.gz" results/trimmed
done
```

After completion, expect eight files in each count. Compare adapter content and per-base quality before and after trimming.

```bash
ls results/trimmed/*_trimmed.fq.gz | wc -l
ls results/trimmed/*_trimmed_fastqc.html | wc -l
ls results/trimmed/*_trimmed_fastqc.zip | wc -l
ls results/trimmed/*_trimming_report.json | wc -l
```

## 5. Prepare the chicken genome and annotation

```bash
sbatch scripts/prepare_reference.sh data/ref
```

The script verifies NCBI checksums before decompression. After completion, check both file sizes and confirm the GTF header identifies assembly GCF_016699485.2.

```bash
assembly=GCF_016699485.2_bGalGal1.mat.broiler.GRCg7b
genome="data/ref/${assembly}_genomic.fna"
annotation="data/ref/${assembly}_genomic.gtf"
ls -lh "$genome" "$annotation"
head -n 4 "$annotation"
```

## 6. Build the STAR index

Use STAR 2.7.10b with a splice-junction overhang of 49 for 50-base reads. The index is generated under `results/`. The script stops if the target directory already exists.

```bash
index_dir=results/star_index
sbatch scripts/star_index.sh "$genome" "$annotation" "$index_dir"
```

After completion, confirm nonempty index files and a positive splice-junction count.

```bash
ls -lh "$index_dir"/{Genome,SA,SAindex,genomeParameters.txt,geneInfo.tab}
wc -l "$index_dir/sjdbList.fromGTF.out.tab"
```

## 7. Align trimmed reads and count genes

Run control pool 1 first. Each alignment needs a new output directory.

```bash
pilot=SRR10358740
sbatch scripts/star_align.sh "$index_dir" "results/trimmed/${pilot}_trimmed.fq.gz" "results/star/$pilot"
```

After completion, compare input reads with the trimming report (25,048,349 in the original pilot). Expect four summary rows followed by gene IDs and three count columns.

```bash
cat "results/star/$pilot/Log.final.out"
head -n 8 "results/star/$pilot/ReadsPerGene.out.tab"
```

After confirming the pilot, submit the other seven pools.

```bash
for run in "${runs[@]}"; do
    [[ "$run" == "$pilot" ]] && continue
    sbatch scripts/star_align.sh "$index_dir" "results/trimmed/${run}_trimmed.fq.gz" "results/star/$run"
done
```

After completion, check for eight summaries and equal positive gene-row counts. Review both pool 4 libraries closely because they had lower unique mapping in the original run.

```bash
for run in "${runs[@]}"; do
    echo "$run"
    grep -E 'Number of input reads|Uniquely mapped reads %|mapped to too many loci' "results/star/$run/Log.final.out"
    awk 'END {print "Gene rows:", NR - 4}' "results/star/$run/ReadsPerGene.out.tab"
done
```

## 8. Summarize quality with MultiQC

```bash
sbatch scripts/multiqc.sh results results/multiqc "$sheet"
```

After completion, verify the report and its source inventory.

```bash
ls -lh results/multiqc/multiqc_report.html
head results/multiqc/multiqc_report_data/multiqc_sources.txt
```

Open the HTML report. Confirm all eight runs are represented in the raw and trimmed FastQC, trimming and STAR summaries. Compare read retention, adapter content, per-base quality and mapping categories across pools.

## 9. Prepare the rRNA reference

Keep the original STAR and MultiQC outputs for comparison. The reference script downloads the [SortMeRNA v4.3.4 archive](https://github.com/biocore/sortmerna/releases/download/v4.3.4/database.tar.gz) and extracts the default v4.3 database.

```bash
sbatch scripts/prepare_rrna_reference.sh data/ref/rrna
```

After completion, verify that the file still matches the locally recorded checksum. The original reference contained 73,977 sequences.

```bash
rrna_ref=data/ref/rrna/smr_v4.3_default_db.fasta
(cd data/ref/rrna && sha256sum -c reference.sha256)
grep -c '^>' "$rrna_ref"
```

## 10. Screen all eight libraries

SortMeRNA 4.3.7 processes each trimmed library separately. The script checks that matched and retained counts sum to the input count. Use a fresh output root for a new analysis. Existing sample directories are protected.

```bash
for run in "${runs[@]}"; do
    sbatch scripts/sortmerna.sh "$run" "results/trimmed/${run}_trimmed.fq.gz" \
        "$rrna_ref" results/sortmerna
done
```

After all jobs finish, confirm eight summaries and compare rRNA percentages.

```bash
ls results/sortmerna/*/summary.tsv | wc -l
awk 'FNR == 1 && NR != 1 {next} {print}' results/sortmerna/*/summary.tsv \
    > results/sortmerna/rrna_summary.tsv
cat results/sortmerna/rrna_summary.tsv
```

## 11. Realign the retained reads

Reuse the original index. The new output root keeps the original analysis available for the report.

```bash
index_dir=results/star_index
filtered=results/star_rrna_filtered
mkdir -p "$filtered"
for run in "${runs[@]}"; do
    sbatch scripts/star_align.sh "$index_dir" \
        "results/sortmerna/$run/${run}_retained.fq.gz" "$filtered/$run"
done
```

After all jobs finish, check the gene rows and orientations. The first four lines are STAR summary categories. Column 4 accounted for 96.17–96.78% of the combined columns 3 and 4 in the original filtered analysis. Each file had 25,466 gene rows.

```bash
for run in "${runs[@]}"; do
    awk -v run="$run" 'NR>4 {f+=$3; r+=$4}
        END {if (f+r==0) exit 1; printf "%s  %d genes  %.2f%% reverse\n",run,NR-4,100*r/(f+r)}' \
        "$filtered/$run/ReadsPerGene.out.tab"
done
```

## 12. Repeat MultiQC with the filtered STAR logs

The fourth argument selects the new STAR logs. The raw and trimmed FastQC reports and Trim Galore summaries remain the same.

```bash
sbatch scripts/multiqc.sh results results/multiqc_rrna_filtered "$sheet" "$filtered"
```

After completion, check that the report contains all eight STAR libraries.

```bash
ls -lh results/multiqc_rrna_filtered/multiqc_report.html
grep 'star_rrna_filtered' results/multiqc_rrna_filtered/multiqc_report_data/multiqc_sources.txt
```

## 13. Analyze gene counts in Positron

Connect Positron to an OSC compute node. Open the clone root and start R. The original analysis used R 4.6.1, DESeq2 1.54.0, ggplot2 4.0.4, knitr 1.52 and rmarkdown 2.32. Use the course R environment. If packages are missing, install them in the R Console before proceeding.

```r
needed <- c("ggplot2", "knitr", "rmarkdown")
missing <- setdiff(needed, rownames(installed.packages()))
if (length(missing)) install.packages(missing, repos = "https://cloud.r-project.org")
if (!requireNamespace("DESeq2", quietly = TRUE)) {
  if (!requireNamespace("BiocManager", quietly = TRUE))
    install.packages("BiocManager", repos = "https://cloud.r-project.org")
  BiocManager::install("DESeq2", ask = FALSE, update = FALSE)
}
```

Run in the R Console from the project root. The script reads the sample sheet and filtered STAR tables, checks their gene IDs and sample order, then fits the yeast-versus-control model using raw column 4 counts. Each RNA pool contributes one observation. The analysis uses a 5% Benjamini–Hochberg threshold and no additional fold-change cutoff.

```r
getwd()
source("scripts/differential_expression.R")
dim(counts_raw)
summary(res)
print(sig)
list.files("results/deseq2")
```

Alternatively, run this command once in a Bash terminal with the same R environment.

```bash
Rscript scripts/differential_expression.R metadata/samples.tsv results/star_rrna_filtered results/deseq2
```

The original analysis produced nine files, including raw and normalized counts, all and significant gene tables, sample QC, PCA coordinates and variance, a transformed matrix and session information.

## 14. Render the HTML report

Open `analysis/report.qmd` in Positron and select **Render**. The report uses paths relative to the document directory. It reads output files from disk and checks that the significant genes match the written interpretation. If a rerun gives different results, review the inputs and text before updating the check.

If the Quarto CLI is available in the terminal, the equivalent command from the project root is:

```bash
quarto render analysis/report.qmd --to html
```

Confirm that rendering finishes successfully and open the newly generated `analysis/report.html`. Check the mapping table, PCA, normalized counts, MA plot and comparison with the published genes. The committed HTML provides a snapshot for readers without OSC access.
