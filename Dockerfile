FROM ubuntu:noble

SHELL ["/bin/bash", "-xo", "pipefail", "-c"]

# Generate locale C.UTF-8 for postgres and general locale data
ENV LANG en_US.UTF-8

# Retrieve the target architecture to install the correct wkhtmltopdf package
ARG TARGETARCH

# Install some deps, lessc and less-plugin-clean-css, and wkhtmltopdf

RUN apt-get update && \
    DEBIAN_FRONTEND=noninteractive \
    apt-get install -y --no-install-recommends \
        build-essential \
        ca-certificates \
        curl \
        dirmngr \
        fonts-noto-cjk \
        gnupg \
        libssl-dev \
        node-less \
        npm \
        git \
        python3-magic \
        python3-num2words \
        python3-odf \
        python3-pdfminer \
        python3-pip \
        python3-phonenumbers \
        python3-pyldap \
        python3-qrcode \
        python3-renderpm \
        python3-setuptools \
        python3-slugify \
        python3-vobject \
        python3-watchdog \
        python3-xlrd \
        python3-xlwt \
        python3-cffi \
        python3-dev \
        libxslt-dev \
        libzip-dev \
        libldap2-dev \
        libsasl2-dev \
        libpng-dev \
        libjpeg-dev \
        libpq-dev \
        libssl-dev \
        libffi-dev \
        libev-dev \
        xz-utils    
    
RUN if [ -z "${TARGETARCH}" ]; then \
        TARGETARCH="$(dpkg --print-architecture)"; \
    fi; \
    WKHTMLTOPDF_ARCH=${TARGETARCH} && \
    case ${TARGETARCH} in \
    "amd64") WKHTMLTOPDF_ARCH=amd64 && WKHTMLTOPDF_SHA=967390a759707337b46d1c02452e2bb6b2dc6d59  ;; \
    "arm64")  WKHTMLTOPDF_SHA=90f6e69896d51ef77339d3f3a20f8582bdf496cc  ;; \
    "ppc64le" | "ppc64el") WKHTMLTOPDF_ARCH=ppc64el && WKHTMLTOPDF_SHA=5312d7d34a25b321282929df82e3574319aed25c  ;; \
    esac \
    && curl -o wkhtmltox.deb -sSL https://github.com/wkhtmltopdf/packaging/releases/download/0.12.6.1-3/wkhtmltox_0.12.6.1-3.jammy_${WKHTMLTOPDF_ARCH}.deb \
    && echo ${WKHTMLTOPDF_SHA} wkhtmltox.deb | sha1sum -c - \
    && apt-get install -y --no-install-recommends ./wkhtmltox.deb \
    && rm -rf /var/lib/apt/lists/* wkhtmltox.deb

RUN npm install -g rtlcss

# Install psql client 
RUN apt-get update && apt-get install --no-install-recommends -y postgresql-client

# Install Odoo python dependencies
COPY ./odoo/odoo/requirements.txt /etc/odoo/
RUN pip3 install -r /etc/odoo/requirements.txt --break-system-packages

# Add volume to odoo's apps modules
RUN mkdir -p /odoo
VOLUME ["/odoo/", "/var/lib/odoo"]
RUN adduser --system --quiet --shell=/bin/bash --group odoo \
    && chown -R odoo /odoo

# Install Custom python dependencies
COPY ./requirements.txt /etc/odoo/requirements2.txt
RUN pip3 install -r /etc/odoo/requirements2.txt --break-system-packages

# Add entrypoint and odoo's conf file
COPY ./entrypoint.sh /
COPY ./odoo.conf /etc/odoo/
RUN chown odoo:odoo /etc/odoo/odoo.conf \
    && chmod 755 /entrypoint.sh

# Add Odoo data directory
RUN mkdir -p /var/lib/odoo
RUN chown -R odoo:odoo /var/lib/odoo

# Expose Odoo services
EXPOSE 8069 8071 8072

# Set the default config file
ENV ODOO_RC /etc/odoo/odoo.conf

# Add the postsgres await script
COPY ./wait-for-psql.py /usr/local/bin/wait-for-psql.py
RUN chmod 755 /usr/local/bin/wait-for-psql.py

# Set the user and entrypoint
USER odoo
ENTRYPOINT ["/entrypoint.sh"]
CMD ["python3", "/odoo/odoo/odoo-bin", "--dev=all"]