# Final Project - Progress Report

## Proposal Title: 

**Effects of dietary yeast cell supplementation on broiler jejunal gene expression**

## General Information

- **Author**: Md. Rafiqul Islam
- **Date**: 2026-11-29
- **Environment**: OSC via VS Code
- **Working Directory**: `/fs/ess/PAS3493/people/islam300/FP`

## 1. Script overview and progress

My question is whether dietary yeast cell wall extract changes jejunal gene expression, especially those genes involved in intestinal function and immunity. The [sample sheet](../metadata/samples.tsv) identifies the eight single-end libraries by accession, diet, and pool. I will use each RNA pool as one replicate. The three birds contributing to a pool share a single expression measurement.

| Script | Status | Inputs, purpose, and expected output |
| --- | --- | --- |
| [download_reads.sh](../scripts/download_reads.sh) | Written | Reads ENA URLs and checksums from the sample sheet and saves eight verified FASTQ files in data/fastq/. |
| [fastqc.sh](../scripts/fastqc.sh) | Written | Examines one raw FASTQ per batch job and writes an HTML report and a ZIP file to results/fastqc_raw/. |
| [trimgalore.sh](../scripts/trimgalore.sh) | Written | Trims adapters and low-quality ends from one single-end library and runs FastQC on the trimmed reads in results/trimmed/. |
| scripts/prepare_reference.sh | Planned | Download the GRCg7b genomic FASTA and matching GTF for RefSeq assembly `GCF_016699485.2` into `data/ref/`. |
| scripts/star_index.sh | Planned | Build one STAR genome index using the genome sequence and annotated splice junctions. |
| scripts/star_align.sh | Planned | Align one trimmed single-end FASTQ per job. Use STAR GeneCounts to write a gene-count table and an alignment summary for each pool under `results/star/`. |
| scripts/multiqc.sh | Planned | Combine FastQC, Trim Galore, and STAR reports to compare read quality, trimming losses, and alignment rates across pools. |
| scripts/differential_expression.R | Planned | Assemble STAR counts into a gene-by-pool matrix, fit a DESeq2 model with diet as the predictor, and export gene-level results and PCA coordinates. |
| analysis/report.qmd | Planned | Render an HTML report with quality summaries, expression differences, and interpretation. |

I followed the Week 7 Bash scripting and Week 10 Slurm examples for the structure of my download script. I adapted it to read the accession, URL, and checksum for each library from my ENA sample sheet. I downloaded each FASTQ to a temporary file and gave it its final name only after the checksum matched. I also added a check to skip files that were already verified, so I could rerun the job and recover a missing sample without downloading the whole dataset again. 

Then, I ran the download, raw FastQC, and trimming scripts on OSC. FastQC initially failed to start for control pool 1. So, I retried that sample and confirmed that its job finished successfully. All eight libraries produced trimming reports. Across libraries, 0.1–0.3% of reads were removed because they fell below the 20-base length cutoff. STAR alignment and downstream analyses are planned.


## 2. To-do list

- Compare the raw and post-trimming FastQC reports for adapter content and per-base quality.

- Download the genome FASTA and matching GTF, verify their checksums and sequence names, and build the STAR index.

- Align one pool as a pilot and inspect its gene counts and alignment log. Run the remaining seven pools and use MultiQC to compare unique, multiple, and unmapped read percentages.

- Confirm library strandedness from the library preparation method and check that it agrees with the STAR output. Select the appropriate count column, remove the four summary rows, and match genes by ID across all eight files.

- Match count-matrix columns to the sample-sheet accessions and plot the pools by PCA. Run DESeq2 and report the yeast-versus-control log2 fold changes and adjusted p-values.

- Render the Quarto report, document software versions, and complete the commands in the protocol as each script is written.

## 3. Response to proposal feedback

**Alignment and gene counts:** Following the interview feedback to use STAR, I revised the workflow to align the trimmed reads to the chicken reference genome. I plan to use STAR’s built-in GeneCounts option because my research question compares expression at the gene level. This produces one count table per pool for DESeq2.

**Item 4, R analysis:** I will use DESeq2 with the design `~ diet` and control as the reference. A positive log2 fold change will indicate higher estimated expression in the yeast group. I will report all tested genes and summarize those with a Benjamini–Hochberg adjusted p-value below 0.05.

**Item 4, protocol and shell scripts:** The [protocol](protocol.md) contains the commands for running and checking the scripts already written. The shell scripts contain their Slurm settings, error handling, and logging. 

**Item 5, uncertainties.** Choosing the wrong STAR count column could give inaccurate gene counts. I will verify the library strandedness before constructing the count matrix. I will also check that each count file matches the correct diet in the sample sheet. With four pools per diet, I will examine variation among pools and the uncertainty of estimated effects, especially if few genes pass the adjusted p-value threshold. Pooling limits my ability to assess variation among the three birds within each pool.
