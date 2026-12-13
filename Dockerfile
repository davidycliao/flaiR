FROM rocker/rstudio:4.4.3

# This pinned image provides RStudio Server and an Ubuntu LTS Python (3.10/3.12).
RUN apt-get update && apt-get install -y --no-install-recommends \
    python3 python3-pip python3-venv ca-certificates \
    libcurl4-openssl-dev libssl-dev libxml2-dev \
    && rm -rf /var/lib/apt/lists/*

RUN python3 -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH" \
    RETICULATE_PYTHON="/opt/venv/bin/python" \
    RENV_CONFIG_AUTOLOADER_ENABLED="false"

COPY inst/python/requirements.txt /tmp/flair-python-requirements.txt
# Use CPU wheels in the portable image; the version range comes from the manifest.
RUN flair_torch_requirement="$(sed -n '/^torch[<=>]/p' /tmp/flair-python-requirements.txt)" \
    && python -m pip install --no-cache-dir --index-url https://download.pytorch.org/whl/cpu "$flair_torch_requirement" \
    && python -m pip install --no-cache-dir -r /tmp/flair-python-requirements.txt \
    && python -m pip check \
    && rm /tmp/flair-python-requirements.txt

# R png needs libpng headers; reticulate embeds Python via its shared library.
RUN apt-get update && apt-get install -y --no-install-recommends libpng-dev python3-dev \
    && rm -rf /var/lib/apt/lists/*

# Copy only package sources, excluding local model files and training outputs.
COPY DESCRIPTION NAMESPACE LICENSE /tmp/flaiR/
COPY R /tmp/flaiR/R
COPY man /tmp/flaiR/man
COPY data /tmp/flaiR/data
COPY inst /tmp/flaiR/inst
# Match this image's Ubuntu Noble / R 4.4 ABI for precompiled amd64 dependencies.
# ARM64 uses CRAN source packages; the system headers above support that build.
RUN R --vanilla -e ' \
    repo <- if (Sys.info()[["machine"]] == "x86_64") "https://packagemanager.posit.co/cran/latest/bin/linux/noble-x86_64/4.4" else "https://cloud.r-project.org"; \
    options(repos=c(CRAN=repo)); \
    install.packages("remotes"); \
    remotes::install_local("/tmp/flaiR", repos=repo, dependencies=NA, upgrade="never", build=FALSE); \
    stopifnot(requireNamespace("flaiR", quietly=TRUE)); \
    status <- flaiR::check_flairenv(); \
    if (!isTRUE(status$status)) stop(status$message)' \
    && rm -rf /tmp/flaiR \
    && chown -R rstudio:rstudio /opt/venv

EXPOSE 8787
CMD ["/init"]
