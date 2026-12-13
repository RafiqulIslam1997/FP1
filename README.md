# Final Project: Dietary yeast cell wall supplementation and gene expression in the broiler jejunum

**Md. Rafiqul Islam**

## Background

Yeast cell wall products (YCW) are prebiotics which are used in poultry as an alternative to antibiotic growth promoters (AGP). YCW can reduce pathogenic bacterial load, promote immunoglobulin production, prevent diseases by pro-inflammatory responses, and alter gut microbiota composition. However, the effects of YCW extract supplementation on the response of broiler chickens in terms of gut inflammatory pattern (CD3+, CD45+), gut whole-transcriptome profiling, animal performance, and gut morphology is lacking.

## Research Question

Does dietary yeast cell wall extract change jejunal gene expression in broilers, particularly genes involved in intestinal function and immunity?

## Goal

The original study looked at several outcomes, including feed conversion, gut morphology, immune markers, and gene expression. My final project focuses on the RNA sequencing part of that study. Particularly, I want to compare jejunal gene expression between the control and supplemented groups and examine whether any differences involve genes relevant to intestinal function or immunity.

## Brief Overview of the Project

This project reanalyzes eight 50-base single-end RNA-seq libraries from [Pascual et al. (2020)](https://doi.org/10.1186/s40104-020-00448-z), available under [PRJNA579994](https://www.ebi.ac.uk/ena/browser/view/PRJNA579994). Each diet has four independent RNA pools. Each pool combines RNA from three birds and contributes one observation to the analysis.

## Project Structure

Follow the [OSC protocol](doc/protocol.md) from a fresh clone. The [sample sheet](metadata/samples.tsv) lists run accessions, diet, pool, ENA URLs and MD5 checksums. The original reads are under `/fs/ess/PAS3493/people/islam300/FP/data/fastq/` on OSC. The protocol also downloads them independently.

| Stage | Script in `scripts/` | Main output |
| --- | --- | --- |
| Download and verify reads | [download_reads.sh](scripts/download_reads.sh) | `data/fastq/` |
| Assess raw read quality | [fastqc.sh](scripts/fastqc.sh) | `results/fastqc_raw/` |
| Trim adapters and low-quality ends, repeat FastQC | [trimgalore.sh](scripts/trimgalore.sh) | `results/trimmed/` |
| Verify and decompress the chicken genome and annotation | [prepare_reference.sh](scripts/prepare_reference.sh) | `data/ref/` |
| Build the GRCg7b genome index | [star_index.sh](scripts/star_index.sh) | `results/star_index/` |
| Align reads and count genes by pool | [star_align.sh](scripts/star_align.sh) | `results/star/<run>/` |
| Summarize quality and alignment across pools | [multiqc.sh](scripts/multiqc.sh) | `results/multiqc/` |
| Prepare the rRNA database | [prepare_rrna_reference.sh](scripts/prepare_rrna_reference.sh) | `data/ref/rrna/` |
| Screen trimmed reads for rRNA | [sortmerna.sh](scripts/sortmerna.sh) | `results/sortmerna/<run>/` |
| Realign retained reads and repeat MultiQC | [star_align.sh](scripts/star_align.sh) and [multiqc.sh](scripts/multiqc.sh) | `results/star_rrna_filtered/` and `results/multiqc_rrna_filtered/` |
| Compare diets and calculate PCA coordinates | [differential_expression.R](scripts/differential_expression.R) | `results/deseq2/` |

The [Quarto source](analysis/report.qmd) reads both sets of STAR logs, SortMeRNA summaries and DESeq2 outputs. Download [report.html](analysis/report.html) and open it in a browser to view the self-contained report. Slurm logs go to `logs/`. Git excludes the data, intermediate results and logs. The [proposal](doc/proposal.md) and [progress report](doc/progress-report.md) describe earlier milestones.

## What changed after rRNA filtering?

SortMeRNA matched 36.38% of reads in control pool 4 and 44.02% in yeast pool 4, compared with 1.47–2.14% in the other six libraries. Unique mapping rose from 59.59% to 93.37% and from 51.95% to 92.47% in the two affected pools. These percentages use the reads entering each alignment as the denominator. Both pools still had lower gene-assigned read counts and high PC1 scores. I retained all eight pools.

## Differential expression

I analyzed reverse-stranded STAR counts (column 4) after rRNA filtering. DESeq2 estimated the yeast-versus-control contrast using `~ diet`. Among 19,490 genes with adjusted P values, two showed higher expression at a 5% false discovery rate. No gene showed significantly lower expression.

| Gene | Yeast/control fold change | Adjusted P |
| --- | ---: | ---: |
| CYP2C23b | 2.37 | 4.81 × 10⁻⁸ |
| TTC9 | 2.53 | 0.0334 |

For both genes, every yeast pool had a higher normalized count than every control pool. The diets overlapped in the PCA. With four pooled observations per diet, this analysis cannot resolve individual bird variation or establish a change in immune function.

## Use of generative AI

I used ChatGPT to troubleshoot and revise OSC commands and Bash scripts. I ran the analysis on OSC and rendered the report in Positron. I used the [course materials](https://cfaes-bioinfo.github.io/pracs-au26/) for the workflow and obtained the dedicated FastQC and SortMeRNA image addresses from Seqera Containers.
