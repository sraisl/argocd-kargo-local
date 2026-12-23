ARG ARGOCD_VERSION=v3.6.7
FROM quay.io/argoproj/argocd:${ARGOCD_VERSION}

USER root
RUN git config --system --add safe.directory '*'
USER 999
