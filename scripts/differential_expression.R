# Run from the FP root with Rscript or source this file in Positron.
# Optional arguments: sample sheet, filtered STAR directory, output directory.
args <- if (sys.nframe() == 0L) commandArgs(trailingOnly = TRUE) else character()
if (!length(args)) {
  args <- c("metadata/samples.tsv", "results/star_rrna_filtered", "results/deseq2")
}
if (length(args) != 3L) stop("Supply either zero arguments or all three paths.")
sheet <- args[1]
star_dir <- args[2]
out <- args[3]
alpha <- 0.05
suppressPackageStartupMessages(library(DESeq2))

# One pool contributes one independent observation. Pool numbers are labels.
samples <- read.delim(sheet, stringsAsFactors = FALSE, colClasses = "character")
stopifnot(all(c("run", "diet", "pool") %in% names(samples)))
samples <- samples[, c("run", "diet", "pool")]
stopifnot(nrow(samples) == 8L, !anyNA(samples), !anyDuplicated(samples$run),
          all(grepl("^SRR[0-9]+$", samples$run)),
          !anyDuplicated(samples[c("diet", "pool")]),
          sum(samples$diet == "control") == 4, sum(samples$diet == "yeast") == 4)
samples$diet <- factor(samples$diet, levels = c("control", "yeast"))
rownames(samples) <- samples$run

# Read in sample-sheet order and verify the four STAR summary rows before removal.
read_star <- function(run) {
  path <- file.path(star_dir, run, "ReadsPerGene.out.tab")
  x <- read.delim(path, header = FALSE, quote = "", na.strings = character(),
                  colClasses = c("character", rep("integer", 3)))
  expected <- c("N_unmapped", "N_multimapping", "N_noFeature", "N_ambiguous")
  if (ncol(x) != 4L || nrow(x) <= 4L || !identical(x[[1]][1:4], expected))
    stop("Unexpected STAR format for ", run)
  x <- x[-(1:4), ]
  names(x) <- c("gene_id", "unstranded", "forward", "reverse")
  if (anyNA(x) || any(!nzchar(x$gene_id)) || anyDuplicated(x$gene_id) ||
      any(as.matrix(x[, -1]) < 0)) stop("Invalid counts or gene IDs for ", run)
  x
}
tables <- lapply(samples$run, read_star)
genes <- tables[[1]]$gene_id
if (!all(vapply(tables, function(x) identical(x$gene_id, genes), logical(1))))
  stop("Gene IDs or order differ among STAR files.")

# Column 4 dominates across all eight reverse-stranded libraries.
forward <- vapply(tables, function(x) sum(x$forward), numeric(1))
counts_raw <- do.call(cbind, lapply(tables, function(x) x$reverse))
dimnames(counts_raw) <- list(genes, samples$run)
reverse <- colSums(counts_raw)
stopifnot(all(reverse > forward), identical(colnames(counts_raw), rownames(samples)))
qc <- data.frame(samples, forward, reverse, reverse_pct = 100*reverse/(forward+reverse))
print(dim(counts_raw))
print(qc)

# Fit the two-group model to raw integer counts. Keep all rows in the export
# and let DESeq2 apply independent filtering when it computes adjusted p-values.
dds <- DESeqDataSetFromMatrix(countData = counts_raw, colData = samples, design = ~ diet)
dds <- DESeq(dds)
res <- results(dds, contrast = c("diet", "yeast", "control"),
               alpha = alpha, pAdjustMethod = "BH")
tab <- data.frame(gene_id = rownames(res), as.data.frame(res), row.names = NULL)
tab <- tab[order(tab$padj, tab$pvalue, na.last = TRUE), ]
sig <- tab[!is.na(tab$padj) & tab$padj < alpha, ]
qc$size_factor <- sizeFactors(dds)

# Use transformed expression for exploratory plots only.
vsd <- varianceStabilizingTransformation(dds, blind = TRUE)
pca <- plotPCA(vsd, intgroup = "diet", ntop = 500, returnData = TRUE)
pct <- 100 * attr(pca, "percentVar")
pcs <- data.frame(run = rownames(pca), diet = pca$diet,
                  pool = samples[rownames(pca), "pool"], PC1 = pca$PC1, PC2 = pca$PC2)
stopifnot(setequal(pcs$run, samples$run), !anyNA(pcs))

# Export tables with explicit identifiers so Quarto can read them independently.
dir.create(out, recursive = TRUE, showWarnings = FALSE)
save_table <- function(x, filename) {
  write.table(x, file.path(out, filename), sep = "\t", quote = FALSE, row.names = FALSE)
}
save_table(data.frame(gene_id = genes, counts_raw), "raw_counts.tsv")
save_table(data.frame(gene_id = genes, counts(dds, normalized = TRUE)), "normalized_counts.tsv")
save_table(qc, "sample_qc.tsv")
save_table(tab, "all_genes.tsv")
save_table(sig, "significant_genes.tsv")
save_table(pcs, "pca.tsv")
save_table(data.frame(component = c("PC1", "PC2"), percent = pct), "pca_variance.tsv")
saveRDS(assay(vsd), file.path(out, "vst_matrix.rds"))
capture.output(sessionInfo(), file = file.path(out, "sessionInfo.txt"))

# A header-only significant_genes.tsv is valid when no gene passes the cutoff.
cat("Genes with adjusted p-values:", sum(!is.na(tab$padj)), "\n")
cat("Genes with adjusted p < 0.05:", nrow(sig), "\n")
cat("Higher in yeast:", sum(sig$log2FoldChange > 0), "\n")
cat("Lower in yeast:", sum(sig$log2FoldChange < 0), "\n")
print(head(tab, 10), row.names = FALSE)
print(pcs, row.names = FALSE)
