# Reanalyzing broiler jejunum RNA-seq on OSC

Author: Md. Rafiqul Islam  
Checkpoint draft: November 28, 2026  
Working directory: `/fs/ess/PAS3493/people/islam300/FP`

## 1. Set up the project (completed)

```bash
cd /fs/ess/PAS3493/people/islam300/FP
mkdir -p data/fastq data/ref results logs
sheet=metadata/samples.tsv
fastq_dir=data/fastq
cut -f1-3 "$sheet"
```

Expect eight separate runs, four control and four yeast. Each row after the header represents one sequenced pool. In the loops below, `cut` selects the accession column and `tail -n +2` skips the header.

## 2. Download and verify the raw FASTQs (completed)

The download script takes the sample sheet and destination directory. It checks each file against the corresponding ENA MD5 and can resume by skipping verified files.

```bash
sbatch scripts/download_reads.sh "$sheet" "$fastq_dir"
squeue -u "$USER"
```

After the job leaves the queue, check its log and verify all eight files. Check the latest job ID if older logs are present.

```bash
grep -H 'Successfully finished' logs/download-*.out
awk -F '\t' -v dir="$fastq_dir" 'NR > 1 {print $5 "  " dir "/" $1 ".fastq.gz"}' "$sheet" | md5sum --check
```

Proceed when all eight lines end in `OK`.

## 3. Check raw read quality with FastQC (completed)

Submit one job per run. The two arguments are the raw FASTQ and output directory. To preview the eight commands first, place `echo` before `sbatch` inside the loop.

```bash
for run in $(cut -f1 "$sheet" | tail -n +2); do
    sbatch scripts/fastqc.sh "$fastq_dir/$run.fastq.gz" results/fastqc_raw
done
squeue -u "$USER"
```

After completion, check the eight current logs and count the reports. Open an HTML report and inspect per-base sequence quality and adapter content.

```bash
grep -c 'Successfully finished' logs/fastqc-*.out
ls results/fastqc_raw/*_fastqc.html | wc -l
ls results/fastqc_raw/*_fastqc.zip | wc -l
```

Both file counts should be eight. If a job fails, read its log, correct the cause and rerun the command for that accession.

## 4. Trim single-end reads and repeat FastQC (completed)

Submit one raw FASTQ per job. Trim Galore writes the trimmed reads and the second set of FastQC reports together.

```bash
for run in $(cut -f1 "$sheet" | tail -n +2); do
    sbatch scripts/trimgalore.sh "$fastq_dir/$run.fastq.gz" results/trimmed
done
squeue -u "$USER"
```

After completion, check for eight trimmed FASTQs and eight post-trim HTML reports. Compare the raw and trimmed reports from the same pool.

```bash
grep -c 'Successfully finished' logs/trimgalore-*.out
ls results/trimmed/*_trimmed.fq.gz | wc -l
ls results/trimmed/*_trimmed_fastqc.html | wc -l
```

## 5. Prepare the chicken genome and annotation (planned)

Download the chicken GRCg7b RefSeq genome FASTA and the matching GTF annotation for assembly `GCF_016699485.2` into `data/ref/` and record their release and checksums.

## 6. Build the STAR genome index (planned)

Use STAR genomeGenerate with the genome FASTA and GTF to build one splice-aware index in `data/ref/star_index/` for all eight pools.

## 7. Align reads and count genes (planned)

For each pool, align its trimmed single-end FASTQ with STAR using `--quantMode GeneCounts` and save `ReadsPerGene.out.tab` and `Log.final.out` in `results/star/<run>/`.

## 8. Summarize quality reports (planned)

Use MultiQC to compare raw and trimmed FastQC reports, Trim Galore statistics, and STAR alignment summaries across the eight pools.

## 9. Test for differential gene expression (planned)

Combine the raw integer counts appropriate for the library strandedness into a gene-by-pool matrix and use DESeq2 to compare yeast with control using four pools per diet.

## 10. Render the report (planned)

Use Quarto to render an HTML report with quality summaries, a PCA plot, a differential expression table, and interpretation.
