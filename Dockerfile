FROM ubuntu:22.04

# Fixed upstream releases (versions and SHA-256 checksums of release archives).
ARG LIBDEFLATE_VERSION=1.27
ARG LIBDEFLATE_SHA256=fd87458fadf2cbac51d66762c81f41ed7c7a2bb42047f3c4e6cb74675bae9c72
ARG HTSLIB_VERSION=1.25
ARG HTSLIB_SHA256=158c271e4e2986bb2dd11283b640edc10c56695b293df77a109ce99480303730
ARG SAMTOOLS_VERSION=1.25
ARG SAMTOOLS_SHA256=8bbd2b3cb447953149a74ab0b00e3ec4e88a789a27b8373a31fa6b5b2dee02b1
ARG BCFTOOLS_VERSION=1.25
ARG BCFTOOLS_SHA256=f96e583d2315998645bb56756f1c8f230c489512db2655b0f623198ebc8a2d99
ARG VCFTOOLS_VERSION=0.1.17
ARG VCFTOOLS_SHA256=b9e0e1c3e86533178edb35e02c6c4de9764324ea0973bebfbb747018c2d2a42c

ENV SOFT=/soft
ENV DEBIAN_FRONTEND=noninteractive

# General build and runtime dependencies are installed before specialized software.
RUN apt-get update \
    && apt-get install -y --no-install-recommends \
        build-essential \
        bzip2 \
        ca-certificates \
        cmake \
        curl \
        libbz2-dev \
        libcurl4-openssl-dev \
        liblzma-dev \
        libncurses-dev \
        libssl-dev \
        perl \
        pkg-config \
        zlib1g-dev \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*

# libdeflate 1.27, released 2026-12-01.
RUN set -eux; \
    curl --fail --location --retry 3 \
        "https://github.com/ebiggers/libdeflate/releases/download/v${LIBDEFLATE_VERSION}/libdeflate-${LIBDEFLATE_VERSION}.tar.gz" \
        --output /tmp/libdeflate.tar.gz; \
    echo "${LIBDEFLATE_SHA256}  /tmp/libdeflate.tar.gz" | sha256sum --check; \
    tar -xzf /tmp/libdeflate.tar.gz -C /tmp; \
    cmake \
        -S "/tmp/libdeflate-${LIBDEFLATE_VERSION}" \
        -B "/tmp/libdeflate-${LIBDEFLATE_VERSION}/build" \
        -DCMAKE_BUILD_TYPE=Release \
        -DCMAKE_INSTALL_PREFIX="${SOFT}/libdeflate-${LIBDEFLATE_VERSION}" \
        -DCMAKE_INSTALL_LIBDIR=lib \
        -DLIBDEFLATE_BUILD_SHARED_LIB=ON \
        -DLIBDEFLATE_BUILD_STATIC_LIB=ON \
        -DLIBDEFLATE_BUILD_GZIP=ON \
        -DLIBDEFLATE_BUILD_TESTS=OFF; \
    cmake --build "/tmp/libdeflate-${LIBDEFLATE_VERSION}/build" --parallel "$(nproc)"; \
    cmake --install "/tmp/libdeflate-${LIBDEFLATE_VERSION}/build"; \
    rm -rf /tmp/libdeflate.tar.gz "/tmp/libdeflate-${LIBDEFLATE_VERSION}"

# HTSlib 1.25, released 2026-10-27; built with the external libdeflate 1.27.
RUN set -eux; \
    curl --fail --location --retry 3 \
        "https://github.com/samtools/htslib/releases/download/${HTSLIB_VERSION}/htslib-${HTSLIB_VERSION}.tar.bz2" \
        --output /tmp/htslib.tar.bz2; \
    echo "${HTSLIB_SHA256}  /tmp/htslib.tar.bz2" | sha256sum --check; \
    tar -xjf /tmp/htslib.tar.bz2 -C /tmp; \
    cd "/tmp/htslib-${HTSLIB_VERSION}"; \
    ./configure \
        --prefix="${SOFT}/htslib-${HTSLIB_VERSION}" \
        --enable-libcurl \
        --enable-s3 \
        --enable-gcs \
        --with-libdeflate \
        CPPFLAGS="-I${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/include" \
        LDFLAGS="-L${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/lib -Wl,-rpath,${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/lib"; \
    make -j"$(nproc)"; \
    make install; \
    rm -rf /tmp/htslib.tar.bz2 "/tmp/htslib-${HTSLIB_VERSION}"

