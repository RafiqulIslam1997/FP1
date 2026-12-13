# Final Project: Dietary yeast cell wall supplementation and gene expression in the broiler jejunum

This project reanalyzes eight single-end RNA-seq libraries from Pascual et al. (2020), with particular interest in intestinal function and immunity. Each diet has four sequenced RNA pools. Each pool combines RNA from three birds and contributes one observation to the diet comparison.

## Checkpoint 2: Documentation History

I downloaded the reads, ran FastQC, and trimmed all eight single-end libraries on OSC with Trim Galore. Across the eight pools, 0.1–0.3% of reads fell below the 20-base minimum length after trimming.

Start with the [progress report](doc/progress-report.md) for the script overview, to-do list, and responses to proposal feedback. Follow the [draft OSC protocol](doc/protocol.md) for commands. The [original proposal](doc/proposal.md) records the initial plan.

| Stage | Script in `scripts/` | Main output |
| --- | --- | --- |
| Download and verify reads | [download_reads.sh](scripts/download_reads.sh) | `data/fastq/` |
| Assess raw read quality | [fastqc.sh](scripts/fastqc.sh) | `results/fastqc_raw/` |
| Trim adapters and low-quality ends, repeat FastQC | [trimgalore.sh](scripts/trimgalore.sh) | `results/trimmed/` |
| Verify and decompress the chicken genome and annotation | [prepare_reference.sh](scripts/prepare_reference.sh) | `data/ref/` |
| Build the GRCg7b genome index | [star_index.sh](scripts/star_index.sh) | `results/star_index/` |
| Align reads and count genes by pool | [star_align.sh](scripts/star_align.sh) | `results/star/<run>/` |
| Summarize quality and alignment across pools | [multiqc.sh](scripts/multiqc.sh) | `results/multiqc/` |

Slurm writes job logs to `logs/`. The [proposal](doc/proposal.md) and [progress report](doc/progress-report.md) record earlier plans. Following instructor feedback, the workflow uses STAR GeneCounts in place of the proposed Salmon analysis.

## Findings through MultiQC

The original run retained 99.74–99.94% of reads after trimming. All eight libraries passed the FastQC per-base quality and adapter content checks before and after trimming. Six libraries had 90.66–91.98% uniquely mapped reads. Two libraries warrant further review.

| Pool | Accession | Uniquely mapped | Mapped to too many loci |
| --- | --- | ---: | ---: |
| Control 4 | SRR10358737 | 59.59% | 36.43% |
| Yeast 4 | SRR10358733 | 51.95% | 44.02% |

These values come from the original analysis. I successfully tested the dedicated FastQC 0.12.1 Seqera container using control pool 1 (SRR10358740) on OSC. I also relocated the STAR genome index to `results/star_index/` and verified that all essential index files were present and nonempty.

## Remaining work

Check overrepresented sequences, gene-assigned reads and sample clustering before interpreting the two lower-mapping libraries. Confirm library strandedness before selecting a STAR count column. Compare yeast with control in DESeq2 using `~ diet`, with control as the reference. Positive log2 fold changes indicate higher estimated expression in the yeast group. Report adjusted p-values, PCA and biological interpretation in a Quarto HTML report.