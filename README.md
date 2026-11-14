# Final Project

## Proposal Title: 

**Effects of dietary yeast cell supplementation on broiler jejunal gene expression**

## General Information

- **Author**: Md. Rafiqul Islam
- **Date**: 2026-11-11
- **Environment**: OSC via VS Code
- **Working Directory**: `/fs/ess/PAS3493/people/islam300/FP`

## General Description of the Project

This proposal will study how dietary yeast cell wall supplementation affects the gene expression in broiler chickens. I will reanalyze public RNA-seq data from [Pascual et al., 2020](https://link.springer.com/article/10.1186/s40104-020-00448-z), comparing chickens fed a control diet with chickens fed a diet supplemented with chicken cell wall extracts. My **objective** is to identify differences in gene expression associated with intestinal function and immune between the two groups. 

The project will reproduce **read-quality reports, gene-expression estimates, differential expression and an html report containing summary tables and figures**. My main goal is to develop a reproducible workflow from raw sequencing reads to biological interpretation.

## Dataset

I will use the public dataset available under BioProject [PRJNA579994](https://www.ncbi.nlm.nih.gov/bioproject/PRJNA579994). The dataset contains **eight** compressed `FASTQ` files and the total size of the dataset is **5.69 GB**. It has been generated using **50-bp single end sequencing on an Illumina HiSeq 4000**. Jejunum tissue was collected from 43 days old male Ross-308 broilers fed either control diet or diet supplemented with yeast cell wall extracts. Each treatment has four RNA pools, each pool containing equal amounts of RNA from three chickens. The data are accessible through [ENA](https://www.ebi.ac.uk/ena/browser/view/PRJNA579994).  I will download them to `data/fastq` in my **FP** directory at OSC before starting the analysis.

### Accession Numbers:

-  **Control Diet Group**: `SRR10358740`, `SRR10358739`, `SRR10358738`, `SRR10358737`

- **Treatment Diet Group**: `SRR10358736`, `SRR10358735`, `SRR10358734`, `SRR10358733`

## Planned Workflow

1. **Download the Data**

- I will use shell scrip using `wget` to download the `FASTQ` files from ENA into `data/fastq` and check that the downloads are completed properly.

2. **Check Read Quality with FastQC**

- I wil run `FastQC` through a shell script submitted as a Slurm Batch Job for each file and then save the results in `results/fastqc_raw`.

3. **Trim Reads with TrimGalore**

- I will run `TrimGalore` in single-end mode using Slurm Batch Jobs to remove adapters and low-quality read ends. I will then save the Trimmed reads in `reslts/trimmed` and check again with `FastQC`.

4. **Quantify Expression**

- I will download the NCBI RefSeq chicken reference transcriptome for [GRCg7b (GCF_016699485.2)](https://www.ncbi.nlm.nih.gov/datasets/genome/GCF_016699485.2/) and its matching gene annotation into `data/ref`. 

- Then, I will use the transcript sequences to build a Salmon index and save the outputs in `results/salmon`.

5. **Summarize Quality Reports**

- I will run `MultiQC` through shell scripts submitted as Slurm Batch Job to summarize the `FastQC`, `TrimGalore` and `Salmon` reports.

- I will save all the outputs in `results/multiqc`.

6. **Analyze and Present Results**

- I will use **R** and **Quarto** to summarize the gene-expression results, compare them between the two groups and finally, prepare tables and figures.

- I will store shell scripts in `scripts/`, **R** and **Quarto** files in `analysis/`, analysis results in `results/` and Slurm logs in `logs/`.

Finally, I will store the commands needed to rerun the workflow in `doc/protocol.md/`.

## **Project Organization and Reproducibility**

A) I will organize the project using the following directories:

- `doc/` - Proposal and analysis protocol

- `data/fastq/` - Original FASTQ files

- `data/ref/` - Reference sequence and annotations

- `scripts/` - Shell and R scripts

- `analysis/` - Quarto files

- `results/` - Analysis outputs

- `logs/` - Slurm log outputs

B) I will also maintain the following `.md` files:

- `README.md` - Project description and directory structures.

- `doc/protocol.md` - Commands needed to rerun the the analysis. I will use descriptive comments like `#!/bin/bash`, `set -euo pipefail`, input arguments and logging messages.

C) I will perform all analysis at the **OSC** using the available **Apptainer** containers and **OSC module** for **R** and document the software versions used.

D) I will add a `.gitignore` file to exclude `data/` and `results/`.

## Uncertainities and Limitations

- I never used **R** or **Quarto** before. Therefore, I need to learn how to analyze data using **R** and **Quarto**.

- This will be my first time independently completing all the steps mentioned in the workflow to analyze this type of data. Therefore, I am not yet confident enough whether I can analyze the data and interpret the findings correctly.

## Reasons behind Choosing this Project

- I chose this project because it aligns with my research experience and interests in poultry nutrition and gut health. It will also give me hands on practice opportunity in writing shell scripts, submitting Slurm batch jobs, and using R and Quarto to analyze and present results. These skills will be useful for analyzing single-cell RNA-seq data in my PhD research.

- Initially, I planned to work with a different dataset which is generated from single-cell RNA-Seq. But the dataset is too large and since this will be my first time independently completing an RNA-seq analysis workflow, I chose a smaller dataset. I believe, it will help me understand each step more clearly and make me confident. 

## References and Data Sources

- [Pascual A et al. (2020). Effect of dietary supplementation with yeast cell wall extracts on performance and gut response in broiler chickens. Journal of Animal Science and Biotechnology, 11, 40.](https://doi.org/10.1186/s40104-020-00448-z)

- [NCBI BioProject](https://www.ncbi.nlm.nih.gov/bioproject/PRJNA579994)

- [ENA data and downloads](https://www.ebi.ac.uk/ena/browser/view/PRJNA579994)