# SAMtools 1.25, released 2026-10-27.
RUN set -eux; \
    curl --fail --location --retry 3 \
        "https://github.com/samtools/samtools/releases/download/${SAMTOOLS_VERSION}/samtools-${SAMTOOLS_VERSION}.tar.bz2" \
        --output /tmp/samtools.tar.bz2; \
    echo "${SAMTOOLS_SHA256}  /tmp/samtools.tar.bz2" | sha256sum --check; \
    tar -xjf /tmp/samtools.tar.bz2 -C /tmp; \
    cd "/tmp/samtools-${SAMTOOLS_VERSION}"; \
    ./configure \
        --prefix="${SOFT}/samtools-${SAMTOOLS_VERSION}" \
        --with-htslib="${SOFT}/htslib-${HTSLIB_VERSION}" \
        CPPFLAGS="-I${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/include" \
        LDFLAGS="-L${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/lib -L${SOFT}/htslib-${HTSLIB_VERSION}/lib -Wl,-rpath,${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/lib -Wl,-rpath,${SOFT}/htslib-${HTSLIB_VERSION}/lib"; \
    make -j"$(nproc)"; \
    make install; \
    rm -rf /tmp/samtools.tar.bz2 "/tmp/samtools-${SAMTOOLS_VERSION}"

# BCFtools 1.25, released 2026-10-27.
RUN set -eux; \
    curl --fail --location --retry 3 \
        "https://github.com/samtools/bcftools/releases/download/${BCFTOOLS_VERSION}/bcftools-${BCFTOOLS_VERSION}.tar.bz2" \
        --output /tmp/bcftools.tar.bz2; \
    echo "${BCFTOOLS_SHA256}  /tmp/bcftools.tar.bz2" | sha256sum --check; \
    tar -xjf /tmp/bcftools.tar.bz2 -C /tmp; \
    cd "/tmp/bcftools-${BCFTOOLS_VERSION}"; \
    ./configure \
        --prefix="${SOFT}/bcftools-${BCFTOOLS_VERSION}" \
        --with-htslib="${SOFT}/htslib-${HTSLIB_VERSION}" \
        CPPFLAGS="-I${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/include" \
        LDFLAGS="-L${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/lib -L${SOFT}/htslib-${HTSLIB_VERSION}/lib -Wl,-rpath,${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/lib -Wl,-rpath,${SOFT}/htslib-${HTSLIB_VERSION}/lib"; \
    make -j"$(nproc)"; \
    make install; \
    rm -rf /tmp/bcftools.tar.bz2 "/tmp/bcftools-${BCFTOOLS_VERSION}"

# VCFtools 0.1.17, released 2025-05-15.
RUN set -eux; \
    curl --fail --location --retry 3 \
        "https://github.com/vcftools/vcftools/releases/download/v${VCFTOOLS_VERSION}/vcftools-${VCFTOOLS_VERSION}.tar.gz" \
        --output /tmp/vcftools.tar.gz; \
    echo "${VCFTOOLS_SHA256}  /tmp/vcftools.tar.gz" | sha256sum --check; \
    tar -xzf /tmp/vcftools.tar.gz -C /tmp; \
    cd "/tmp/vcftools-${VCFTOOLS_VERSION}"; \
    ./configure \
        --prefix="${SOFT}/vcftools-${VCFTOOLS_VERSION}" \
        --with-pmdir=lib/perl5; \
    make -j"$(nproc)"; \
    make install; \
    rm -rf /tmp/vcftools.tar.gz "/tmp/vcftools-${VCFTOOLS_VERSION}"

ENV PATH="${SOFT}/vcftools-${VCFTOOLS_VERSION}/bin:${SOFT}/bcftools-${BCFTOOLS_VERSION}/bin:${SOFT}/samtools-${SAMTOOLS_VERSION}/bin:${SOFT}/htslib-${HTSLIB_VERSION}/bin:${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/bin:${PATH}" \
    LD_LIBRARY_PATH="${SOFT}/htslib-${HTSLIB_VERSION}/lib:${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/lib" \
    PERL5LIB="${SOFT}/vcftools-${VCFTOOLS_VERSION}/lib/perl5" \
    LIBDEFLATEGZIP="${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/bin/libdeflate-gzip" \
    LIBDEFLATEGUNZIP="${SOFT}/libdeflate-${LIBDEFLATE_VERSION}/bin/libdeflate-gunzip" \
    BGZIP="${SOFT}/htslib-${HTSLIB_VERSION}/bin/bgzip" \
    HTSFILE="${SOFT}/htslib-${HTSLIB_VERSION}/bin/htsfile" \
    TABIX="${SOFT}/htslib-${HTSLIB_VERSION}/bin/tabix" \
    SAMTOOLS="${SOFT}/samtools-${SAMTOOLS_VERSION}/bin/samtools" \
    BCFTOOLS="${SOFT}/bcftools-${BCFTOOLS_VERSION}/bin/bcftools" \
    VCFTOOLS="${SOFT}/vcftools-${VCFTOOLS_VERSION}/bin/vcftools"

# Fail the image build if any principal executable cannot start.
RUN set -eux; \
    libdeflate-gzip -V; \
    htsfile --version; \
    bgzip --version; \
    tabix --version; \
    samtools --version; \
    bcftools --version; \
    vcftools --help >/dev/null

WORKDIR /data
CMD ["bash"]
