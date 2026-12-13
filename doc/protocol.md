# Reanalyzing broiler jejunum RNA-seq on OSC

Author: Md. Rafiqul Islam  
Checkpoint draft: November 28, 2026  
Working directory: `/fs/ess/PAS3493/people/islam300/FP`

This protocol covers the workflow through MultiQC. Use Bash on OSC with access to PAS3493, Slurm, Apptainer, the STAR module, wget and standard GNU utilities. Run the blocks in order from the same terminal. Wait for each stage to finish successfully before checking outputs or starting dependent jobs. Stop if a check fails.

For optional monitoring, use `squeue -u "$USER"` while jobs run and `sacct -j JOB_ID --format=JobID,State,ExitCode` afterward. Expect COMPLETED and 0:0. Inspect the matching job ID in `logs/` if a job fails. Each job records its own output. Keep these checks separate from the analysis.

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

## 3. Assess raw read quality

Run FastQC 0.12.1 using the dedicated Singularity image obtained from Seqera Containers. Submit the first library separately to verify that the container runs successfully before processing the remaining seven libraries.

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

## 9. Pending expression analysis and reporting

Confirm strandedness from the library preparation method and STAR counts. Remove the four summary rows, match genes by ID and match count columns to sample-sheet runs. Examine assigned counts and PCA, then fit the yeast-versus-control DESeq2 comparison and report Benjamini–Hochberg adjusted p-values. Add the tested R and Quarto commands here when the analysis and report are available.
