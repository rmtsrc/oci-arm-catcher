#!/bin/sh
# Make a host ~/.oci/config usable inside the container.
#
# An OCI config usually records key_file as an absolute path from the machine
# that created it (e.g. /home/alice/.oci/oci_api_key.pem). Here the whole ~/.oci
# directory is mounted at $HOME/.oci, so that path is often wrong. Copy the
# config to /tmp and point any unreadable key_file at the mounted file with the
# same name. The mounted config itself is never modified.
set -eu

oci_dir="${HOME}/.oci"
config="${OCI_CONFIG_FILE:-${oci_dir}/config}"

if [ -f "${config}" ]; then
    rewritten="$(mktemp -d)/config"
    : > "${rewritten}"
    while IFS= read -r line || [ -n "${line}" ]; do
        case "${line}" in
            \#* | \;*) ;;
            *key_file*=*)
                value=${line#*=}
                value=$(printf '%s' "${value}" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//')
                value=${value#\"}
                value=${value%\"}
                value=${value#\'}
                value=${value%\'}
                if [ -n "${value}" ] && [ ! -r "${value}" ]; then
                    candidate="${oci_dir}/${value##*/}"
                    if [ -r "${candidate}" ]; then
                        line="key_file=${candidate}"
                    fi
                fi
                ;;
        esac
        printf '%s\n' "${line}" >> "${rewritten}"
    done < "${config}"
    chmod 0600 "${rewritten}"
    OCI_CONFIG_FILE="${rewritten}"
    export OCI_CONFIG_FILE
fi

exec oci-arm-catcher "$@"
