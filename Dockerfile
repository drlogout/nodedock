FROM ubuntu:24.04

ARG NODE_VERSION=22.14
ENV NODE_VERSION=${NODE_VERSION}

# Set timezone to UTC
ENV TZ=Europe/Berlin
RUN ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone

# nginx from the official nginx.org stable repo: Ubuntu's 1.24.0 lacks the
# NGINX2Root fixes (CVE-2026-123007 et al., fixed in 1.30.7 / 1.31.9).
# apt upgrade pulls in all pending security fixes of the base image.
RUN apt update --fix-missing && \
    apt install -y --no-install-recommends ca-certificates curl gnupg && \
    curl -fsSL https://nginx.org/keys/nginx_signing.key | gpg --dearmor -o /usr/share/keyrings/nginx-archive-keyring.gpg && \
    echo "deb [signed-by=/usr/share/keyrings/nginx-archive-keyring.gpg] https://nginx.org/packages/ubuntu noble nginx" > /etc/apt/sources.list.d/nginx.list && \
    printf "Package: *\nPin: origin nginx.org\nPin-Priority: 900\n" > /etc/apt/preferences.d/99nginx && \
    apt update && \
    apt upgrade -y && \
    apt install -y \
    curl \
    git \
    gosu \
    nginx \
    jq \
    sudo \
    rsync \
    unzip \
    vim \
    zip && \
    rm -rf /var/lib/apt/lists/* && \
    apt clean

RUN echo www-data ALL=\(root\) NOPASSWD:ALL > /etc/sudoers.d/www-data \
    && chmod 0440 /etc/sudoers.d/www-data

# Nginx config
# The nginx.org package ships conf.d/default.conf (a second server on :80) and
# no sites-* directories.
RUN rm -f /etc/nginx/conf.d/default.conf && \
    mkdir -p /etc/nginx/sites-available /etc/nginx/sites-enabled && \
    rm -f /etc/nginx/sites-enabled/* /etc/nginx/sites-available/* && \
    mkdir -p /var/cache/nginx && chown -R www-data:www-data /var/cache/nginx
COPY nginx/nginx.conf /etc/nginx/nginx.conf
COPY nginx/sites-available/ /etc/nginx/sites-available/
COPY nginx/mime.types /etc/nginx/mime.types
COPY nginx/conf.d/ /etc/nginx/conf.d/


# Scripts
COPY scripts/deploy.sh /usr/local/bin/deploy

COPY index.html /var/www/html/public/index.html

EXPOSE 80

WORKDIR /var/www/html

RUN chown -R www-data:www-data /var/www

COPY entrypoint.sh /entrypoint.sh
RUN chmod +x /entrypoint.sh

RUN echo www-data ALL=\(root\) NOPASSWD:ALL > /etc/sudoers.d/www-data \
    && chmod 0440 /etc/sudoers.d/www-data

USER www-data
RUN curl https://get.volta.sh | bash && \
    /var/www/.volta/bin/volta install node@$NODE_VERSION

# Switch back to root for entrypoint to handle user/group setup
USER root

ENTRYPOINT [ "/entrypoint.sh" ]
