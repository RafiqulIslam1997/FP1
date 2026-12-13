# RNA-seq analysis of broiler jejunum on OSC

**Md. Rafiqul Islam | PLNTPTH 5006 | December 13, 2026**

This protocol compares jejunal gene expression in broilers fed a control diet or a diet supplemented with yeast cell wall extract. The [sample sheet](../metadata/samples.tsv) identifies eight 50-base single-end libraries from [BioProject PRJNA579994](https://www.ebi.ac.uk/ena/browser/view/PRJNA579994). Each library represents one RNA pool from three birds. The analysis uses four pools per diet.

## Before you begin

- **Project files:** The [GitHub repository](https://github.com/RafiqulIslam1997/FP1) contains the scripts, metadata and [Quarto source](../analysis/report.qmd). The [rendered report](../analysis/report.html) can be downloaded and opened in a browser.

- **OSC data location:** The original project is in `/fs/ess/PAS3493/people/islam300/FP/`. The raw FASTQs are in `/fs/ess/PAS3493/people/islam300/FP/data/fastq/`. Step 2 retrieves the same reads from ENA into your own working directory.

- **Software:** Use Bash on OSC with access to PAS3493, Git, Slurm, Apptainer, the STAR module, wget and standard GNU utilities. The batch scripts specify the software images or modules. Steps 13–14 use R and Quarto in Positron on an OSC compute node.

- **Job order:** Run Bash blocks from the project root. `sbatch` returns a job ID before the work finishes. Wait for all jobs in a block to finish successfully before checking their outputs or submitting dependent jobs. If a check fails, resolve it before continuing.

- **Optional monitoring:** Use `squeue -u "$USER"` for active jobs and `sacct -j JOB_ID --format=JobID,State,ExitCode` after completion, replacing `JOB_ID` with the number returned by Slurm. Look for `COMPLETED` and `0:0`. Each script writes a job-specific log under `logs/`.

## 1. Open the project and identify the eight libraries

The project root contains `README.md`, `scripts/`, `metadata/`, `analysis/` and `doc/`. Starting here keeps relative paths consistent across scripts. The setup block creates directories for files excluded from Git and reads sample accessions into a Bash array.

**First time running the workflow.** From your own writable OSC directory, clone the repository once. The example uses the folder name `FP1`. Choose an unused name if that folder already exists.

```bash
cd "/fs/ess/PAS3493/people/$USER" &&
    git clone https://github.com/RafiqulIslam1997/FP1.git FP1 &&
    cd FP1
```

**If you already have the repository**, open its top-level folder in Positron or change to it in Bash. For example, the author opens the existing project with the command below. Other users should use their own project location. Skip this block if you just cloned the repository.

```bash
cd /fs/ess/PAS3493/people/islam300/FP
```

**Run this setup block in either case:** Confirm that `pwd` shows your intended project directory first. Repeat this block after opening a new terminal to restore all workflow variables.

```bash
pwd
mkdir -p data/fastq data/ref results logs
sheet=metadata/samples.tsv
fastq_dir=data/fastq
assembly=GCF_016699485.2_bGalGal1.mat.broiler.GRCg7b
genome="data/ref/${assembly}_genomic.fna"
annotation="data/ref/${assembly}_genomic.gtf"
index_dir=results/star_index
rrna_ref=data/ref/rrna/smr_v4.3_default_db.fasta
filtered=results/star_rrna_filtered

cut -f1-3 "$sheet"
mapfile -t runs < <(awk -F '\t' 'NR > 1 && NF {print $1}' "$sheet")
printf 'Libraries: %s\n' "${#runs[@]}"
printf '%s\n' "${runs[@]}" | sort -u | wc -l
```

**Check:** Both counts should be eight. Confirm that control and yeast each have pools 1–4. When resuming, check existing outputs and continue at the first incomplete step. The STAR indexing, alignment and SortMeRNA scripts protect existing output directories. For a complete rerun, use a separate working copy.

## 2. Download and verify the raw FASTQ files

The download script reads the ENA URL and MD5 checksum for each accession. It verifies each temporary download before saving it under its final name. On a later run, it skips files that already match their checksums.

```bash
sbatch scripts/download_reads.sh "$sheet" "$fastq_dir"
```

**Check:** After completion, expect eight lines ending in OK.

```bash
awk -F '\t' -v dir="$fastq_dir" 'NR > 1 && NF {print $5 "  " dir "/" $1 ".fastq.gz"}' "$sheet" | md5sum --check
```

## 3. Assess raw read quality with FastQC

FastQC 0.12.1 examines the quality of each base position, adapter content and overrepresented sequences. These reports provide a baseline for evaluating trimming. Submit one job per library using the dedicated Seqera image specified in the script.

```bash
for run in "${runs[@]}"; do
    sbatch scripts/fastqc.sh "$fastq_dir/$run.fastq.gz" results/fastqc_raw
done
```

**Check:** After all jobs finish, expect eight HTML reports and eight ZIP files. Open the HTML reports to inspect quality trends. MultiQC will use the ZIP files in Step 8.

```bash
ls results/fastqc_raw/*_fastqc.html | wc -l
ls results/fastqc_raw/*_fastqc.zip | wc -l
```

## 4. Trim adapters and low-quality bases

Trim Galore processes each single-end FASTQ, removes adapter sequence and low-quality ends, and discards reads shorter than 20 bases. It runs FastQC again on the retained reads. The trimmed FASTQs serve as input for both the baseline alignment and rRNA screening.

```bash
for run in "${runs[@]}"; do
    sbatch scripts/trimgalore.sh "$fastq_dir/$run.fastq.gz" results/trimmed
done
```

**Check:** After completion, expect eight files in each count. Compare adapter content and per-base quality before and after trimming.

```bash
ls results/trimmed/*_trimmed.fq.gz | wc -l
ls results/trimmed/*_trimmed_fastqc.html | wc -l
ls results/trimmed/*_trimmed_fastqc.zip | wc -l
ls results/trimmed/*_trimming_report.json | wc -l
```

## 5. Prepare the chicken genome and gene annotation

The RefSeq FASTA supplies the chicken genome sequence. The matching GTF defines gene and exon locations. Using the same GRCg7b assembly for both files keeps the annotation coordinates consistent with the genome.

```bash
sbatch scripts/prepare_reference.sh data/ref
```

**Check:** The script verifies NCBI checksums before decompression. After completion, check both file sizes and confirm the GTF header identifies assembly GCF_016699485.2.

```bash
ls -lh "$genome" "$annotation"
head -n 4 "$annotation"
```

## 6. Build the STAR genome index

STAR uses the genome and annotated splice junctions to build a searchable index. Both alignment stages use this index so the reference remains constant when assessing rRNA filtering. For 50-base reads, the script sets the splice-junction overhang to 49 bases (read length minus one).

```bash
sbatch scripts/star_index.sh "$genome" "$annotation" "$index_dir"
```

**Check:** After completion, confirm nonempty index files and a positive splice-junction count.

```bash
ls -lh "$index_dir"/{Genome,SA,SAindex,genomeParameters.txt,geneInfo.tab}
wc -l "$index_dir/sjdbList.fromGTF.out.tab"
```

## 7. Align trimmed reads before rRNA filtering

This first STAR run establishes baseline mapping rates. STAR GeneCounts also generates one gene-count table per pool. Preserve the logs in `results/star/` for the before-and-after comparison in Quarto. Step 13 uses the counts from Step 11.

```bash
for run in "${runs[@]}"; do
    sbatch scripts/star_align.sh "$index_dir" \
        "results/trimmed/${run}_trimmed.fq.gz" "results/star/$run"
done
```

**Check:** Confirm that every library has a mapping summary and the same number of gene rows. Compare the input read counts with the trimming reports. Inspect the first table to see the four summary rows followed by gene IDs and three count columns.

```bash
head -n 8 "results/star/${runs[0]}/ReadsPerGene.out.tab"
for run in "${runs[@]}"; do
    echo "$run"
    grep -E 'Number of input reads|Uniquely mapped reads %|mapped to too many loci' "results/star/$run/Log.final.out"
    awk 'END {print "Gene rows:", NR - 4}' "results/star/$run/ReadsPerGene.out.tab"
done
```

## 8. Compare read quality and baseline mapping across pools

MultiQC combines the raw and post-trimming FastQC reports, Trim Galore summaries and initial STAR logs. Comparing libraries together helps identify unusual mapping patterns even when per-base quality is high. In the original analysis, both pool 4 libraries had unusually high percentages of reads mapping to too many loci. This observation motivated the rRNA screen.

```bash
sbatch scripts/multiqc.sh results results/multiqc "$sheet"
```

**Check:** After completion, verify the report and its source inventory.

```bash
ls -lh results/multiqc/multiqc_report.html
head results/multiqc/multiqc_report_data/multiqc_sources.txt
```

Open the HTML report. Confirm all eight runs are represented in the raw and trimmed FastQC, trimming and STAR summaries. Compare read retention, adapter content, per-base quality and mapping categories across pools.

## 9. Prepare the rRNA reference database

SortMeRNA compares reads with known ribosomal RNA sequences. The script downloads the [v4.3.4 database archive](https://github.com/biocore/sortmerna/releases/download/v4.3.4/database.tar.gz), extracts the default v4.3 FASTA and records a local SHA256 checksum for subsequent integrity checks.

```bash
sbatch scripts/prepare_rrna_reference.sh data/ref/rrna
```

**Check:** After completion, verify that the file still matches the locally recorded checksum. The original reference contained 73,977 sequences.

```bash
(cd data/ref/rrna && sha256sum -c reference.sha256)
grep -c '^>' "$rrna_ref"
```

## 10. Filter residual rRNA from all eight libraries

SortMeRNA 4.3.7 separates each trimmed FASTQ into reads matching the rRNA database and retained reads. Applying the same screen to every pool keeps preprocessing consistent across diets. The script verifies that the two counts sum to the input total and records the percentage matching rRNA in each `summary.tsv`.

```bash
for run in "${runs[@]}"; do
    sbatch scripts/sortmerna.sh "$run" "results/trimmed/${run}_trimmed.fq.gz" \
        "$rrna_ref" results/sortmerna
done
```

**Check:** After all jobs finish, confirm eight summaries and compare rRNA percentages.

```bash
ls results/sortmerna/*/summary.tsv | wc -l
awk 'FNR == 1 && NR != 1 {next} {print}' results/sortmerna/*/summary.tsv \
    > results/sortmerna/rrna_summary.tsv
cat results/sortmerna/rrna_summary.tsv
```

## 11. Realign retained reads and verify strandedness

STAR aligns the retained reads against the same index and writes the final gene counts to `results/star_rrna_filtered/`. To determine which counts to analyze, compare the totals in column 3 (forward) and column 4 (reverse) after excluding the four summary rows. The percentage below is the reverse count divided by the sum of the forward and reverse counts.

```bash
mkdir -p "$filtered"
for run in "${runs[@]}"; do
    sbatch scripts/star_align.sh "$index_dir" \
        "results/sortmerna/$run/${run}_retained.fq.gz" "$filtered/$run"
done
```

**Check:** After all jobs finish, check the gene rows and orientations. The first four lines are STAR summary categories. Column 4 accounted for 96.17–96.78% of the combined columns 3 and 4 in the original filtered analysis. Each file had 25,466 gene rows.

```bash
for run in "${runs[@]}"; do
    awk -v run="$run" 'NR>4 {f+=$3; r+=$4}
        END {if (f+r==0) exit 1; printf "%s  %d genes  %.2f%% reverse\n",run,NR-4,100*r/(f+r)}' \
        "$filtered/$run/ReadsPerGene.out.tab"
done
```

## 12. Compare mapping after rRNA filtering

The fourth argument directs MultiQC to the filtered STAR logs. The raw and trimmed quality reports are shared with Step 8. A separate output folder preserves both reports. Compare unique mapping and excessive multimapping across runs, remembering that the second alignment uses fewer input reads.

```bash
sbatch scripts/multiqc.sh results results/multiqc_rrna_filtered "$sheet" "$filtered"
```

After completion, check that the report contains all eight STAR libraries.

```bash
ls -lh results/multiqc_rrna_filtered/multiqc_report.html
grep 'star_rrna_filtered' results/multiqc_rrna_filtered/multiqc_report_data/multiqc_sources.txt
```


**Check:** In the completed analysis, 92.31–93.37% of the retained reads mapped uniquely across the eight libraries. Review any large departures alongside the per-pool SortMeRNA summaries.

## 13. Estimate differential expression with DESeq2

The R script matches each filtered count table to its sample accession and verifies gene identity and order. It fits a `~ diet` model to raw column 4 counts with control as the reference. Positive log2 fold changes indicate higher estimated expression in yeast-supplemented pools. The script uses a Wald test and a Benjamini–Hochberg adjusted P threshold of 0.05. It uses variance-stabilized expression for PCA.

Connect Positron to an OSC compute node. Open the project root and start R. The original analysis used R 4.6.1, DESeq2 1.54.0, ggplot2 4.0.4, knitr 1.52 and rmarkdown 2.32. Use the course R environment. If packages are missing, install them in the R Console before proceeding.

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

**Choose one execution method:** In the Positron R Console, confirm that `getwd()` is the project root, then run the script and inspect its outputs.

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


**Check:** The count matrix had 25,466 rows and eight columns. Of 19,490 genes with adjusted P values, *CYP2C23b* and *TTC9* passed the threshold. The statistical results and PCA files are inputs to the report.

## 14. Render the Quarto report

Quarto combines the analysis narrative with tables and figures generated from the saved outputs. It needs the original and filtered STAR logs, individual SortMeRNA summaries and DESeq2 results. The document embeds its resources so readers can open the HTML offline.

Open `analysis/report.qmd` in Positron and select **Render**. The report uses paths relative to the document directory. It reads output files from disk and checks that the significant genes match the written interpretation. If a rerun gives different results, review the inputs and text before updating the check.

If the Quarto CLI is available in the terminal, the equivalent command from the project root is:

```bash
quarto render analysis/report.qmd --to html
```

**Check:** Confirm that rendering finishes successfully and open the newly generated `analysis/report.html`. Check the mapping table, PCA, normalized counts, MA plot and comparison with the published genes. The committed HTML provides a snapshot for readers without OSC access.
