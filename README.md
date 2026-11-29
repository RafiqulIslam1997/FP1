# Final Project: Dietary yeast cell wall supplementation and gene expression in the broiler jejunum

This project reanalyzes eight single-end RNA-seq libraries from Pascual et al. (2020), with particular interest in intestinal function and immunity. Each diet has four sequenced RNA pools. Each pool combines RNA from three birds and contributes one observation to the diet comparison.

## Checkpoint 2: Documentation History

I downloaded the reads, ran FastQC, and trimmed all eight single-end libraries on OSC with Trim Galore. Across the eight pools, 0.1–0.3% of reads fell below the 20-base minimum length after trimming.

Start with the [progress report](doc/progress-report.md) for the script overview, to-do list, and responses to proposal feedback. Follow the [draft OSC protocol](doc/protocol.md) for commands. The [original proposal](doc/proposal.md) records the initial plan.

| Directory | Purpose |
| --- | --- |
| `metadata/` | Versioned sample sheet with diet, within-diet pool number, ENA FASTQ URL, and MD5 checksum |
| `scripts/` | Bash batch scripts and, later, the gene-level R analysis |
| `analysis/` | Planned Quarto report source |
| `doc/` | Proposal, protocol, and checkpoint report |
| `data/fastq/` and `data/ref/` | Raw reads and reference files created on OSC |
| `results/` and `logs/` | Generated outputs and Slurm job logs created on OSC |

## Planned analysis

I will build a STAR index from the chicken GRCg7b reference genome (RefSeq assembly `GCF_016699485.2`) and its matching GTF annotation. I will align each pool’s trimmed reads with STAR and use `--quantMode GeneCounts` to generate gene counts. MultiQC will summarize read quality, trimming, and alignment across pools.

After confirming the library strandedness, I will combine the appropriate raw gene counts into a matrix and use DESeq2 to compare the four yeast-supplemented pools with the four control pools. Positive log2 fold changes will indicate higher estimated expression in the yeast group. I will present the results in a Quarto HTML report.

Data and metadata come from [ENA BioProject PRJNA579994](https://www.ebi.ac.uk/ena/browser/view/PRJNA579994). The batch-job and protocol layout follows the [Week 10 course examples](https://cfaes-bioinfo.github.io/pracs-au26/week10/w10_exercises.html).
