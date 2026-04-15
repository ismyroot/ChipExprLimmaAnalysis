# ChipExprLimmaAnalysis 专用运行时镜像
# 在 bulkrna-base 上叠加：limma 差异分析 + clusterProfiler / enrichplot / org.Hs.eg.db（GO/KEGG GSEA）。
# 基础镜像已含：Quarto（来自 base-image 链）、knitr/rmarkdown、ggplot2、dplyr、pheatmap、ggrepel、ggridges、scales、data.table 等（见 bulkrna-Base/Dockerfile）。
#
# 基础镜像（与仓库内 bulkrna-Base 构建产物对应，火山镜像名由部署方指定）：
#   genaibase-cn-beijing.cr.volces.com/genaibase/bulkrna-base:v1
#
# 构建示例（在项目根目录执行，上下文为当前目录）：
#   cd /home/ubuntu/zhaoyiran/TOOL-Dockerfile/bulkRNA/chip_expr_limma_analysis
#   docker build -t genaibase-cn-beijing.cr.volces.com/genaibase/chip-expr-limma-analysis:v1 .
#
# 若 Galaxy 命令需将 qmd 打入镜像，可将 ChipExprLimmaAnalysis.qmd 放在本目录并取消注释下方 COPY 行。

FROM genaibase-cn-beijing.cr.volces.com/genaibase/bulkrna-base:v1

LABEL maintainer="genaibase"
LABEL org.opencontainers.image.title="chip-expr-limma-analysis"
LABEL org.opencontainers.image.description="bulkrna-base + Bioc 3.20 limma, clusterProfiler, enrichplot, org.Hs.eg.db for ChipExprLimmaAnalysis.qmd"

ENV DEBIAN_FRONTEND=noninteractive
ENV LANG=C.UTF-8
ENV LC_ALL=C.UTF-8

ARG R_INSTALL_NCPUS=4
ENV R_INSTALL_NCPUS=${R_INSTALL_NCPUS}

USER root

# clusterProfiler → igraph 需 libglpk（与 bulkrna-Bioc 一致，避免 igraph.so 加载失败）
RUN apt-get update \
 && apt-get install -y --no-install-recommends \
    libglpk40 \
 && rm -rf /var/lib/apt/lists/*

# Bioconductor 3.20 与 bulkrna-base 中 BiocManager/preprocessCore/sva 对齐。
# CRAN 使用 P3M bookworm 二进制（与 rocker/r-ver → base-image 的 Debian 12 一致），减少 igraph 等从源码编译耗时。
# 若基础 OS 非 bookworm 或二进制不可用，可将下一行改为 repos['CRAN'] <- 'https://cloud.r-project.org'。
RUN R -e "options(timeout = max(7200, getOption('timeout'))); \
  nc <- suppressWarnings(as.integer(Sys.getenv('R_INSTALL_NCPUS', '4'))); \
  nc <- if (is.na(nc) || nc < 1L) 1L else nc; \
  options(Ncpus = nc); \
  repos <- BiocManager::repositories(version = '3.20'); \
  repos['CRAN'] <- 'https://p3m.dev/cran/__linux__/bookworm/latest'; \
  options(repos = repos); \
  BiocManager::install( \
    c('limma', 'clusterProfiler', 'enrichplot', 'org.Hs.eg.db'), \
    version = '3.20', ask = FALSE, update = FALSE, Ncpus = 1L \
  )"

# 可选：将 Quarto 报告源打入固定路径，供 K8s/Galaxy 启动脚本 cp 使用
# COPY ChipExprLimmaAnalysis.qmd /opt/genaibase/tools/ChipExprLimmaAnalysis.qmd

RUN R -e "suppressPackageStartupMessages({ \
    library(limma); \
    library(clusterProfiler); \
    library(enrichplot); \
    library(org.Hs.eg.db); \
  }); \
  cat( \
    'chip-expr-limma-analysis OK:', \
    ' limma', as.character(packageVersion('limma')), \
    ' clusterProfiler', as.character(packageVersion('clusterProfiler')), \
    ' enrichplot', as.character(packageVersion('enrichplot')), \
    ' org.Hs.eg.db', as.character(packageVersion('org.Hs.eg.db')), \
    '\n' \
  )"

WORKDIR /work
