# Final Project - Progress Report

## Proposal Title: 

**Effects of dietary yeast cell wall supplementation on broiler jejunal gene expression**

## General Information

- **Author**: Md. Rafiqul Islam
- **Date**: 2026-11-29
- **Environment**: OSC via VS Code
- **Working Directory**: `/fs/ess/PAS3493/people/islam300/FP`

## 1. Script overview and progress

My question is whether dietary yeast cell wall extract changes jejunal gene expression, especially those genes involved in intestinal function and immunity. The [sample sheet](../metadata/samples.tsv) identifies the eight single-end libraries by accession, diet, and pool. I will use each RNA pool as one replicate. The three birds contributing to a pool share a single expression measurement.

| Script | Status | Inputs, purpose, and expected output |
| --- | --- | --- |
| [download_reads.sh](../scripts/download_reads.sh) | Completed | Reads ENA URLs and checksums from the sample sheet and saves eight verified FASTQ files in data/fastq/. |
| [fastqc.sh](../scripts/fastqc.sh) | Completed | Examines one raw FASTQ per batch job and writes an HTML report and a ZIP file to results/fastqc_raw/. |
| [trimgalore.sh](../scripts/trimgalore.sh) | Completed | Trims adapters and low-quality ends from one single-end library and runs FastQC on the trimmed reads in results/trimmed/. |
| scripts/prepare_reference.sh | Completed | Downloaded the GRCg7b genomic FASTA and matching GTF for RefSeq assembly `GCF_016699485.2` into `data/ref/`. |
| scripts/star_index.sh | Completed | I built the STAR genome index for the chicken GRCg7b assembly (GCF_016699485.2) using the matching RefSeq gene annotation. I verified that STAR generated the main index files and incorporated annotated splice junctions. |
| scripts/star_align.sh | Completed | I aligned all eight trimmed libraries to the chicken GRCg7b genome using STAR. Across the eight libraries, 51.95% to 91.98% of reads mapped uniquely. STAR generated a gene-count table for each library for downstream differential expression analysis with DESeq2. |
| scripts/multiqc.sh | Completed | All eight libraries passed FastQC checks for adapter content and per-base sequence quality before and after trimming. Trim Galore retained 99.74–99.94% of reads per library. STAR uniquely mapped 90.66–91.98% of reads in six libraries. Unique mapping was lower in control pool 4 (59.59%) and yeast pool 4 (51.95%), where 36.43% and 44.02% of reads, respectively, mapped to too many genomic loci. We will examine overrepresented sequences, gene-assigned read counts, and sample clustering to assess these two libraries before interpreting differential expression. |
| scripts/differential_expression.R | Planned | Assemble STAR counts into a gene-by-pool matrix, fit a DESeq2 model with diet as the predictor, and export gene-level results and PCA coordinates. |
| analysis/report.qmd | Planned | Render an HTML report with quality summaries, expression differences, and interpretation. |

I followed the Week 7 Bash scripting and Week 10 Slurm examples for the structure of my download script. I adapted it to read the accession, URL, and checksum for each library from my ENA sample sheet. I downloaded each FASTQ to a temporary file and gave it its final name only after the checksum matched. I also added a check to skip files that were already verified, so I could rerun the job and recover a missing sample without downloading the whole dataset again. 

Then, I ran the download, raw FastQC, and trimming scripts on OSC. FastQC initially failed to start for control pool 1. So, I retried that sample and confirmed that its job finished successfully. All eight libraries produced trimming reports. Across libraries, 0.1–0.3% of reads were removed because they fell below the 20-base length cutoff. Across all eight libraries, the median and lower-quartile Phred quality scores at base 50 were Q41 both before and after trimming. At position 39, the highest raw signal in FastQC’s Adapter Content module was below 0.13% in every library.


## 2. Remaining work as of December 12, 2026

- Review the two pool 4 libraries using overrepresented sequences, assigned reads and PCA.
- Confirm strandedness, choose the STAR count column and match gene IDs and run accessions.
- Run DESeq2, prepare the Quarto report and document the tested commands and software versions.
- Test the revised scripts and protocol from a fresh OSC clone.

## 3. Response to proposal feedback

**Alignment and gene counts:** Following the interview feedback to use STAR, I revised the workflow to align the trimmed reads to the chicken reference genome. I used STAR’s built-in GeneCounts option because my research question compares expression at the gene level. This produces one count table per pool for DESeq2.

**Item 4, R analysis:** I will use DESeq2 with the design `~ diet` and control as the reference. A positive log2 fold change will indicate higher estimated expression in the yeast group. I will report all tested genes and summarize those with a Benjamini–Hochberg adjusted p-value below 0.05.

**Item 4, protocol and shell scripts:** The [protocol](protocol.md) contains the commands for running and checking the scripts already written. The shell scripts contain their Slurm settings, error handling, and logging. 

**Item 5, uncertainties.** Choosing the wrong STAR count column could give inaccurate gene counts. I will verify the library strandedness before constructing the count matrix. I will also check that each count file matches the correct diet in the sample sheet. With four pools per diet, I will examine variation among pools and the uncertainty of estimated effects, especially if few genes pass the adjusted p-value threshold. Pooling limits my ability to assess variation among the three birds within each pool.


## 4. Response to checkpoint feedback (December 12, 2026)

- I added blank lines and explanatory comments to the shell scripts to improve readability. In particular, I explained how `mktemp` creates temporary download files, how MD5 checksums verify file integrity, and how `trap` removes incomplete downloads. 

- I replaced the Docker image in `fastqc.sh` with a dedicated FastQC 0.12.1 Singularity image obtained from Seqera Containers and successfully tested it on control pool 1 (SRR10358740). 

- I also simplified the protocol by moving job-monitoring commands to an introductory note. 

- Finally, I relocated the STAR genome index to `results/star_index/` to separate generated outputs from reference data and verified that the essential index files were present and nonempty.
