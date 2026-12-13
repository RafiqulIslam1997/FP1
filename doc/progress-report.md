# Final project progress report

**Dietary yeast cell wall supplementation and gene expression in the broiler jejunum**

- **Author** — Md. Rafiqul Islam
- **Original checkpoint** — November 29, 2026
- **Final update** — December 13, 2026
- **Environment** — Ohio Supercomputer Center (OSC), VS Code and Positron
- **Project directory** — `/fs/ess/PAS3493/people/islam300/FP`

I investigated whether dietary yeast cell wall supplementation was associated with changes in jejunal gene expression in 42-day-old broilers. I reanalyzed eight single-end RNA-seq libraries from [Pascual et al. (2020)](https://doi.org/10.1186/s40104-020-00448-z). Each diet had four RNA pools, each containing equal amounts of RNA from three birds. I treated each pool as one biological replicate.

**Current status:** I completed the analysis and rendered the [HTML report](../analysis/report.html). Two genes, *CYP2C23b* and *TTC9*, showed significantly higher expression in the yeast group. The [protocol](protocol.md) contains the commands for reproducing the workflow.

## 1. Progress since the original checkpoint

By November 29, I had downloaded and verified the eight FASTQ files, assessed raw read quality and trimmed the reads. After the checkpoint, I completed the reference preparation, alignment, rRNA filtering, differential expression analysis and reporting.

| Script or document | Completed work |
| --- | --- |
| [download_reads.sh](../scripts/download_reads.sh) | Downloaded the eight FASTQ files listed in the [sample sheet](../metadata/samples.tsv) and verified each ENA MD5 checksum. |
| [fastqc.sh](../scripts/fastqc.sh) | Assessed raw read quality for each pool and saved the reports in `results/fastqc_raw/`. |
| [trimgalore.sh](../scripts/trimgalore.sh) | Trimmed adapters and low-quality bases, repeated FastQC and retained 99.74–99.94% of reads per library. |
| [prepare_reference.sh](../scripts/prepare_reference.sh) | Downloaded and verified the chicken GRCg7b genome and matching RefSeq annotation for assembly `GCF_016699485.2`. |
| [star_index.sh](../scripts/star_index.sh) | Built and verified the annotated STAR index, now stored in `results/star_index/`. |
| [prepare_rrna_reference.sh](../scripts/prepare_rrna_reference.sh) | Extracted the default SortMeRNA v4.3 reference containing 73,977 rRNA sequences and recorded its SHA256 checksum. |
| [sortmerna.sh](../scripts/sortmerna.sh) | Screened all eight trimmed libraries with SortMeRNA 4.3.7 and verified that matched and retained reads summed to the input for each pool. |
| [star_align.sh](../scripts/star_align.sh) | Aligned reads before and after rRNA filtering using the same index. Saved the two sets of alignment logs and gene-count tables in `results/star/` and `results/star_rrna_filtered/`. |
| [multiqc.sh](../scripts/multiqc.sh) | Summarized raw and trimmed read quality and generated separate reports for the two STAR runs. |
| [differential_expression.R](../scripts/differential_expression.R) | Validated the filtered STAR counts, compared diets with DESeq2 and exported gene-level results, sample quality measures and PCA coordinates. |
| [report.qmd](../analysis/report.qmd) | Rendered a self-contained HTML report with alignment comparisons, PCA, normalized expression by pool, an MA plot and a comparison with the published study. |

## 2. Investigation of low unique mapping

All eight libraries passed the FastQC checks for per-base quality and adapter content. In the initial STAR run, six libraries had unique mapping rates of 90.66–91.98%. Control pool 4 and yeast pool 4 had much lower rates and shared several overrepresented sequences. I screened all eight libraries for residual rRNA and realigned the retained reads.

| Library | Reads matching rRNA | Unique mapping before | Unique mapping after | Mapped to too many loci before | Mapped to too many loci after |
| --- | ---: | ---: | ---: | ---: | ---: |
| Control 4 (`SRR10358737`) | 36.38% | 59.59% | 93.37% | 36.43% | 0.52% |
| Yeast 4 (`SRR10358733`) | 44.02% | 51.95% | 92.47% | 44.02% | 0.60% |

Only 1.47–2.14% of reads in the other six libraries matched the rRNA reference. After filtering, unique mapping ranged from 92.31% to 93.37% across all eight libraries. Each percentage uses the reads submitted to that STAR run as its denominator. The decline in excessive multimapping suggests that residual rRNA contributed to the original pattern. Both pool 4 libraries still had fewer gene-assigned reads than the other pools within their diets.

Both pool 4 libraries had high scores on the first principal component. The dietary groups overlapped in the PCA. Differences in library quality may have contributed to this pattern, but PCA alone cannot establish the cause. I retained all eight pools in the analysis.

## 3. Differential expression and interpretation

The reverse orientation accounted for 96.17–96.78% of the combined forward and reverse counts after rRNA filtering. I removed the four STAR summary rows, used column 4 and confirmed that the gene IDs were unique and in the same order across libraries. I matched the count matrix columns to the sample sheet before fitting the DESeq2 model.

The matrix contained 25,466 genes and eight pools. Of the 19,505 genes with nonzero counts, 19,490 received adjusted P values. I used the design `~ diet`, with control as the reference, and applied the Benjamini–Hochberg procedure at a 5% false discovery rate.

| Gene | Log2 fold change | Yeast/control expression ratio | Adjusted P value |
| --- | ---: | ---: | ---: |
| *CYP2C23b* | 1.245 | 2.37 | 4.81 × 10⁻⁸ |
| *TTC9* | 1.341 | 2.53 | 0.0334 |

For both genes, every yeast pool had a higher normalized count than every control pool. No gene showed significantly lower expression in the yeast group. Pascual et al. also reported higher expression of these two genes. Their two other reported genes, *BHLHE41* and *STEAP4*, did not meet the significance threshold in this reanalysis. The reference genome, preprocessing and statistical criteria differed between analyses.

With four pools per diet, the estimates reflect variation among pools. Pooling prevents assessment of individual bird variation within a pool. The expression differences alone cannot establish a change in intestinal immune function.

## 4. Response to instructor feedback

### Proposal feedback

- I replaced the proposed Salmon workflow with STAR GeneCounts and added the DESeq2 comparison of yeast versus control.

- I checked strandedness and sample identity before selecting the count column and documented how pooling limits interpretation.

- I kept Slurm settings, error handling and logging in the scripts and documented the execution commands in the protocol.

### Checkpoint feedback

- I separated script steps with blank lines and explained how `mktemp`, MD5 checks and `trap` protect against incomplete downloads.

- I switched the raw quality check to a dedicated FastQC 0.12.1 Singularity image from Seqera Containers and tested it on control pool 1.

- I moved routine job-monitoring advice to the protocol introduction and relocated the STAR index to `results/star_index/`, where I verified the essential index files.

## 5. Reproducibility checks

I cloned the GitHub repository into a separate OSC directory, checked all nine Bash scripts and the R script for syntax errors, verified download startup and ran FastQC on one existing raw library. I then copied the original STAR logs, filtered STAR logs and gene counts, and SortMeRNA summaries into the test clone.

I reran DESeq2 in a separate R process. The raw counts, normalized counts, full results and significant-gene tables matched the original files exactly. I also rendered the Quarto report from the test clone. This test verified the downstream analysis using existing intermediate files. I did not repeat the full workflow from raw reads through alignment in the test clone.
